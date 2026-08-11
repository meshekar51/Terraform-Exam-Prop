<div align="center">

# Challenge 04 — Module Authoring & `terraform test`

![ELB](https://img.shields.io/badge/Elastic_Load_Balancing-8C4FFF?style=flat-square&logo=amazonwebservices&logoColor=white)
![ASG](https://img.shields.io/badge/Auto_Scaling-FF9900?style=flat-square&logo=amazonec2&logoColor=white)
![Terraform](https://img.shields.io/badge/terraform_test-844FBA?style=flat-square&logo=terraform&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐⭐-critical?style=flat-square)
![Time](https://img.shields.io/badge/Time-120_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

Your platform team is publishing a `web-tier` module that fifty other engineers will consume. Once
it is published you cannot take breaking changes back. The module must therefore **defend its own
contract**: reject nonsense inputs at plan time with useful messages, assert its own invariants, and
ship with a test suite that runs without touching AWS.

**Skills under test:** module design, `variable` validation, `precondition` / `postcondition`,
`check` blocks, `optional()` object attributes, the `terraform test` framework, `mock_provider`,
`run` block dependencies, `override_resource`, and the difference between all of the above.

## Provided files

| File | Contents |
| :--- | :--- |
| `modules/web-tier/README.md` | **The contract.** Input and output names are fixed. Do not rename them. |
| `main.tf` | Root module skeleton with provider and `prefix`. |
| `tests/` | Empty. Your `.tftest.hcl` files go here. |
| `fixtures/` | Empty. Setup modules for integration tests go here. |

---

## Tasks

### 1. Build the module

Implement `modules/web-tier` producing:

- an ALB security group (ingress 80 from `allowed_cidrs`, egress all)
- an instance security group (ingress 80 **only from the ALB security group**, not from a CIDR)
- an internet-facing `aws_lb` across `subnet_ids`
- an `aws_lb_target_group` and `aws_lb_listener` on port 80
- an `aws_launch_template` using the latest AL2023 AMI resolved via data source
- an `aws_autoscaling_group` attached to the target group, using `capacity`, spread across the
  supplied subnets

Every resource must carry `var.tags` merged with `{ Name = var.name, Module = "web-tier" }`.

> [!NOTE]
> The module must **not** declare a `provider` block. It must **not** contain a `region` variable.
> A module that configures its own provider cannot be published to a registry and cannot be used
> with `for_each`. This is a hard requirement.

### 2. Defend the inputs with `validation`

Add `validation` blocks that reject, with a specific error message naming the offending value:

| Input | Rule |
| :--- | :--- |
| `name` | 3–20 chars, `^[a-z0-9-]+$`, must not start or end with `-` |
| `vpc_id` | must match `^vpc-[0-9a-f]{8,17}$` |
| `subnet_ids` | at least 2 entries, all distinct |
| `instance_type` | must be in the `t3`, `t3a` or `t4g` families |
| `capacity` | `min <= desired <= max`, and `max <= 10` — expressed as **two separate** validation blocks with distinct messages |
| `allowed_cidrs` | every entry must be a valid IPv4 CIDR |

> [!TIP]
> `can(cidrnetmask(x))` is the idiomatic CIDR check. `alltrue([for ...])` folds a list of checks
> into a single boolean. A validation block can reference **only** the variable it belongs to —
> cross-variable rules must go somewhere else. Task 3 is where.

### 3. Defend the invariants with `precondition` and `postcondition`

- **Precondition** on the ALB: the supplied `subnet_ids` must resolve to at least **two distinct
  availability zones**. Use a data source to look them up. Error message must list the AZs found.
- **Precondition** on the launch template: the resolved AMI must have `architecture = "x86_64"`
  when `instance_type` starts with `t3`, and `arm64` when it starts with `t4g`.
- **Postcondition** on the target group: `port` must equal 80.

> [!CAUTION]
> A `precondition` that references an attribute only known after apply will not fail the plan — it
> will fail the apply, halfway through creating resources. Choose your assertions so that they can
> be evaluated at plan time wherever possible, and be able to explain which of yours cannot.

### 4. Add a `check` block

Add a root-level `check` block (in the **root** module, not inside `web-tier`) that queries the ALB
DNS name with the `http` data source and warns — **without failing the apply** — if the response
status is not 200.

Explain in `NOTES.md` why this is a `check` block and not a `postcondition`.

### 5. Consume the module twice

In the root `main.tf`, call `web-tier` twice from a single `module` block using `for_each`:

```hcl
locals {
  tiers = {
    blue  = { capacity = { min = 1, max = 2, desired = 1 }, instance_type = "t3.micro" }
    green = { capacity = { min = 2, max = 4, desired = 2 }, instance_type = "t3.small" }
  }
}
```

Both tiers share one VPC and its subnets, which you create in the root module.

### 6. Write unit tests that never call AWS

Create `tests/validation.tftest.hcl` using `mock_provider "aws"`. It must contain `run` blocks
covering:

- a happy path that plans cleanly
- `name = "A"` → expect failure on the `name` validation
- `name = "-abc"` → expect failure
- `capacity = { min = 3, max = 2, desired = 3 }` → expect failure on the min/max rule
- `capacity = { min = 1, max = 20, desired = 1 }` → expect failure on the ceiling rule
- `instance_type = "m5.large"` → expect failure
- `allowed_cidrs = ["10.0.0.0/33"]` → expect failure

Each negative test must use `expect_failures` naming the exact variable.

```bash
terraform test -filter=tests/validation.tftest.hcl
```

must pass with zero AWS API calls. Prove it by running with no credentials in the environment.

### 7. Write an integration test that does call AWS

Create `tests/integration.tftest.hcl`:

- a `run` block with `module { source = "./fixtures/network" }` that builds a throwaway VPC and
  two subnets and exports their IDs
- a second `run` block that applies `web-tier` using the first run's outputs
- assertions on: `alb_dns_name` is non-empty and ends in `.elb.amazonaws.com`, `asg_name` contains
  `var.name`, `security_group_ids` has exactly the keys `alb` and `instance`

> [!TIP]
> `run` blocks share state within a test file and are torn down in reverse order automatically.
> You do **not** write a destroy step. If you find yourself writing one, you have misunderstood the
> framework.

### 8. Test the AZ precondition

Add a test that passes two subnets **in the same AZ** and expects the ALB precondition to fail.
This one cannot use `mock_provider` for the AZ data source — explain why in `NOTES.md`, and use
`override_data` to supply the fixed AZ values instead.

### 9. Prove the module is registry-ready

- `terraform fmt -recursive -check` returns clean
- `terraform validate` in `modules/web-tier` alone succeeds
- The module directory contains no `provider` block, no `backend` block and no `terraform.tfvars`
- Generate `modules/web-tier/README.md` input/output tables that match the implementation exactly

### 10. Destroy

```bash
terraform destroy -auto-approve
```

---

## Acceptance criteria

- [ ] `terraform test` passes all files
- [ ] Unit tests run with `AWS_ACCESS_KEY_ID` unset and still pass
- [ ] Every negative test fails for the *stated* reason, not incidentally
- [ ] Module contains no provider configuration
- [ ] `check` block produces a warning, not an error, when the ALB is not yet serving
- [ ] `NOTES.md` explains: check vs postcondition, and why `override_data` was needed in task 8
- [ ] `terraform fmt -recursive -check` clean

---

<details>
<summary><b>Hint 1 — validation vs precondition vs check vs postcondition</b></summary>

| Construct | Evaluated | Can reference | Failure effect |
| :--- | :--- | :--- | :--- |
| `variable ... validation` | before any graph work | **only its own variable** | plan halts |
| `precondition` | before the resource is created | anything already known | plan or apply halts |
| `postcondition` | after the resource is created | the resource's own attributes | apply halts, resource stays in state |
| `check ... assert` | after apply, every plan | anything, including data sources | **warning only** |

The exam loves this table. The `check` block is the only one that produces a warning rather than
stopping execution — that single fact is worth memorising.

</details>

<details>
<summary><b>Hint 2 — validation snippets</b></summary>

```hcl
variable "capacity" {
  type = object({
    min     = number
    max     = number
    desired = number
  })

  validation {
    condition     = var.capacity.min <= var.capacity.desired && var.capacity.desired <= var.capacity.max
    error_message = "capacity requires min <= desired <= max, got min=${var.capacity.min} desired=${var.capacity.desired} max=${var.capacity.max}."
  }

  validation {
    condition     = var.capacity.max <= 10
    error_message = "capacity.max must not exceed 10, got ${var.capacity.max}."
  }
}

variable "allowed_cidrs" {
  type    = list(string)
  default = ["0.0.0.0/0"]

  validation {
    condition     = alltrue([for c in var.allowed_cidrs : can(cidrnetmask(c))])
    error_message = "allowed_cidrs must all be valid IPv4 CIDR blocks."
  }
}
```

Multiple `validation` blocks in one variable are evaluated independently and all failures are
reported at once — which is why the task insists on two separate blocks for `capacity`.

</details>

<details>
<summary><b>Hint 3 — test file skeletons</b></summary>

```hcl
# tests/validation.tftest.hcl
mock_provider "aws" {}

variables {
  name       = "web"
  vpc_id     = "vpc-0123456789abcdef0"
  subnet_ids = ["subnet-aaaa1111", "subnet-bbbb2222"]
  capacity   = { min = 1, max = 2, desired = 1 }
}

run "happy_path" {
  command = plan
  module {
    source = "./modules/web-tier"
  }
}

run "rejects_short_name" {
  command = plan
  module {
    source = "./modules/web-tier"
  }
  variables {
    name = "A"
  }
  expect_failures = [var.name]
}
```

For task 8:

```hcl
run "same_az_rejected" {
  command = plan
  module { source = "./modules/web-tier" }

  override_data {
    target = data.aws_subnet.selected["subnet-aaaa1111"]
    values = { availability_zone = "us-east-1a" }
  }
  override_data {
    target = data.aws_subnet.selected["subnet-bbbb2222"]
    values = { availability_zone = "us-east-1a" }
  }

  expect_failures = [aws_lb.this]
}
```

`mock_provider` generates *random* values for computed attributes, so an AZ assertion under a plain
mock is non-deterministic — that is the answer to "why `override_data`".

</details>
