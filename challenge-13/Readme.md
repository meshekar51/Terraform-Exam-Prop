<div align="center">

# Challenge 13 — Serverless Event Pipeline

![Lambda](https://img.shields.io/badge/AWS_Lambda-FF9900?style=flat-square&logo=awslambda&logoColor=white)
![APIGateway](https://img.shields.io/badge/API_Gateway-FF4F8B?style=flat-square&logo=amazonapigateway&logoColor=white)
![SQS](https://img.shields.io/badge/Amazon_SQS-FF4F8B?style=flat-square&logo=amazonsqs&logoColor=white)
![DynamoDB](https://img.shields.io/badge/Amazon_DynamoDB-4053D6?style=flat-square&logo=amazondynamodb&logoColor=white)
![EventBridge](https://img.shields.io/badge/EventBridge-FF4F8B?style=flat-square&logo=amazonwebservices&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-100_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

An event pipeline: HTTP API → ingest Lambda → SQS → processor Lambda → DynamoDB, with EventBridge
rules driven by a JSON file and a dead-letter queue for everything that fails.

The interesting parts are not the AWS services. They are: how Terraform decides a Lambda has
changed, why your function keeps redeploying when nothing changed, why it *stops* redeploying when
something did change, and what replaces the deprecated `null_resource`.

**Skills under test:** `archive_file`, source-hash-driven redeployment, `terraform_data`,
`replace_triggered_by`, `depends_on` with implicit vs explicit ordering, IAM least privilege built
from data, `jsonencode` / `jsondecode` round-tripping, and `create_before_destroy`.

## Provided files

| File | Contents |
| :--- | :--- |
| `src/ingest/index.py` | HTTP handler. |
| `src/processor/index.py` | SQS batch handler. Reads `FEATURE_FLAGS` from the environment. |
| `events/routing.json` | Four EventBridge rules. One is disabled and must not be created. |
| `providers.tf` | Provider pins, `prefix`, `stage`, `feature_flags`. |

---

## Tasks

### 1. Package the functions

Use `archive_file` to zip each function directory. Do **not** commit the zips, and do not build
them with a shell script.

Requirements:

- output path under `${path.module}/build/`
- `build/` gitignored
- both functions packaged by a single `data "archive_file"` block using `for_each`

### 2. Deploy the compute

Create for each function: an IAM role, a CloudWatch log group with explicit retention, and the
`aws_lambda_function` itself. Python 3.12, `index.handler`, 256 MB, 30 s timeout.

> [!CAUTION]
> If you let Lambda create its own log group implicitly, `terraform destroy` will leave it behind
> and the next apply will fail with `ResourceAlreadyExistsException`. Create the log group
> explicitly, and make the function depend on it. Work out whether that dependency is implicit or
> whether you need `depends_on`.

### 3. Make redeployment correct

Deploy, then change one line in `src/processor/index.py` and run `terraform plan`.

- If the plan shows no change, your packaging is wrong.
- If the plan shows a change every time even with no edits, your packaging is *also* wrong.

Fix both directions. Then document in `NOTES.md` the difference between `source_code_hash`,
`filename` and the `archive_file` `output_base64sha256`, and why timestamps in the zip cause the
second failure mode.

### 4. Queue, DLQ and event source mapping

- A main SQS queue with a 30 s visibility timeout matched to the Lambda timeout
- A DLQ with a redrive policy at `maxReceiveCount = 3`
- An `aws_lambda_event_source_mapping` with `batch_size = 10` and partial batch response enabled

> [!TIP]
> Visibility timeout must be **at least** the function timeout, and AWS recommends 6×. If they are
> equal, a slow invocation makes the message visible again mid-execution and it gets processed
> twice. Encode the relationship in HCL rather than writing two independent numbers.

### 5. DynamoDB and least-privilege IAM

One on-demand table with a partition key `event_id` and a GSI on `stage`.

Build each role's policy from a data structure so that the permissions are derived, not typed:

```hcl
locals {
  permissions = {
    ingest    = { sqs = ["SendMessage", "GetQueueUrl"], dynamodb = [] }
    processor = { sqs = ["ReceiveMessage", "DeleteMessage", "GetQueueAttributes"], dynamodb = ["PutItem", "Query"] }
  }
}
```

Resource ARNs must be references, never wildcards. The processor's `Query` must be scoped to the
GSI ARN as well as the table ARN — work out why that is two ARNs and not one.

### 6. EventBridge rules from JSON

Create one `aws_cloudwatch_event_rule` and one `aws_cloudwatch_event_target` block, `for_each` over
`events/routing.json`.

- `legacy-sync` is `enabled: false` and must **not** be created at all
- `event_pattern` comes from `jsonencode` of the decoded `pattern` object
- rules with a `retry` block set `retry_policy` on the target; rules without it use AWS defaults
- every target has the DLQ configured

Expected: **3 rules created**. Prove it with `terraform state list | grep event_rule | wc -l`.

> [!CAUTION]
> `jsondecode` then `jsonencode` does not always round-trip to a byte-identical string, and
> EventBridge patterns are compared as strings by the provider. If your plan shows the event pattern
> changing on every apply even though the file has not changed, you have found this. Fix it in
> configuration, not by ignoring the diff.

### 7. Feature flags and forced redeployment

The processor reads `FEATURE_FLAGS` from its environment. Changing `var.feature_flags` must update
the Lambda's environment **and** force a new version to be published.

Implement using `terraform_data` as a change tracker plus `lifecycle { replace_triggered_by }` on
the `aws_lambda_function_alias` (or a versioned alias of your choosing).

Then answer in `NOTES.md`:

- What did `terraform_data` replace, and why was that thing deprecated?
- What is the difference between `terraform_data` used as a trigger and `null_resource` with a
  `triggers` map?
- Why is `replace_triggered_by` a `lifecycle` argument rather than an ordinary reference?

### 8. Prove the pipeline end to end

- Invoke the API with `curl` and confirm a 202
- Put an event on the bus with `aws events put-events` matching `OrderCreated`
- Put an event matching `PaymentFailed` with `amount = 50` and confirm it does **not** match (the
  pattern requires `> 100`)
- Force three failures and confirm messages land in the DLQ

Capture all four in `PROOF.md` with the CLI commands and their output.

### 9. Zero-downtime function update

Add `publish = true` and an alias `live`. Change the function code and apply.

Requirement: the alias must never point at a nonexistent version, and the plan must not show the
alias being destroyed and recreated. Explain in `NOTES.md` where `create_before_destroy` does and
does not help here.

### 10. Destroy

```bash
terraform destroy -auto-approve
aws logs describe-log-groups --log-group-name-prefix "/aws/lambda/${TF_VAR_prefix}" \
  --query 'logGroups[].logGroupName'
```

Must be empty. If it is not, revisit task 2.

---

## Acceptance criteria

- [ ] Both functions packaged by one `archive_file` block with `for_each`
- [ ] Editing source triggers exactly one function update; editing nothing triggers none
- [ ] Exactly 3 EventBridge rules; `legacy-sync` absent from state and from AWS
- [ ] Event pattern does not diff on repeat plans
- [ ] No `Resource = "*"` in any IAM policy
- [ ] Visibility timeout derived from the function timeout, not independently hardcoded
- [ ] `PROOF.md` shows a 202, a matched event, a deliberately unmatched event, and DLQ arrival
- [ ] `NOTES.md` answers all questions in tasks 3, 7 and 9
- [ ] No orphaned log groups after destroy

---

<details>
<summary><b>Hint 1 — packaging and hashing</b></summary>

```hcl
data "archive_file" "fn" {
  for_each = toset(["ingest", "processor"])

  type        = "zip"
  source_dir  = "${path.module}/src/${each.key}"
  output_path = "${path.module}/build/${each.key}.zip"
}

resource "aws_lambda_function" "fn" {
  for_each = data.archive_file.fn

  filename         = each.value.output_path
  source_code_hash = each.value.output_base64sha256
  # ...
}
```

Without `source_code_hash`, Terraform compares only `filename` — which never changes — so code edits
are invisible. With `filename` alone plus a shell-built zip, mtimes inside the archive change on
every build and the hash changes every run. `archive_file` normalises timestamps, which is exactly
why it exists and why hand-rolled `zip` in a `local-exec` is the wrong tool.

</details>

<details>
<summary><b>Hint 2 — the event pattern round-trip</b></summary>

```hcl
locals {
  routing = jsondecode(file("${path.module}/events/routing.json"))
  rules   = { for r in local.routing.rules : r.name => r if r.enabled }
}

resource "aws_cloudwatch_event_rule" "this" {
  for_each = local.rules

  name          = "${var.prefix}-${each.key}"
  description   = try(each.value.description, null)
  event_pattern = jsonencode(each.value.pattern)
}
```

The perpetual-diff trap: AWS normalises the pattern server-side (key ordering, whitespace), so the
value read back differs from what you sent. `jsonencode` of a decoded object produces
lexicographically-ordered keys deterministically, which usually resolves it. If it does not, the
correct fix is to compare normalised forms — not `ignore_changes`, which would hide genuine pattern
edits.

</details>

<details>
<summary><b>Hint 3 — terraform_data and replace_triggered_by</b></summary>

```hcl
resource "terraform_data" "flags" {
  input = var.feature_flags
}

resource "aws_lambda_alias" "live" {
  name             = "live"
  function_name    = aws_lambda_function.fn["processor"].function_name
  function_version = aws_lambda_function.fn["processor"].version

  lifecycle {
    replace_triggered_by = [terraform_data.flags]
  }
}
```

`terraform_data` replaced `null_resource` for the "I need a resource whose only job is to hold a
value and change when it changes" pattern. `null_resource` required the `null` provider;
`terraform_data` is built in, so it works with no provider dependency — which matters in air-gapped
and locked-down CI environments.

`replace_triggered_by` lives in `lifecycle` because it is a *planning instruction*, not a data
dependency. It accepts only references to resources or resource attributes — not arbitrary
expressions, not variables, not locals. That restriction catches people out constantly.

</details>
