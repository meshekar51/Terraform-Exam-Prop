<div align="center">

# Challenge 14 — Policy as Code & Governance

![Sentinel](https://img.shields.io/badge/Sentinel-6F42C1?style=flat-square&logo=hashicorp&logoColor=white)
![OPA](https://img.shields.io/badge/OPA_Rego-7D9199?style=flat-square&logo=openpolicyagent&logoColor=white)
![HCP](https://img.shields.io/badge/HCP_Terraform-000000?style=flat-square&logo=hashicorp&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-90_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

`violations.tf` is a configuration that a well-meaning engineer will submit on a Friday afternoon.
It contains seven governance violations, and every one of them will apply successfully. Your job is
to make sure it never reaches AWS — by writing the policies first, watching them fail, and only
then fixing the code.

**Skills under test:** `terraform show -json` plan structure, Sentinel policy authoring and testing,
Rego and `conftest`, enforcement levels (advisory / soft-mandatory / hard-mandatory), cost
estimation gating, and where policy sits relative to `validate`, `check` blocks and CI.

## Provided files

| File | Contents |
| :--- | :--- |
| `violations.tf` | Seven governance violations. Deliberately applies cleanly. |
| `policies/sentinel/` | Empty. Sentinel policies and `sentinel.hcl` go here. |
| `policies/opa/` | Empty. Rego policies go here. |

> [!WARNING]
> Do **not** apply `violations.tf`. It provisions an `m5.24xlarge` and a `db.m5.4xlarge`, which
> would cost roughly $8/hour. This challenge works entirely from `terraform plan -out`. If you
> apply it by accident, destroy immediately.

---

## Tasks

### 1. Find the violations by hand first

Read `violations.tf` and list all seven in `POLICY-NOTES.md` before writing any policy. Categorise
each as security, cost, or compliance. There are also two violations that are **not** obvious from
reading a single resource — they only appear when you consider the configuration as a whole.

### 2. Produce a machine-readable plan

```bash
export TF_VAR_prefix="hesh-c14"
terraform init
terraform plan -out=tfplan
terraform show -json tfplan | jq > tfplan.json
```

Then map the plan structure in `POLICY-NOTES.md`:

- Where do proposed resource changes live?
- What does `.change.actions` contain for create, update, replace and delete?
- What is `.prior_state` versus `.planned_values` versus `.configuration`?
- Why can `.change.after` contain `null` for values that are known only after apply, and what does
  `.change.after_unknown` do about it?

> [!TIP]
> Policy written against `planned_values` sees the final resolved values. Policy written against
> `configuration` sees the expressions, including references. Most real policies need
> `resource_changes`. Knowing which of the three to reach for is the actual skill here.

### 3. Write the seven checks in `jq` first

Before Sentinel or Rego, express each rule as a `jq` filter that outputs the offending addresses.
This proves you understand the data before you fight a policy language.

```bash
# example: unencrypted storage
jq -r '.resource_changes[]
  | select(.change.after.storage_encrypted == false)
  | .address' tfplan.json
```

### 4. Write Sentinel policies

Create at least these, with a `sentinel.hcl` policy set:

| Policy | Rule | Enforcement |
| :--- | :--- | :--- |
| `restrict-regions` | Only `us-east-1`, `us-west-2`, `eu-west-1` | hard-mandatory |
| `require-tags` | Every taggable resource has `Service`, `Env`, `CostCentre` | soft-mandatory |
| `no-public-ingress` | No `0.0.0.0/0` on ports other than 80 and 443 | hard-mandatory |
| `require-encryption` | S3, EBS and RDS encrypted at rest | hard-mandatory |
| `restrict-instance-types` | Only `t3.*`, `t4g.*`, `m5.large`, `m5.xlarge` | soft-mandatory |
| `no-iam-star` | No policy statement with `Action: "*"` and `Resource: "*"` | hard-mandatory |
| `no-public-rds` | `publicly_accessible` must be false | hard-mandatory |

Explain each enforcement level choice in `POLICY-NOTES.md`, including who can override a
soft-mandatory failure and what happens on advisory.

### 5. Test the policies without running Terraform

Generate mock data and write `sentinel test` cases:

```bash
# from HCP Terraform: download the plan mocks for a run
# or generate locally from tfplan.json
sentinel test -verbose
```

Each policy needs at least one **pass** case and one **fail** case. A policy suite with only fail
cases will happily pass a plan that creates nothing.

> [!CAUTION]
> A policy that returns `true` because the collection it filtered was empty is the single most
> common policy bug. Write a test where the resource type exists but is compliant, *and* a test
> where the resource type is absent entirely, and make sure you know which result you want in each.

### 6. Write the equivalent in Rego

Implement the same seven rules as Rego and run them with `conftest`:

```bash
conftest test --policy policies/opa tfplan.json
```

Then write a comparison in `POLICY-NOTES.md`:

| Dimension | Sentinel | OPA/Rego |
| :--- | :--- | :--- |
| Licensing / availability | | |
| Where it runs | | |
| Enforcement levels | | |
| Testing story | | |
| Learning curve | | |

### 7. Cost gating

Extract the plan's resource footprint and enforce a monthly budget of $500. Either use HCP
Terraform's cost estimation, or compute it from a static price map you build yourself.

Fail the run and print the three most expensive proposed resources.

### 8. Fix the configuration

Now change `violations.tf` until every policy passes. Rules:

- Do **not** weaken a policy to make the config pass
- Do **not** delete a resource to avoid a rule — each resource must exist in a compliant form
- The region change will force replacement of everything; that is expected and fine here

Re-run all three gates (jq, Sentinel, Rego) and capture clean output.

### 9. Place policy correctly in the lifecycle

In `POLICY-NOTES.md`, position each of these on a timeline from "developer's keyboard" to "AWS API
call", and state what each can and cannot catch:

`terraform fmt` → `terraform validate` → `variable validation` → `precondition` → **policy** →
`postcondition` → `check` block → runtime detection (Config, Security Hub)

Include a worked example of something that **only** policy can catch and something that policy
**cannot** catch.

### 10. Wire it into automation

Add the policy gate to a pipeline (reuse challenge 11's if you did it):

- policy runs on the saved plan file, not on a re-plan
- hard-mandatory failure blocks the apply stage
- soft-mandatory failure requires an override with a recorded justification
- policy results published as a build artifact

---

## Acceptance criteria

- [ ] All seven violations identified by hand before any policy was written
- [ ] `jq` filters produce the offending addresses for each rule
- [ ] Sentinel policy set with correct enforcement levels and passing `sentinel test`
- [ ] Every policy has both a pass and a fail test, including an empty-collection test
- [ ] Rego equivalents pass under `conftest`
- [ ] Cost gate fails the original config and passes the fixed one
- [ ] Fixed configuration passes all gates with no policy weakened
- [ ] `POLICY-NOTES.md` includes the plan-structure map, the Sentinel/OPA comparison and the lifecycle timeline

---

<details>
<summary><b>Hint 1 — the seven, plus the two non-obvious ones</b></summary>

Obvious:

1. Region `ap-northeast-3` is outside the allow-list
2. Public access block fully disabled on the reports bucket
3. Security group open to `0.0.0.0/0` on all TCP ports
4. `m5.24xlarge` instance
5. Unencrypted root volume and unencrypted RDS storage
6. RDS `publicly_accessible = true` with a plaintext root password
7. IAM role trusting `AWS: "*"` with an `Action: "*", Resource: "*"` policy

Non-obvious, only visible across resources:

- **No tags anywhere.** No resource carries `Service`, `Env` or `CostCentre`, and there is no
  `default_tags` on the provider. A per-resource policy catches this; a per-resource *review*
  usually does not.
- **The trust policy plus the permission policy together** are the real finding. Either alone is
  bad practice; combined, they are account takeover from any AWS principal on Earth. Policies that
  evaluate resources in isolation miss this class entirely — which is a point worth making in
  `POLICY-NOTES.md`.

</details>

<details>
<summary><b>Hint 2 — Sentinel skeleton</b></summary>

```python
import "tfplan/v2" as tfplan

allowed_regions = ["us-east-1", "us-west-2", "eu-west-1"]

providers = filter tfplan.providers as _, p {
    p.name is "aws"
}

violations = filter providers as _, p {
    p.config.region.constant_value not in allowed_regions
}

main = rule {
    length(violations) is 0
}
```

```hcl
# sentinel.hcl
policy "restrict-regions" {
  source            = "./restrict-regions.sentinel"
  enforcement_level = "hard-mandatory"
}

policy "require-tags" {
  source            = "./require-tags.sentinel"
  enforcement_level = "soft-mandatory"
}
```

Enforcement levels:

- **advisory** — logs, never blocks
- **soft-mandatory** — blocks, but a user with `Manage Policy Overrides` can override with a comment
- **hard-mandatory** — blocks, no override possible, the run must be fixed

</details>

<details>
<summary><b>Hint 3 — Rego skeleton and the empty-collection trap</b></summary>

```rego
package terraform.encryption

import future.keywords.in

deny contains msg if {
    some rc in input.resource_changes
    rc.type == "aws_db_instance"
    "create" in rc.change.actions
    rc.change.after.storage_encrypted == false
    msg := sprintf("%s: RDS storage must be encrypted", [rc.address])
}
```

The empty-collection trap in Rego terms: `deny` is a partial set, so if no resource matches, the set
is empty and the plan passes. That is usually correct. But a rule phrased as "at least one bastion
must exist" cannot be written as a `deny` over resources — there are none to iterate. It has to be
written as a `count(...) == 0` check over the whole input. Sentinel has the same shape problem with
`filter` returning an empty map.

Write one policy of each kind so you have felt the difference.

</details>
