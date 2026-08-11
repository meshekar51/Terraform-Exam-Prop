<div align="center">

# Challenge 03 — Brownfield Import at Scale

![DynamoDB](https://img.shields.io/badge/Amazon_DynamoDB-4053D6?style=flat-square&logo=amazondynamodb&logoColor=white)
![S3](https://img.shields.io/badge/Amazon_S3-569A31?style=flat-square&logo=amazons3&logoColor=white)
![IAM](https://img.shields.io/badge/AWS_IAM-DD344C?style=flat-square&logo=amazonwebservices&logoColor=white)
![EC2](https://img.shields.io/badge/Amazon_EC2-FF9900?style=flat-square&logo=amazonec2&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-100_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-9-informational?style=flat-square)

</div>

## Scenario

An acquired company handed you an AWS account and a wiki page. There is no Terraform. There is no
CloudFormation. There is an application running on an EC2 instance that nobody is allowed to stop,
a versioned S3 bucket, a DynamoDB table, and an IAM role with an inline policy.

You have been asked to bring all of it under Terraform management **without a single second of
downtime and without recreating anything**.

**Skills under test:** `import` blocks, `-generate-config-out`, import ID formats (they differ wildly
per resource type), reconciling generated config with reality, `removed` blocks, `terraform state`
subcommands, `moved` after refactor.

## Provided files

| File | Contents |
| :--- | :--- |
| `base-folder/seed.sh` | Creates the legacy estate using **only the AWS CLI**. No Terraform involved. |
| `base-folder/teardown.sh` | Emergency cleanup. Using it instead of `terraform destroy` fails task 9. |
| `providers.tf` | Terraform and provider version pins, plus the `prefix` variable. |

---

## Tasks

### 1. Create the legacy estate

```bash
export TF_VAR_prefix="hesh-c03"     # lowercase, unique, <= 12 chars
export AWS_REGION=us-east-1
cd base-folder && ./seed.sh | tee ../ESTATE.txt
```

`ESTATE.txt` is your inventory. Note that the script deliberately does **not** print the security
group rule ID — you must discover it.

### 2. Build the discovery inventory

Without opening the console, produce `inventory.json` containing every resource you must import,
with its Terraform resource type and its import ID. Use the AWS CLI and `jq`.

Required shape:

```json
[
  { "address": "aws_s3_bucket.artifacts",      "type": "aws_s3_bucket",   "id": "hesh-c03-legacy-artifacts" },
  { "address": "aws_dynamodb_table.sessions",  "type": "aws_dynamodb_table", "id": "hesh-c03-sessions" }
]
```

There are **eleven** importable objects. Finding all eleven is most of the difficulty. Two of them
are sub-resources that the CLI does not obviously present as separate objects.

> [!TIP]
> `aws_s3_bucket_versioning` and `aws_s3_bucket_public_access_block` are separate resource types
> from `aws_s3_bucket`, each needing its own import block. The bucket name is the import ID for all
> three. Do not assume "one AWS thing = one Terraform resource".

### 3. Generate configuration

Write `imports.tf` containing an `import` block for every entry in `inventory.json`, then:

```bash
terraform plan -generate-config-out=generated.tf
```

Move the generated resources into sensibly named files (`s3.tf`, `iam.tf`, `network.tf`, `compute.tf`)
and delete `generated.tf`.

> [!CAUTION]
> Generated configuration is a starting point, not an answer. It will contain attributes that are
> read-only, attributes with default values written out explicitly, and at least one attribute
> that will cause a **replacement** if left as generated. Find it before you apply.

### 4. Reach zero-diff

```bash
terraform plan
```

must report `No changes. Your infrastructure matches the configuration.`

You are allowed to edit the generated configuration to match reality. You are **not** allowed to
edit reality to match the configuration.

> [!CAUTION]
> If your plan proposes to replace the EC2 instance, stop. Work out which attribute forces
> replacement and why the generator emitted it that way.

### 5. Replace hardcoded values with references

The generated config will hardcode IDs everywhere — subnet IDs inside the instance, the VPC ID
inside the subnet and the security group, the role name inside the instance profile.

Replace all intra-configuration references with proper resource references. After this task,
searching for `vpc-0`, `subnet-0`, `sg-0` and `ami-0` in your `.tf` files must return **nothing**
except inside `imports.tf`.

The AMI must come from an `aws_ami` data source that resolves to the same image currently attached
to the instance. Plan must still be `No changes`.

### 6. Modularise without moving a single resource

Restructure into child modules under `modules/`:

| Resources | Module |
| :--- | :---: |
| `aws_vpc`, `aws_subnet`, `aws_security_group`, `aws_vpc_security_group_ingress_rule` | `network` |
| `aws_instance`, `aws_iam_instance_profile`, `aws_ami` data source | `compute` |
| `aws_iam_role`, `aws_iam_role_policy` | `identity` |
| `aws_s3_bucket*`, `aws_dynamodb_table` | `data-stores` |

Use `moved` blocks so the refactor produces `0 to add, 0 to change, 0 to destroy`.

> [!NOTE]
> `moved` blocks for a monolith → module refactor live in the **root** module, because that is
> where the old address existed. Compare this with challenge 10, where a module's *internal*
> refactor requires the `moved` block to live inside the module. Knowing which is which is exam
> material.

### 7. Deliberately orphan a resource

The DynamoDB table is going to be managed by a different team's Terraform workspace. Remove it from
your configuration and state **without deleting it from AWS**, using a `removed` block.

Verify:

```bash
terraform state list | grep dynamodb        # must return nothing
aws dynamodb describe-table --table-name "${TF_VAR_prefix}-sessions" --query 'Table.TableStatus'
# must return ACTIVE
```

### 8. Adopt it back

The other team changed their mind. Bring the table back under management — but this time it must
live inside the `data-stores` child module at address
`module.data-stores.aws_dynamodb_table.sessions`.

Write the import block with the correct module-qualified address.

### 9. Destroy

Everything must come down with `terraform destroy`. If the destroy fails on the S3 bucket, work out
why (hint: task 1 enabled something) and fix it **in configuration**, not by emptying the bucket by
hand.

Confirm:

```bash
aws resourcegroupstaggingapi get-resources --tag-filters Key=Challenge,Values=03 \
  --query 'ResourceTagMappingList[].ResourceARN'
```

Empty array, or you have leftovers.

---

## Acceptance criteria

- [ ] `inventory.json` lists all 11 objects with correct import IDs
- [ ] `terraform plan` is `No changes` at tasks 4, 5, 6, and 8
- [ ] Zero replacements proposed at any point
- [ ] No literal AWS IDs outside `imports.tf`
- [ ] DynamoDB table survived task 7 and is back in state under the module address in task 8
- [ ] `terraform destroy` removes everything, including the versioned bucket
- [ ] `teardown.sh` was never executed

---

<details>
<summary><b>Hint 1 — The eleven objects</b></summary>

| # | Terraform type | Import ID format |
| :-: | :--- | :--- |
| 1 | `aws_s3_bucket` | bucket name |
| 2 | `aws_s3_bucket_versioning` | bucket name |
| 3 | `aws_s3_bucket_public_access_block` | bucket name |
| 4 | `aws_dynamodb_table` | table name |
| 5 | `aws_iam_role` | role name |
| 6 | `aws_iam_role_policy` | `role-name:policy-name` |
| 7 | `aws_iam_instance_profile` | profile name |
| 8 | `aws_vpc` | `vpc-xxxx` |
| 9 | `aws_subnet` | `subnet-xxxx` |
| 10 | `aws_security_group` | `sg-xxxx` |
| 11 | `aws_vpc_security_group_ingress_rule` | `sgr-xxxx` |
| — | `aws_instance` | `i-xxxx` |

That is twelve rows; the instance is the twelfth. The task says eleven *importable objects* because
the S3 bucket tagging is an attribute of the bucket, not a separate resource in the AWS provider 5.x
when using inline `tags`. If you counted `aws_s3_bucket_tagging` separately, you were not wrong —
just make sure your plan is clean either way.

Find the rule ID:

```bash
aws ec2 describe-security-group-rules \
  --filters "Name=group-id,Values=$SG_ID" \
  --query 'SecurityGroupRules[?!IsEgress].SecurityGroupRuleId' --output text
```

</details>

<details>
<summary><b>Hint 2 — The replacement trap</b></summary>

Config generation writes out the instance's `user_data` and `ami` faithfully, but it also emits
`associate_public_ip_address`, `source_dest_check`, `credit_specification` and sometimes
`ebs_block_device` blocks built from the *current* root volume. The root block device emitted as an
`ebs_block_device` rather than a `root_block_device` will force replacement.

Also watch `tags` vs `tags_all` — the generator sometimes emits both. `tags_all` is computed;
declaring it is an error.

The general method:

```bash
terraform plan | grep -E "forces replacement"
```

Then remove or correct exactly those attributes and re-plan.

</details>

<details>
<summary><b>Hint 3 — Tasks 7 and 9</b></summary>

```hcl
removed {
  from = aws_dynamodb_table.sessions
  lifecycle {
    destroy = false
  }
}
```

Then delete the `removed` block once applied, otherwise it will fight the re-import in task 8.

Task 8:

```hcl
import {
  to = module.data-stores.aws_dynamodb_table.sessions
  id = "${var.prefix}-sessions"
}
```

Task 9: the bucket has versioning enabled, so it holds non-current object versions and delete
markers. `force_destroy = true` on the `aws_s3_bucket` resource is the configuration-level fix.
Adding it is an in-place update, not a replacement.

</details>
