<div align="center">

# Challenge 01 — Foundation Repair & State Surgery

![VPC](https://img.shields.io/badge/Amazon_VPC-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![S3](https://img.shields.io/badge/Amazon_S3-569A31?style=flat-square&logo=amazons3&logoColor=white)
![EC2](https://img.shields.io/badge/Security_Groups-FF9900?style=flat-square&logo=amazonec2&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐-orange?style=flat-square)
![Time](https://img.shields.io/badge/Time-90_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-9-informational?style=flat-square)

</div>

## Scenario

A colleague left the company mid-sprint. Their networking baseline module was committed straight to
`main` without ever being run. Your job is to make it work, then prove you can move the resulting
infrastructure between state files without losing a single resource.

**Skills under test:** reading Terraform error output, type systems, expression syntax, resource
addressing, `terraform import`, `state mv`, `state rm`, output serialisation.

## Provided files

| File | Contents |
| :--- | :--- |
| `main.tf` | The broken configuration. Contains **at least eight** distinct faults. |
| `variables.tf` | Variable declarations. Some are wrong. One is missing entirely. |
| `terraform.tfvars.json` | Values. At least one value is incompatible with its declared type. |

---

## Tasks

### 1. Repair the configuration

Fix every fault until `terraform validate` passes and `terraform apply` completes. You may not
delete resources to make errors go away — the final infrastructure must contain:

- 1 VPC, 1 internet gateway, 4 subnets (2 public, 2 private), 1 public route table with 2 associations
- 3 S3 buckets, each holding one object with key `base.txt`
- 1 security group with 1 ingress rule and 1 egress rule

> [!NOTE]
> Subnet CIDRs **must** be computed with `cidrsubnet()` from `var.vpc_cidr`. If you hardcode
> `10.42.1.0/24` you lose the task even though the apply succeeds.

> [!CAUTION]
> One of the faults is not a syntax error and will not be caught by `terraform validate`. It only
> surfaces at plan or apply time as an AWS API error. Read the plan output carefully before you
> approve it.

### 2. Add the missing variable declaration

One variable is referenced by `main.tf` and supplied by nobody. Declare it with:

- a `type` constraint
- a `description`
- a `validation` block that rejects any value longer than 12 characters or containing uppercase

Supply its value **on the command line**, not in the tfvars file.

### 3. Output the values

Add output blocks producing exactly these names:

```sh
subnet_cidrs = {
  "private-1" = "10.42.11.0/24"
  "private-2" = "10.42.12.0/24"
  "public-1"  = "10.42.1.0/24"
  "public-2"  = "10.42.2.0/24"
}

bucket_names = [
  "prefix-fancy-mouse-alb-logs",
  "prefix-fancy-mouse-audit",
  "prefix-fancy-mouse-flowlogs",
]

sg_id       = "sg-05da12b59833d3732"
sg_rule_ids = ["sgr-009eccddbf2a81873", "sgr-0d8a9e1c6f4b2a7e5"]
vpc_summary = "vpc-0abc123 | 10.42.0.0/16 | 4 subnets"
```

Note that `bucket_names` is **sorted alphabetically** and `sg_rule_ids` contains **both** the
ingress and the egress rule ID.

### 4. Serialise outputs to disk

| Output | Destination file |
| :--- | :---: |
| `subnet_cidrs` | `network.json` |
| `bucket_names` | `buckets.txt` |
| `sg_id` + `sg_rule_ids` | `firewall.json` |
| `vpc_summary` | `summary.txt` |

`network.json` and `firewall.json` must be **valid JSON** — confirm with `jq . network.json`.
Generate them from the CLI, not with a `local_file` resource.

### 5. Amputate the firewall

- Delete the `aws_security_group`, `aws_vpc_security_group_ingress_rule` and
  `aws_vpc_security_group_egress_rule` blocks from your configuration.
- Delete `terraform.tfstate` and `terraform.tfstate.backup`.

> [!CAUTION]
> The security group and both rules **must still exist in AWS** when you are done with this task.
> If your file deletion strategy destroyed them, you have failed the challenge.

### 6. Import everything back

Reconstruct a state file containing **every** resource created in task 1, including the three you
just deleted the code for (you will need to write that code again).

- Use `import` blocks, not the `terraform import` command.
- After importing, `terraform plan` must report `No changes.`
- `random_pet` must be imported too. Work out what its import ID is.

> [!TIP]
> Importing a `for_each` resource requires the map key in the address. Importing a `count` resource
> requires the index. Getting the order of the `count` list wrong will produce a plan that destroys
> and recreates buckets — which is an instant fail.

### 7. Create a new object

Add an `aws_s3_object` that places `new.txt` with content `Success` into **only the bucket whose
name ends in `audit`**. Select that bucket dynamically; do not reference `[2]` or a literal name.

### 8. Detach an object from state

- Remove the `base.txt` object belonging to the `flowlogs` bucket from both your configuration and
  your state file.
- The object must remain in S3.
- Use the `removed` block, not `terraform state rm`.

> [!CAUTION]
> `removed` blocks default to *destroying*. Getting this wrong deletes the object and costs you the
> task. Read the block's arguments before you write it.

### 9. Destroy

```bash
terraform destroy -auto-approve
```

Then confirm nothing is left:

```bash
aws s3 ls | grep "$TF_VAR_prefix"
aws ec2 describe-vpcs --filters "Name=tag:Challenge,Values=01" --query 'Vpcs[].VpcId'
```

Both must return empty. Note that objects removed from state in task 8 will **not** be destroyed —
clean those up manually and say so in your notes.

---

## Acceptance criteria

- [ ] `terraform validate` clean, `terraform plan` reports `No changes` after task 6
- [ ] No hardcoded CIDR, AMI, ARN or bucket name anywhere in the configuration
- [ ] `jq . network.json` and `jq . firewall.json` both succeed
- [ ] Security group survived task 5
- [ ] `base.txt` in the flowlogs bucket survived task 8
- [ ] `aws s3api list-objects-v2 --bucket <audit-bucket>` shows both `base.txt` and `new.txt`
- [ ] Final destroy leaves nothing tagged `Challenge=01`

---

<details>
<summary><b>Hint 1 — Nudge</b> (fault categories, no locations given)</summary>

The faults fall into these categories. Count how many of each you have found:

1. A bare keyword used where a string literal is required.
2. A resource reference missing an intermediate attribute.
3. Two places where `each.value` was written as `each`.
4. A type constraint that is not valid HCL.
5. A type constraint that is valid but contradicts the data supplied.
6. A reference to a whole resource where an attribute is required — happens twice, once with an
   attribute that exists but is the wrong one.
7. A variable used but never declared.
8. A value in the tfvars file that is semantically wrong for how it is consumed in an expression.

</details>

<details>
<summary><b>Hint 2 — Method</b></summary>

- `map(object)` is not a type. Object types require an attribute schema:
  `map(object({ newbits = number, netnum = number, public = bool }))`.
- `environment` is declared `bool` but given `"production"`. Which one is wrong depends on what the
  tag should read — decide, then make both ends agree.
- `region` is set to `us-east-1b`, and the config then appends another AZ letter to it. An AZ is
  region + letter; a region is not an AZ.
- `gateway_id` on a route wants an IGW **id**, not an **arn**.
- `route_table_id` wants `.id`.
- For the import of `random_pet`: the resource's ID *is* the pet name. Read it off the created
  resources' names.
- Serialising outputs: `terraform output -json subnet_cidrs > network.json`, and for the combined
  firewall file build the object with `jq -n --argjson ...` or output a single map from Terraform.

</details>

<details>
<summary><b>Hint 3 — Key answers</b></summary>

```hcl
# provider default_tags
ManagedBy = "Terraform"          # was a bare keyword

# igw
vpc_id = aws_vpc.main.id         # was aws_vpc.id

# subnet
cidr_block        = cidrsubnet(var.vpc_cidr, each.value.newbits, each.value.netnum)
availability_zone = "${var.region}${each.value.public ? "a" : "b"}"   # region must be us-east-1

# route
gateway_id = aws_internet_gateway.this.id

# association
route_table_id = aws_route_table.public.id
```

Task 8's block:

```hcl
removed {
  from = aws_s3_object.readme[0]      # index of the flowlogs bucket

  lifecycle {
    destroy = false
  }
}
```

Task 7's dynamic selection:

```hcl
resource "aws_s3_object" "new" {
  bucket  = one([for b in aws_s3_bucket.logs : b.id if endswith(b.id, "audit")])
  key     = "new.txt"
  content = "Success"
}
```

</details>
