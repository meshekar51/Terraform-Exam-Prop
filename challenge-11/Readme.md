<div align="center">

# Challenge 11 — CI/CD with Azure DevOps + OIDC

![AzureDevOps](https://img.shields.io/badge/Azure_DevOps-0078D7?style=flat-square&logo=azuredevops&logoColor=white)
![IAM](https://img.shields.io/badge/IAM_OIDC-DD344C?style=flat-square&logo=amazonwebservices&logoColor=white)
![S3](https://img.shields.io/badge/S3_Backend-569A31?style=flat-square&logo=amazons3&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐⭐-critical?style=flat-square)
![Time](https://img.shields.io/badge/Time-120_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

Terraform runs on your laptop today. Security has mandated that all AWS access from CI be
short-lived and keyless, and that no plan may be applied without a human approving the exact plan
that was reviewed.

You are building the pipeline. The starter pipeline file works and is a security incident.

**Skills under test:** OIDC federation and trust-policy subject claims, saved plan files, plan/apply
separation, `-detailed-exitcode`, `terraform show -json` in automation, backend configuration from
the environment, why the provider `region` must be explicit in HCL, and approval gates.

## Provided files

| File | Contents |
| :--- | :--- |
| `oidc-bootstrap/main.tf` | Skeleton. The OIDC provider and role are yours to write. |
| `pipelines/azure-pipelines.yml.broken` | A pipeline with **seven or more** faults. |
| `envs/dev`, `envs/prod` | Empty environment roots. |

> [!NOTE]
> No Azure DevOps organisation? Every task except 3, 6 and 9 works with GitHub Actions or GitLab CI
> by changing the OIDC issuer and the subject claim. Do the exercise; the claim format is the
> transferable knowledge.

---

## Tasks

### 1. Build the environments

`envs/dev` and `envs/prod` each create: a VPC, one subnet, a security group and an S3 bucket. Both
use an S3 backend with partial configuration (bucket and key from `-backend-config` at init time).

Requirements:

- provider `region` set **explicitly in HCL**
- no `profile` argument anywhere
- environment-specific values come from `dev.tfvars` / `prod.tfvars`

> [!CAUTION]
> Relying on a local `~/.aws/config` profile for the region is the single most common reason a
> configuration that works on a laptop fails on a build agent. The agent has no such file. Set
> `region` in HCL or via `AWS_REGION`, and prefer HCL so it is reviewable.

### 2. Create the OIDC trust

In `oidc-bootstrap/`, create:

- an `aws_iam_openid_connect_provider` for Azure DevOps
  (`https://vstoken.dev.azure.com/<your-org-id>`)
- an IAM role `<prefix>-tfpipeline-dev` whose trust policy allows `sts:AssumeRoleWithWebIdentity`
  from that provider, with a condition on the `sub` claim scoped to **one** service connection
- a second role `<prefix>-tfpipeline-prod` scoped separately
- permission policies: dev role gets what dev needs; prod role gets what prod needs. Neither gets
  `*`.

> [!CAUTION]
> The subject claim format is `sc://<org>/<project>/<service-connection-name>`. A trust policy with
> `"sub": "*"` will work perfectly and means any pipeline in any project in your organisation can
> assume your production role. That is an automatic fail on this challenge and a genuine finding in
> a real audit.

Also add a condition on `aud`. Explain in `PIPELINE-NOTES.md` what each of `iss`, `sub` and `aud`
constrains, and what a "confused deputy" attack looks like here.

### 3. Wire the service connection

Create an AWS service connection in Azure DevOps using workload identity federation (not access
keys), pointing at the dev role. Repeat for prod.

Record the resulting `sub` claim value and confirm it matches your trust policy exactly.

### 4. Fix the broken pipeline

Open `pipelines/azure-pipelines.yml.broken`. Find and fix every fault. There are at least seven.
Categories:

- two hardcoded secrets
- an unpinned tool version
- a plan that is not the plan being applied
- a missing approval gate
- an unhandled exit condition
- a backend that will not initialise on the agent
- a missing artifact handoff

List each fault, its category and its fix in `PIPELINE-NOTES.md`.

### 5. Implement plan/apply separation properly

The apply stage must apply **the exact plan file** produced by the plan stage. Not a re-plan.

```bash
terraform plan -out=tfplan -input=false -lock-timeout=5m
terraform show -json tfplan > tfplan.json
# publish tfplan AND the lock file as a pipeline artifact
```

```bash
# apply stage, after downloading the artifact
terraform apply -input=false tfplan
```

> [!TIP]
> A saved plan is bound to a specific state serial. If someone else applies in between, your
> `terraform apply tfplan` fails with a "saved plan is stale" error rather than silently applying
> something you never reviewed. That failure is the feature. Do not work around it by re-planning
> in the apply stage.

Also handle: the plan file contains the full resource diff, including any sensitive values. State
in `PIPELINE-NOTES.md` how you protect the artifact and why publishing it to a public build feed
would be a breach.

### 6. Use the exit code to skip empty applies

```bash
terraform plan -detailed-exitcode -out=tfplan
```

- `0` → no changes → skip the apply stage entirely
- `2` → changes → proceed to approval
- `1` → error → fail the build

Implement this with a pipeline output variable and a stage condition.

### 7. Machine-readable plan gating

From `tfplan.json`, produce a summary and enforce two rules **in the pipeline**, failing the build
if violated:

```bash
jq -r '.resource_changes[] | select(.change.actions[] | contains("delete")) | .address' tfplan.json
```

- **Rule A:** any `delete` action in `prod` requires an explicit `ALLOW_DESTROY=true` pipeline
  variable, otherwise fail
- **Rule B:** no resource may be created without a `CostCentre` tag

Post the summary as a build annotation or a PR comment.

### 8. Add a human approval gate

Prod apply must require approval from a specific group, must time out after 24 hours, and must
display the plan summary in the approval prompt.

Use an Azure DevOps Environment with approval checks — not a manual intervention task in the job.
Explain the difference in `PIPELINE-NOTES.md`.

### 9. Prove keylessness

Run the pipeline and capture, in `PIPELINE-NOTES.md`:

- the output of `aws sts get-caller-identity` from inside the job, showing an assumed-role ARN
- the session duration
- evidence that no `AWS_SECRET_ACCESS_KEY` exists in the environment
  (`env | grep -c AWS_SECRET` → 0)

Then rotate: delete the service connection, recreate it, and confirm nothing in AWS needed to
change. That is the point of federation.

### 10. Destroy

Add a manually-triggered destroy pipeline that requires typing the environment name as a runtime
parameter, then use it. Explain why `terraform destroy -auto-approve` on a schedule is a bad idea
even in a lab.

---

## Acceptance criteria

- [ ] Zero long-lived AWS credentials anywhere in the repository or pipeline variables
- [ ] Trust policy conditions on `iss`, `sub` (scoped to one service connection) and `aud`
- [ ] Dev and prod use separate roles with separate permission sets
- [ ] Apply consumes the artifact plan file, never re-plans
- [ ] Exit code 0 skips apply; exit code 2 requires approval
- [ ] Rules A and B enforced from `tfplan.json`, with a demonstrated failing run for each
- [ ] `PIPELINE-NOTES.md` covers all seven faults, the claim explanation, and the artifact risk
- [ ] `aws sts get-caller-identity` in the job shows an assumed role, not a user

---

<details>
<summary><b>Hint 1 — the trust policy</b></summary>

```hcl
data "aws_iam_policy_document" "trust" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.azdo.arn]
    }

    condition {
      test     = "StringEquals"
      variable = "vstoken.dev.azure.com/${var.azure_devops_org_id}:aud"
      values   = ["api://AzureADTokenExchange"]
    }

    condition {
      test     = "StringEquals"
      variable = "vstoken.dev.azure.com/${var.azure_devops_org_id}:sub"
      values   = ["sc://${var.azure_devops_org}/${var.azure_devops_project}/${var.service_connection_name}"]
    }
  }
}
```

`StringEquals` on `sub`, not `StringLike`. If you need a wildcard, you have a design problem, not a
policy problem.

</details>

<details>
<summary><b>Hint 2 — the seven faults</b></summary>

1. `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` hardcoded — replace with the OIDC service connection task.
2. `TF_VAR_db_password` in plaintext YAML — move to a secret variable group or, better, a managed secret.
3. `TF_VERSION: latest` — unpinned; a minor release changes plan output and can break the build overnight.
4. Apply re-runs `terraform plan` implicitly by calling `apply` with no plan file — applies whatever is true at apply time, not what was reviewed.
5. No approval gate between plan and apply.
6. No handling of exit codes — a plan with an error still proceeds.
7. `terraform init` with no `-backend-config` and no partial config — the agent cannot know the bucket.
8. (Bonus) No artifact publish/download, so the two stages cannot share anything anyway.
9. (Bonus) `$(environment)` is never defined.
10. (Bonus) Installing Terraform by `wget` of `${TF_VERSION}` = `latest` produces a 404 — that URL pattern requires a concrete version.

</details>

<details>
<summary><b>Hint 3 — plan gating with jq</b></summary>

```bash
# Rule A
DELETES=$(jq -r '[.resource_changes[] | select(.change.actions | index("delete"))] | length' tfplan.json)
if [ "$DELETES" -gt 0 ] && [ "${ALLOW_DESTROY:-false}" != "true" ]; then
  jq -r '.resource_changes[] | select(.change.actions | index("delete")) | .address' tfplan.json
  echo "##vso[task.logissue type=error]$DELETES resources would be destroyed"
  exit 1
fi

# Rule B
jq -r '
  .resource_changes[]
  | select(.change.actions | index("create"))
  | select((.change.after.tags // {}) | has("CostCentre") | not)
  | .address
' tfplan.json
```

Note `index("delete")` rather than `contains("delete")` — `contains` on an array of strings does
substring matching on each element and will match `"delete"` inside `"delete_after_create"`
semantics you did not intend. This kind of jq subtlety is exactly what breaks real policy gates.

</details>
