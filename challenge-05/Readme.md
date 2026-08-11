<div align="center">

# Challenge 05 — Remote State, Workspaces & Locking

![S3](https://img.shields.io/badge/Amazon_S3-569A31?style=flat-square&logo=amazons3&logoColor=white)
![DynamoDB](https://img.shields.io/badge/Amazon_DynamoDB-4053D6?style=flat-square&logo=amazondynamodb&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-90_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

Everything is in local state on one laptop. That laptop is yours, and you are going on holiday.
Migrate to a locked remote backend, split the estate across workspaces, publish the network layer
for other teams to consume, then deliberately break a lock and recover from it.

**Skills under test:** backend configuration, partial backend config, `init -migrate-state` vs
`-reconfigure`, workspaces and `terraform.workspace`, workspace key prefixes, `terraform_remote_state`,
`state pull` / `push` / `mv` / `rm`, `force-unlock`, and state file hygiene.

## Provided files

| File | Contents |
| :--- | :--- |
| `base-folder/bootstrap.tf` | Creates the state bucket (versioned, encrypted) and lock table. |
| `network.tf` | The network layer. Backend block deliberately missing. |
| `envs/` | Empty. `dev` and `prod` consumers go here. |

---

## Tasks

### 1. Bootstrap the backend infrastructure

```bash
export TF_VAR_prefix="hesh-c05"
cd base-folder && terraform init && terraform apply -auto-approve
terraform output
```

> [!NOTE]
> The bootstrap workspace stays on **local** state. Explain in `NOTES.md` why storing the state
> bucket's own state in that bucket is a bootstrapping problem, and what the standard resolutions
> are.

### 2. Apply the network locally first

From `challenge-05/`, apply `network.tf` with the default local backend. Confirm
`terraform.tfstate` exists and contains one VPC and two subnets.

### 3. Migrate to S3 with locking — using partial configuration

Add a backend block that specifies **only** `bucket`, `key` and `region` inline. Supply the lock
configuration and workspace key prefix from a **separate `backend.hcl` file** at init time.

```bash
terraform init -backend-config=backend.hcl -migrate-state
```

Requirements:

- state key must be `network/terraform.tfstate`
- locking must use the DynamoDB table from task 1
- `workspace_key_prefix` must be `env`
- after migration, the local `terraform.tfstate` must contain no resources

> [!CAUTION]
> `-migrate-state` and `-reconfigure` are not synonyms. One copies your existing state to the new
> backend; the other discards the association and starts fresh. Using the wrong one here loses your
> state and you get to redo task 2. Write down which is which in `NOTES.md` before you run it.

Verify the object landed where you expect:

```bash
aws s3 ls "s3://${TF_VAR_prefix}-tfstate/" --recursive
```

### 4. Create workspaces

```bash
terraform workspace new dev
terraform workspace new prod
```

Apply in both. Then answer, with evidence from `aws s3 ls`:

- What is the full S3 key of the `dev` state?
- What is the full S3 key of the `default` state?
- Why are they structured differently?

Put the three answers in `NOTES.md`.

### 5. Publish outputs for consumers

Add outputs to the network layer: `vpc_id`, `subnet_ids` (a map keyed `a` / `b`), `vpc_cidr`.
Apply in all three workspaces.

> [!TIP]
> A `terraform_remote_state` data source can only read what the producing configuration explicitly
> outputs. Consumers cannot reach into resources. This is a feature, and it is a question on the
> exam.

### 6. Build the consumers

Create `envs/dev` and `envs/prod`, each with its own S3 backend state key
(`app/dev/terraform.tfstate`, `app/prod/terraform.tfstate`).

Each must:

- read the matching network workspace via `terraform_remote_state`
- create a security group and one `t3.micro` instance in subnet `a`
- contain **zero** hardcoded VPC, subnet or CIDR values

> [!CAUTION]
> `terraform_remote_state` with a `workspace` argument reads a *different workspace of the same
> configuration*. Getting `dev` to read `prod`'s network is a silent, plausible-looking failure —
> your instance will come up in the wrong VPC and nothing will error. Verify the VPC ID.

### 7. Move a resource between state files

The security group in `envs/dev` should have belonged to the network layer all along.

Move `aws_security_group.this` from the `envs/dev` state into the network layer's `dev` workspace
state, **without destroying it**, and have both configurations plan clean afterwards.

You will need `terraform state mv -state-out=`, or a pull/edit/push cycle, plus configuration
changes on both sides.

### 8. Break a lock and recover

In terminal 1:

```bash
terraform plan -lock-timeout=0 &     # or start an apply and Ctrl-Z it
```

In terminal 2, attempt an apply. Capture the exact error output, including the lock ID, into
`LOCK-ERROR.txt`.

Then release the lock properly with `terraform force-unlock`.

> [!CAUTION]
> `force-unlock` requires the exact lock ID as an argument, deliberately. There is no
> `--all` flag and there should not be. Explain in `NOTES.md` what you would check *before* running
> force-unlock in a real incident, and what happens if two applies genuinely run concurrently.

### 9. Inspect and repair state directly

```bash
terraform state pull > snapshot.json
jq '.serial, .lineage, (.resources | length)' snapshot.json
```

- What is `serial` and what increments it?
- What is `lineage` and what happens if you push a state with a different one?
- What is `version` vs `terraform_version`?

Answers in `NOTES.md`. Then push the identical snapshot back and observe what Terraform says.

### 10. Tear down in the correct order

Destroy the consumers first, then all three network workspaces, then the workspaces themselves,
then the bootstrap.

```bash
terraform workspace select default
terraform workspace delete dev
```

Note what happens if you try to delete a workspace whose state is non-empty, and what
`-force` does.

---

## Acceptance criteria

- [ ] `backend.hcl` exists and holds the lock table + workspace prefix; the inline block holds only bucket/key/region
- [ ] `aws s3 ls` shows `network/terraform.tfstate` and `env/dev/network/terraform.tfstate`
- [ ] Consumers contain no hardcoded IDs and provably read the correct workspace
- [ ] Security group survived the cross-state move in task 7; both sides plan clean
- [ ] `LOCK-ERROR.txt` contains a real lock ID, path, operation and `Who`
- [ ] `NOTES.md` answers every question posed in tasks 1, 4, 8 and 9
- [ ] All state objects and the lock table are gone at the end

---

<details>
<summary><b>Hint 1 — Partial backend configuration</b></summary>

```hcl
terraform {
  backend "s3" {
    bucket = "hesh-c05-tfstate"
    key    = "network/terraform.tfstate"
    region = "us-east-1"
  }
}
```

```hcl
# backend.hcl — NOT a .tf file, and not committed with secrets in it
dynamodb_table       = "hesh-c05-tflocks"
workspace_key_prefix = "env"
encrypt              = true
```

Note that AWS provider 6.x / Terraform 1.11+ also supports `use_lockfile = true` for S3-native
locking, which removes the DynamoDB table entirely. Do both if you have time — knowing that the
DynamoDB table is now optional is current exam-relevant knowledge.

</details>

<details>
<summary><b>Hint 2 — Workspace key layout</b></summary>

With `workspace_key_prefix = "env"` and `key = "network/terraform.tfstate"`:

```
network/terraform.tfstate            <- the "default" workspace, prefix NOT applied
env/dev/network/terraform.tfstate    <- workspace "dev"
env/prod/network/terraform.tfstate   <- workspace "prod"
```

The `default` workspace is special-cased and does not receive the prefix. People get this wrong
constantly, then wonder why their `default` state is not where they expected.

</details>

<details>
<summary><b>Hint 3 — Cross-state move</b></summary>

```bash
# in envs/dev
terraform state pull > /tmp/dev.tfstate
terraform state mv -state=/tmp/dev.tfstate \
  -state-out=/tmp/network-dev.tfstate \
  aws_security_group.this aws_security_group.shared
```

Then in the network layer with workspace `dev` selected, `terraform state push` the merged file —
after bumping `serial` and matching `lineage`. The cleaner route on modern Terraform is a `removed`
block on the source side plus an `import` block on the destination side, which never touches raw
JSON. Do it that way, and write down in `NOTES.md` why it is safer.

</details>
