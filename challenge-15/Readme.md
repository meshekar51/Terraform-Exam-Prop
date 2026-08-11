<div align="center">

# Challenge 15 — Container Platform Refactor Under a No-Destroy Rule

![ECS](https://img.shields.io/badge/Amazon_ECS-FF9900?style=flat-square&logo=amazonecs&logoColor=white)
![Fargate](https://img.shields.io/badge/AWS_Fargate-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![ECR](https://img.shields.io/badge/Amazon_ECR-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![ALB](https://img.shields.io/badge/Application_Load_Balancer-8C4FFF?style=flat-square&logo=amazonwebservices&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐⭐-critical?style=flat-square)
![Time](https://img.shields.io/badge/Time-130_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-11-informational?style=flat-square)

</div>

## Scenario

This is the capstone. Everything from challenges 01–14 shows up at once.

You inherit a single-file ECS Fargate platform: one VPC, three services, an ALB, ECR repositories,
task definitions and log groups — all built with `count`, hardcoded CIDRs, a hardcoded region inside
a `jsonencode` block, and a listener rule priority scheme that breaks if you reorder the service
list.

The platform is live. **Nothing may be destroyed or replaced except where a task explicitly says
so.** You are refactoring it into modules, converting to `for_each`, splitting the state, adding a
fourth service, and proving the whole time that the running containers never restarted.

## Provided files

| File | Contents |
| :--- | :--- |
| `base-folder/monolith.tf` | The platform. ~250 lines, one file, `count` throughout. |

---

## Tasks

### 1. Deploy the platform and take a fingerprint

```bash
export TF_VAR_prefix="hesh-c15"
cd base-folder && terraform init && terraform apply -auto-approve
```

Build `FINGERPRINT.json` capturing, for every service: ECS task ARN, task definition revision, ALB
target group ARN, and the ENI ID of the running task. Also capture the ALB ARN and the VPC ID.

```bash
aws ecs list-tasks --cluster "${TF_VAR_prefix}-cluster" --query 'taskArns'
```

This file is the referee for the rest of the challenge.

### 2. Audit the monolith

In `REFACTOR-PLAN.md`, list every design flaw and the concrete failure it will eventually cause.
Cover at minimum:

- positional `count` across seven resource types
- CIDRs computed by string interpolation (`"10.15.${count.index}.0/24"`)
- region hardcoded inside `container_definitions`
- log group name duplicated as a string rather than referenced
- listener rule priorities derived from index
- `desired_count` managed by Terraform on a service that autoscales
- tasks running in public subnets with `assign_public_ip`
- default listener action forwarding to `svc[0]` specifically

### 3. Convert to `for_each` — services first

Convert every `count`-based service resource (`aws_ecr_repository`, `aws_cloudwatch_log_group`,
`aws_lb_target_group`, `aws_lb_listener_rule`, `aws_ecs_task_definition`, `aws_ecs_service`) to
`for_each` keyed by service name, driven by a map:

```hcl
locals {
  services = {
    catalogue = { cpu = 256, memory = 512, path = "/catalogue/*", priority = 10 }
    user      = { cpu = 256, memory = 512, path = "/user/*",      priority = 20 }
    cart      = { cpu = 512, memory = 1024, path = "/cart/*",     priority = 30 }
  }
}
```

Note that `cart` now wants more CPU and memory. Handle that deliberately — see task 6.

Write the `moved` blocks. Plan must show only moves.

> [!CAUTION]
> `aws_ecs_task_definition` creates a **new revision** on any change and the service then points at
> the new revision. A `moved` block preserves the state address but does not stop a revision bump if
> any attribute differs. Get the addresses moved *first*, with zero attribute changes, and only then
> change the CPU/memory. Two applies, not one.

### 4. Convert the subnets without renumbering

Convert `aws_subnet.public` and `aws_subnet.private` to `for_each` keyed by AZ, and replace the
string-interpolated CIDRs with `cidrsubnet()`.

The computed CIDRs **must come out identical** to the current ones: `10.15.0.0/24`, `10.15.1.0/24`,
`10.15.10.0/24`, `10.15.11.0/24`. If your `cidrsubnet` netnums produce anything else, the plan will
propose replacing subnets, which means replacing the ALB, which means an outage.

Work out the netnum arithmetic before you write it.

### 5. Split into modules

| Resources | Module |
| :--- | :---: |
| VPC, IGW, subnets, route tables, associations | `modules/network` |
| ALB, listener, target groups, listener rules, ALB security group | `modules/edge` |
| Cluster, IAM exec role, task security group | `modules/platform` |
| ECR, log group, task definition, ECS service | `modules/service` |

`modules/service` is called once per service with `for_each`. The other three are called once.

Constraints:

- No module declares a `provider` block
- No module contains a hardcoded region, AZ, CIDR or account ID
- The `service` module receives the target group ARN and subnet IDs as inputs, and returns the
  service name and task definition ARN as outputs
- `moved` blocks live wherever the addressing rule says they must — get this right and justify it in
  `REFACTOR-PLAN.md`

Plan after this task: **0 to add, 0 to change, 0 to destroy.**

> [!TIP]
> Wrapping resources in a module adds a `module.<name>.` segment to every state address. Combined
> with the `count` → `for_each` change from task 3, each resource's address changes twice. Do the
> two refactors in **separate applies** so that when a plan goes wrong you know which change caused
> it.

### 6. Apply the intentional changes

Now, and only now, apply the changes that legitimately require replacement or a new revision:

- `cart` gets 512 CPU / 1024 memory → new task definition revision, rolling deployment
- region inside `container_definitions` comes from `data.aws_region`
- log group name references `aws_cloudwatch_log_group.this.name` instead of a rebuilt string

Confirm from `FINGERPRINT.json` that `catalogue` and `user` did **not** get new task definition
revisions and their tasks did not restart.

### 7. Move tasks to private subnets

Move the ECS services into the private subnets with `assign_public_ip = false`, adding a NAT
gateway and private route tables.

This one *will* restart tasks — that is expected and permitted. Sequence it so the ALB never has
zero healthy targets: work out whether ECS's own deployment configuration handles this for you, and
what `deployment_minimum_healthy_percent` needs to be.

### 8. Hand `desired_count` to autoscaling

Add an `aws_appautoscaling_target` and a target-tracking policy at 60% CPU. Terraform must stop
managing `desired_count`.

Prove it: scale a service to 3 with the AWS CLI, then run `terraform plan` and confirm it proposes
nothing.

> [!CAUTION]
> `ignore_changes = [desired_count]` on the service is the mechanism, but there is a subtlety:
> ignoring it means the initial value is still applied on create. State what value you set on create
> and why, and what happens if you later remove the `ignore_changes`.

### 9. Split the state

Move the network layer into its own state file with an S3 backend, consumed by the rest via
`terraform_remote_state`. No resource may be destroyed.

Justify in `REFACTOR-PLAN.md` why network is the right split boundary and what the blast-radius
argument is.

### 10. Add a fourth service

Add `shipping` with path `/shipping/*` and priority 40. Plan must show adds only — no changes to
the existing three, and no listener rule priority collisions.

Then remove `user` entirely. Plan must show exactly one service's worth of destroys and nothing
else.

### 11. Final proof and destroy

Produce `FINAL-PROOF.md` containing:

- a diff of `FINGERPRINT.json` against the end state, annotated with which changes were intentional
- the total number of applies you ran and what each one changed
- the number of times a task restarted, and which task, and why

Then destroy everything, in the right order, and confirm with the resource-groups tagging API.

---

## Acceptance criteria

- [ ] No `count` anywhere in the final configuration
- [ ] Subnet CIDRs identical to the originals, computed with `cidrsubnet`
- [ ] Four modules, none with a provider block, none with a hardcoded region/AZ/CIDR/account
- [ ] `catalogue` and `user` task definition revisions unchanged through tasks 3–6
- [ ] ALB ARN unchanged from `FINGERPRINT.json` throughout the entire challenge
- [ ] CLI-driven scale to 3 produces an empty plan
- [ ] Adding `shipping` shows adds only; removing `user` shows destroys for `user` only
- [ ] `REFACTOR-PLAN.md` and `FINAL-PROOF.md` complete
- [ ] Nothing tagged `Challenge=15` remains

---

<details>
<summary><b>Hint 1 — the cidrsubnet arithmetic</b></summary>

Current CIDRs from a `10.15.0.0/16` VPC:

| Subnet | CIDR | `cidrsubnet(vpc, 8, n)` |
| :--- | :--- | :--- |
| public-0 | 10.15.0.0/24 | n = 0 |
| public-1 | 10.15.1.0/24 | n = 1 |
| private-0 | 10.15.10.0/24 | n = 10 |
| private-1 | 10.15.11.0/24 | n = 11 |

So with a map keyed by AZ:

```hcl
locals {
  azs = { "us-east-1a" = 0, "us-east-1b" = 1 }
}

resource "aws_subnet" "public" {
  for_each   = local.azs
  cidr_block = cidrsubnet(aws_vpc.main.cidr_block, 8, each.value)
}

resource "aws_subnet" "private" {
  for_each   = local.azs
  cidr_block = cidrsubnet(aws_vpc.main.cidr_block, 8, each.value + 10)
}
```

The `+ 10` offset is ugly. It is also the only thing that preserves the existing addressing, and
preserving existing addressing beats elegance every single time in a brownfield refactor. Say so in
`REFACTOR-PLAN.md`.

</details>

<details>
<summary><b>Hint 2 — where the moved blocks go</b></summary>

Two different rules, and this challenge needs both:

**Monolith → module** (task 5): the old address existed in the **root**, so the `moved` block goes
in the root:

```hcl
moved {
  from = aws_vpc.main
  to   = module.network.aws_vpc.main
}
```

**Internal refactor of a module you publish** (challenge 10): the old address existed **inside the
module**, so the `moved` block goes inside the module with module-relative addresses.

The rule that covers both: *the `moved` block lives in the module that declared the old address.*

For the combined case here — root `aws_ecs_service.svc[0]` → `module.service["catalogue"].aws_ecs_service.this`
— the block goes in the root and names the full new address including the module path and the
`for_each` key.

</details>

<details>
<summary><b>Hint 3 — desired_count and deployment safety</b></summary>

```hcl
resource "aws_ecs_service" "this" {
  desired_count = var.initial_desired_count   # applied on create only

  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200

  lifecycle {
    ignore_changes = [desired_count]
  }
}
```

At `min 100 / max 200`, ECS starts replacement tasks before draining the old ones, so the target
group never drops below the current healthy count. At the default `min 100 / max 200` on Fargate
this works; at `min 50` you accept a capacity dip; at `max 100` you get a stop-then-start and a
genuine outage on a single-task service.

The `ignore_changes` subtlety: the value is used on **create** and ignored on **update**. So a
freshly created service in a new environment starts at your declared value, and thereafter
autoscaling owns it. If you later remove `ignore_changes`, the very next plan proposes to snap
`desired_count` back to the declared value — which, at 3am during a traffic spike, is exactly the
outage you were trying to prevent.

</details>
