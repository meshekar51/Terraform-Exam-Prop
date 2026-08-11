<div align="center">

# Challenge 09 — Drift Detection & Reconciliation

![EC2](https://img.shields.io/badge/Amazon_EC2-FF9900?style=flat-square&logo=amazonec2&logoColor=white)
![CloudWatch](https://img.shields.io/badge/Amazon_CloudWatch-FF4F8B?style=flat-square&logo=amazoncloudwatch&logoColor=white)
![S3](https://img.shields.io/badge/Amazon_S3-569A31?style=flat-square&logo=amazons3&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-80_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

At 03:12 an on-call engineer made six changes in the AWS console to stop a page. They then went
back to sleep and told nobody. You arrive at 09:00 to a green dashboard and a state file that is
quietly lying.

Some of those six changes should be reverted. Some should be adopted into code. One of them should
be permanently ignored by Terraform. You have to decide which is which and implement all three
outcomes.

**Skills under test:** `terraform plan -refresh-only`, `apply -refresh-only`, `-detailed-exitcode`,
`-replace`, `-target`, `lifecycle { ignore_changes }`, `check` blocks with data-source assertions,
and knowing which drift Terraform can and cannot see.

## Provided files

| File | Contents |
| :--- | :--- |
| `base-folder/base.tf` | The estate as designed: SG, 2 instances, log group, versioned bucket. |
| `drift.sh` | Makes six out-of-band changes with the AWS CLI. |

---

## Tasks

### 1. Deploy the designed state

```bash
export TF_VAR_prefix="hesh-c09"
cd base-folder && terraform init && terraform apply -auto-approve
terraform show -json > ../before.json
```

### 2. Cause the incident

```bash
cd .. && ./drift.sh
```

Do **not** read `drift.sh` before completing task 3. Find the drift with Terraform, not by reading
the script. (Reading it afterwards to check your work is fine.)

### 3. Detect without changing anything

```bash
terraform plan -refresh-only
```

Produce `DRIFT-REPORT.md` with a table:

| # | Resource | Attribute | State says | Reality says | Detected by refresh-only? |
| :-: | :--- | :--- | :--- | :--- | :-: |

> [!CAUTION]
> `terraform plan` (without `-refresh-only`) mixes drift detection with configuration changes and
> will happily propose to fix the drift. `-refresh-only` shows you *only* the difference between
> state and reality, and proposes to update state, not infrastructure. Using the wrong one during
> an incident is how you reintroduce the outage.

### 4. Find the drift Terraform cannot see

At least one of the six changes does **not** appear in `-refresh-only` output. Identify it and
explain why in `DRIFT-REPORT.md`.

> [!TIP]
> Ask yourself: is the changed thing represented by a resource in my configuration at all? Terraform
> only refreshes objects it manages. An added security group rule that has no corresponding
> resource block is invisible to refresh — it will only surface as a *new* thing if something in
> your configuration owns the whole collection rather than individual members.

### 5. Use the exit code like a pipeline would

```bash
terraform plan -detailed-exitcode -refresh-only
echo "exit=$?"
```

Record the exit code and its meaning. Then write `drift-check.sh` that:

- exits 0 when there is no drift
- exits 2 and prints a summary when drift exists
- exits 1 on error

This is the script you would put on a nightly schedule.

### 6. Adopt: retention change is legitimate

The 30-day log retention was correct — compliance asked for it months ago and it was never coded.
Update the configuration so 30 days is the intended value. Plan must then show `No changes` for
that resource, with no state surgery.

### 7. Revert: SSH to the world is not acceptable

The `0.0.0.0/0` port 22 rule must be removed from AWS, and the deleted 443 rule must be restored.
Do this through Terraform, not the CLI.

For the added rule that Terraform does not manage, choose and implement one of:

- import it, then remove it via configuration, or
- restructure so the security group's rules are wholly managed and unmanaged rules are eliminated

Document which you chose and the trade-off.

### 8. Ignore: the tag will keep changing

Instance `app-0` was retagged `Owner=jenkins` and `Tier=web` by an automation you cannot turn off.
The `Owner` tag must be permitted to drift; the `Tier` tag must be enforced back to `app`.

Implement so that:

- `terraform plan` proposes to fix `Tier` and says nothing about `Owner`
- Re-running `drift.sh` again later still produces the same behaviour

> [!CAUTION]
> `ignore_changes = [tags]` ignores the whole map, including `Tier`. `ignore_changes = ["tags"]`
> as a string is wrong. You need per-key granularity, and the syntax for that is specific.

### 9. Force a rebuild of a healthy instance

The detailed-monitoring instance is suspected of having a corrupted root volume. Rebuild only that
one instance, without touching the other, and without changing any configuration.

```bash
terraform plan -replace='aws_instance.app[1]'
```

Then answer in `DRIFT-REPORT.md`: what is the difference between `-replace`, the deprecated
`terraform taint`, and `lifecycle { replace_triggered_by }`? When would you use `-target` and why
is it dangerous?

### 10. Add continuous verification, then destroy

Add a `check` block that asserts, on every plan, that no security group in this configuration has
an ingress rule open to `0.0.0.0/0` on port 22. It must produce a **warning**, not an error.

Prove it by re-running `drift.sh`'s SSH line and running `terraform plan`.

Then `terraform destroy -auto-approve`.

---

## Acceptance criteria

- [ ] `DRIFT-REPORT.md` accounts for all six changes and correctly identifies the invisible one
- [ ] `drift-check.sh` returns 0 / 2 / 1 appropriately
- [ ] Log retention adopted into config, no state surgery
- [ ] SSH-to-world removed and 443 restored, both via Terraform
- [ ] `Owner` tag drift ignored, `Tier` tag enforced, proven by re-running `drift.sh`
- [ ] `aws_instance.app[1]` replaced, `app[0]` has the same instance ID as `before.json`
- [ ] `check` block warns without failing the plan
- [ ] All resources destroyed

---

<details>
<summary><b>Hint 1 — the invisible drift</b></summary>

`drift.sh` adds a security group rule with `authorize-security-group-ingress`. Your configuration
manages `aws_vpc_security_group_ingress_rule.https` — one specific rule — and
`aws_security_group.app`, which in provider 5.x does **not** own its rules when they are declared
as separate resources.

So Terraform refreshes the rule it knows about (which was revoked → shows as needing recreation)
and the security group (whose own attributes did not change). The extra rule belongs to nobody.
Nothing detects it.

The two structural answers:

1. Import the rogue rule to a placeholder address, then delete the block → Terraform destroys it.
2. Use `aws_security_group` with inline `ingress` blocks, which *does* own the full rule set and
   will revoke anything not declared. Note the trade-off: inline and separate rule resources cannot
   be mixed on the same group, and inline blocks cause more churn.

</details>

<details>
<summary><b>Hint 2 — per-key tag ignoring</b></summary>

```hcl
resource "aws_instance" "app" {
  # ...
  lifecycle {
    ignore_changes = [tags["Owner"], tags_all["Owner"]]
  }
}
```

`ignore_changes` accepts a list of *expressions*, not strings, and index syntax works. You need
both `tags` and `tags_all` because `default_tags` on the provider populates the latter, and the
diff surfaces on both.

</details>

<details>
<summary><b>Hint 3 — the check block</b></summary>

```hcl
data "aws_vpc_security_group_rules" "app" {
  filter {
    name   = "group-id"
    values = [aws_security_group.app.id]
  }
}

check "no_open_ssh" {
  data "aws_vpc_security_group_rule" "each" {
    for_each               = toset(data.aws_vpc_security_group_rules.app.ids)
    security_group_rule_id = each.value
  }

  assert {
    condition = alltrue([
      for r in data.aws_vpc_security_group_rule.each :
      !(r.cidr_ipv4 == "0.0.0.0/0" && r.from_port <= 22 && r.to_port >= 22 && !r.is_egress)
    ])
    error_message = "A security group in this configuration allows SSH from the internet."
  }
}
```

A `check` block may contain **scoped data sources** — data sources that only exist within the check
and whose failure does not fail the run. That is the mechanism that makes post-apply verification
possible without making your apply brittle.

Exit-code reference for task 5: `0` = no changes, `1` = error, `2` = changes present.

</details>
