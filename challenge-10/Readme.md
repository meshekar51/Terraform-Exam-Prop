<div align="center">

# Challenge 10 — Private Module Registry & Versioning

![GitLab](https://img.shields.io/badge/GitLab_Registry-FC6D26?style=flat-square&logo=gitlab&logoColor=white)
![Terraform](https://img.shields.io/badge/Module_Versioning-844FBA?style=flat-square&logo=terraform&logoColor=white)
![VPC](https://img.shields.io/badge/Amazon_VPC-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-100_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

You are publishing `terraform-aws-netcore` to a private registry. Version 1.0.0 uses `count` for
subnets. Version 2.0.0 fixes that and renames a resource. Four teams already consume 1.0.0 in
production. Ship 2.0.0 without destroying anyone's VPC.

**Skills under test:** module publishing mechanics, semantic version constraints, the registry
protocol, `.terraform.lock.hcl` semantics, `init -upgrade`, `moved` blocks **inside** a module,
and diagnosing the specific HTTP failures the GitLab registry produces.

## Provided files

| File | Contents |
| :--- | :--- |
| `module-src/` | `terraform-aws-netcore` at v1.0.0. Uses `count`. |
| `.gitlab-ci.yml.example` | Publishing pipeline with two deliberately unexplained lines. |
| `consumers/` | Empty. Four consumer configurations go here. |

> [!NOTE]
> If you do not have a GitLab account, everything except tasks 2–4 works against a local filesystem
> "registry" using `source = "../module-src"` plus git tags and `source = "git::...?ref=v1.0.0"`.
> Do it with git tags at minimum — the versioning behaviour is the point, not the vendor.

---

## Tasks

### 1. Understand what makes a module publishable

Audit `module-src/` against registry requirements and list every violation and every compliance in
`AUDIT.md`. Check at least:

- naming convention `terraform-<PROVIDER>-<NAME>`
- no `provider` block, no `backend` block
- standard file layout
- `required_version` and `required_providers` present
- variables have descriptions and types
- outputs have descriptions
- `examples/` and `README.md` present

Fix everything you find.

### 2. Publish v1.0.0

Create a GitLab project, push `module-src/`, add the CI file, tag and publish.

```bash
git tag v1.0.0 && git push origin v1.0.0
```

Then verify via the registry API:

```bash
curl --header "PRIVATE-TOKEN: $GITLAB_TOKEN" \
  "https://gitlab.com/api/v4/projects/$PROJECT_ID/packages"
```

### 3. Diagnose the five classic publishing failures

The pipeline file contains two lines whose purpose is not documented. Before you run it, predict
what breaks without each. Then, in `AUDIT.md`, describe the symptom and fix for each of these five
real failures:

| Symptom | Root cause you must identify |
| :--- | :--- |
| CI job exits immediately with no output | image entrypoint behaviour |
| `pre-receive hook declined` on `git push` | branch/tag protection |
| Registry lists version `v1.0.2`, Terraform cannot resolve `~> 1.0` | version string format |
| `401 Unauthorized` from `curl` | wrong auth header for the token type |
| `terraform init` fails with a JSON parse error on credentials | file encoding |

> [!TIP]
> Four of those five have bitten every person who has ever set this up. The version string one is
> the sneakiest: the GitLab Terraform Module Registry rejects or misfiles a leading `v`. The tag
> is `v1.0.2`; the **published version** must be `1.0.2`. That is what `${CI_COMMIT_TAG#v}` is for.

### 4. Configure Terraform authentication to the registry

Set up credentials without putting a token in a `.tf` file. Use either
`~/.terraformrc` with a `credentials` block, or the `TF_TOKEN_gitlab_com` environment variable.

Explain in `AUDIT.md` how the environment-variable form derives its name from the hostname, and why
that matters for CI.

### 5. Trace the registry protocol

With `TF_LOG=TRACE terraform init 2>&1 | tee init.log`, extract and document the **five HTTP steps**
Terraform performs to resolve a registry module source. Put the actual URLs from your log into
`AUDIT.md`.

> [!TIP]
> The five steps are: service discovery at `/.well-known/terraform.json` → version listing →
> constraint resolution → a redirect carrying `X-Terraform-Get` → download and local extraction into
> `.terraform/modules/`. Being able to recite this is a standard exam question, and being able to
> read it out of a TRACE log is how you debug it in real life.

### 6. Build four consumers with different constraints

| Consumer | Constraint | Expected resolved version after task 8 |
| :--- | :--- | :--- |
| `consumers/team-a` | `version = "1.0.0"` | 1.0.0 |
| `consumers/team-b` | `version = "~> 1.0"` | latest 1.x |
| `consumers/team-c` | `version = ">= 1.0, < 3.0"` | latest 2.x |
| `consumers/team-d` | `source = "../module-src"` (local path) | n/a |

Apply `team-a` and `team-b` for real.

> [!CAUTION]
> `team-d` must have **no** `version` argument. Adding one to a local-path module produces
> `Invalid combination of source and version`. Reproduce that error deliberately and paste it into
> `AUDIT.md`.

### 7. Understand what the lock file locks

```bash
cat consumers/team-b/.terraform.lock.hcl
cat consumers/team-b/.terraform/modules/modules.json
```

Answer in `AUDIT.md`:

- Does `.terraform.lock.hcl` pin module versions? Prove it.
- Where is the resolved module version actually recorded?
- What is the **only** defence against a registry-sourced module silently changing under you?
- What does a `h1:` hash cover versus a `zh:` hash?

### 8. Ship a breaking v2.0.0

Modify `module-src/` so that:

1. `aws_subnet.public` moves from `count` to `for_each`, keyed by AZ name
2. The resource label changes from `public` to `public_tier`
3. A `private_subnet_cidrs` variable is added, creating private subnets and a NAT gateway
4. `public_subnet_ids` output changes from a list to a **map keyed by AZ**

Tag and publish `2.0.0`.

### 9. Upgrade a live consumer with zero destroys

`team-b` is on 1.0.x. Change its constraint to `~> 2.0` and upgrade.

```bash
terraform init -upgrade
terraform plan
```

The plan **must** report `0 to change, 0 to destroy` for the pre-existing VPC, subnets, IGW and
route table. Only the new private subnets and NAT gateway may be added.

> [!CAUTION]
> This is the whole challenge. The `moved` blocks required here live **inside the module**, using
> addresses relative to the module — not in the consumer's root. Writing
> `moved { from = module.net.aws_subnet.public[0] }` in the consumer is wrong and will not work
> for consumers who nest the module one level deeper.

Also handle: `team-c`'s constraint now resolves to 2.x on its next `init -upgrade`. Verify it does,
and that `team-a` is unaffected.

### 10. Version-bump forensics and destroy

Document in `AUDIT.md` four distinct ways a module version bump can destroy live resources:

1. an attribute that forces replacement changes default (e.g. AZ selection)
2. a naming convention change in a `Name` or `bucket` argument
3. a resource label rename
4. wrapping resources in a nested module, adding a `module.` segment to every state address

For each, state the remediation (`moved` block or `terraform state mv`) and which one you used.

Then destroy every consumer.

---

## Acceptance criteria

- [ ] Module published as `1.0.0` and `2.0.0` with no `v` prefix in the registry version
- [ ] `AUDIT.md` documents all five publishing failures and all five registry HTTP steps with real URLs
- [ ] The `Invalid combination of source and version` error is reproduced verbatim
- [ ] Lock file questions answered correctly with evidence
- [ ] `team-b` upgrade plan shows 0 destroys for pre-existing resources
- [ ] `moved` blocks are inside the module, using module-relative addresses
- [ ] `team-a` still resolves 1.0.0 after everything

---

<details>
<summary><b>Hint 1 — moved blocks inside a module</b></summary>

In `module-src/main.tf` at v2.0.0:

```hcl
moved {
  from = aws_subnet.public[0]
  to   = aws_subnet.public_tier["us-east-1a"]
}

moved {
  from = aws_subnet.public[1]
  to   = aws_subnet.public_tier["us-east-1b"]
}

moved {
  from = aws_route_table_association.public[0]
  to   = aws_route_table_association.public_tier["us-east-1a"]
}
```

Relative addresses. No `module.` prefix. Terraform composes the module path automatically for
whichever consumer loads it, at whatever nesting depth.

The awkward part: the module author must know the AZ ordering the consumers used, because `count`
indices were positional. This is exactly why `count` is a poor choice for anything a module
publishes — you inherit an ordering contract you can never renegotiate. Say so in `AUDIT.md`.

</details>

<details>
<summary><b>Hint 2 — lock file answers</b></summary>

`.terraform.lock.hcl` records **provider** dependencies only: source address, resolved version,
version constraint, and hashes. It says nothing about modules.

Module versions live in `.terraform/modules/modules.json`, which is a build artifact, is not
committed, and is regenerated by `init`. There is no module lock file.

Therefore the **only** defence for a registry-sourced module is the `version` argument in the
`module` block, and you should pin it tightly (`= 2.1.0` or `~> 2.1.0`) for anything you cannot
afford to have change.

`zh:` = "zip hash", the legacy hash of the provider distribution zip as published in the registry.
`h1:` = the current dirhash of the extracted package. `terraform providers lock -platform=...`
populates hashes for platforms other than the one you ran on, which is what you need for a Linux
CI agent when you develop on macOS or Windows.

</details>

<details>
<summary><b>Hint 3 — credential env var naming</b></summary>

`TF_TOKEN_` + the hostname with dots replaced by underscores:

```
gitlab.com                 → TF_TOKEN_gitlab_com
app.terraform.io           → TF_TOKEN_app_terraform_io
tf.internal.corp.example   → TF_TOKEN_tf_internal_corp_example
```

Hyphens in the hostname must be encoded as double underscores (`__`). This form beats
`~/.terraformrc` in CI because there is no file to write, no file to leak, and no BOM to corrupt —
which is the fifth failure in task 3.

</details>
