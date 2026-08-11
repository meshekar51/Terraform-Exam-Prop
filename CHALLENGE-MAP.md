<div align="center">

# Challenge Map

![Terraform](https://img.shields.io/badge/Terraform-844FBA?style=flat-square&logo=terraform&logoColor=white)
![AWS](https://img.shields.io/badge/AWS-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)

Skill matrix, AWS service coverage, and three suggested paths through the set.

</div>

---

## Suggested paths

### Path A — Exam sprint (2 weeks, ~20 hours)

Do these in order. They cover every graded objective with the least overlap.

```
01 → 02 → 12 → 03 → 06 → 05 → 09 → 04 → 08 → 15
```

Skip 07, 10, 11, 13, 14 unless you have time — they are real-world heavy and exam-light.

### Path B — Production readiness (4 weeks)

```
01 → 02 → 03 → 06 → 05 → 09 → 07 → 08 → 10 → 11 → 14 → 04 → 13 → 15
```

### Path C — Weakest-first diagnostic

Run challenge 12 cold. Whatever you fail tells you where to go:

| You struggled with | Go to |
| :--- | :--- |
| `for` expressions, grouping, `flatten` | 06, then 12 again |
| Types, `try`, `can`, conversion | 01, then 12 again |
| `setproduct`, `cidrsubnet` | 06, 15 |
| You did fine | 04 and 15 |

---

## Skill matrix

Legend: ● primary focus  ○ practised in passing

| Skill | 01 | 02 | 03 | 04 | 05 | 06 | 07 | 08 | 09 | 10 | 11 | 12 | 13 | 14 | 15 |
| :--- |:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| Reading Terraform errors | ● | ○ | ● | ○ | ○ | ○ | ● | ○ | ● | ● | ● | ○ | ○ | ○ | ○ |
| Type system & constraints | ● | ○ | ○ | ● | | ● | | ○ | | | | ● | ○ | | ○ |
| `for_each` vs `count` | ○ | ● | ○ | ○ | | ● | ○ | | | ● | | ○ | ● | | ● |
| `moved` blocks | ○ | ● | ● | | | | | | | ● | | | | | ● |
| `removed` blocks | ● | | ● | | | | | | | | | | | | ○ |
| `import` blocks | ● | | ● | | ○ | | | | ○ | | | | | | |
| Config generation | | | ● | | | | | | | | | | | | |
| Module authoring | | | ○ | ● | | ○ | ● | | | ● | | | ○ | | ● |
| Module versioning | | | | ○ | | | | | | ● | | | | | |
| `terraform test` | | | | ● | | | | | | ○ | | | | ○ | |
| Validation / preconditions | ○ | | | ● | | ○ | | | | | | | | ○ | |
| `check` blocks | | | | ● | | | | | ● | | | | | ○ | |
| Backends & migration | | | | | ● | | | ○ | | | ● | | | | ● |
| Workspaces | | | | | ● | | | | | | ○ | | | | |
| Remote state sharing | | | | | ● | | | | | | ○ | | | | ● |
| State surgery | ● | ○ | ● | | ● | | | | ○ | | | | | | ● |
| Locking & `force-unlock` | | | | | ● | | | | | | ○ | | | | |
| Provider aliases | | | | | | | ● | | | | | | | | ○ |
| Multi-identity auth | | | ○ | | | | ● | ○ | | | ● | | | | |
| OIDC federation | | | | | | | ○ | | | | ● | | | | |
| Secrets & sensitivity | | | | | ○ | | ○ | ● | | | ● | | ○ | ○ | |
| Ephemeral / write-only | | | | | | | | ● | | | | | | | |
| Drift detection | ○ | | ○ | | | | | | ● | | ○ | | | | ● |
| `dynamic` blocks | | | | ○ | | ● | | | | | | | | | ○ |
| Expressions & functions | ○ | ○ | | ○ | | ● | ○ | | | | ○ | ● | ● | ○ | ● |
| External data (CSV/JSON/YAML) | ○ | | ● | | | ● | | | | | ○ | ● | ● | ● | |
| `templatefile` | | | | | | ● | | | | | | ○ | | | |
| CI/CD automation | | | | ○ | ○ | | | | ○ | ● | ● | | | ● | |
| Plan JSON / exit codes | | | | | | | | | ● | | ● | | | ● | |
| Policy as code | | | | ○ | | | | | | | ○ | | | ● | |
| Cost awareness | | ○ | | | | | ○ | ● | | | | ○ | | ● | ● |

---

## AWS service coverage

| Service | Challenges |
| :--- | :--- |
| VPC, subnets, route tables, IGW, NAT | 01, 05, 06, 07, 10, 11, 15 |
| VPC peering (cross-region) | 07 |
| Security groups & rules | 01, 02, 03, 05, 06, 09, 11, 14, 15 |
| EC2 instances | 02, 03, 05, 06, 09, 14 |
| EBS volumes & attachments | 02, 06 |
| Elastic IPs | 02 |
| AMI data sources | 02, 03, 04, 06, 09 |
| Auto Scaling & launch templates | 04 |
| Application Load Balancer | 04, 15 |
| ECS Fargate, ECR | 15 |
| Lambda, API Gateway, EventBridge, SQS | 13 |
| DynamoDB | 03, 05, 13 |
| RDS | 08, 14 |
| S3 (buckets, versioning, PAB, replication) | 01, 03, 05, 07, 08, 09, 11, 14 |
| KMS | 08 |
| Secrets Manager & SSM Parameter Store | 08 |
| IAM users, roles, policies, instance profiles | 01, 03, 07, 11, 13, 14 |
| IAM OIDC identity providers | 11 |
| CloudWatch Logs & alarms | 09, 13, 15 |
| Application Auto Scaling | 15 |
| Resource Groups Tagging API | 03, 09, 15 |

---

## What each challenge will actually cost you

Rough figures for `us-east-1`, assuming you destroy at the end of the session.

| # | Main cost driver | Est. cost if left running 2h | Est. cost if left running a week |
| :-: | :--- | ---: | ---: |
| 01 | nothing billable beyond a VPC | $0.00 | $0.00 |
| 02 | 5 × t3.micro + 5 EIPs | $0.15 | $12 |
| 03 | 1 × t3.micro | $0.02 | $1.75 |
| 04 | 2 × ALB + ASG instances | $0.15 | $23 |
| 05 | nothing billable beyond state storage | $0.01 | $0.10 |
| 06 | 6 × t3/EBS | $0.20 | $17 |
| 07 | cross-region peering + S3 replication | $0.05 | $1 |
| 08 | **RDS db.t4g.micro + 20 GiB** | $0.06 | $12 |
| 09 | 2 × t3.micro | $0.04 | $3.50 |
| 10 | 2 × VPC + NAT gateway in v2 | $0.10 | $32 |
| 11 | minimal | $0.02 | $2 |
| 12 | **nothing at all** | $0.00 | $0.00 |
| 13 | Lambda + SQS + DynamoDB on demand | $0.00 | $0.20 |
| 14 | **nothing — plan only** | $0.00 | $0.00 |
| 15 | ALB + 3-4 Fargate tasks + NAT | $0.20 | $45 |

> [!WARNING]
> NAT gateways (challenges 10 and 15) are the silent killer at ~$32/month each plus data
> processing, and they are easy to leave behind because nothing obviously "runs" on them. Elastic
> IPs are billed when **not** attached, which catches people after a partial destroy. Run
> `./scripts/cost-guard.sh`.

---

## Difficulty honesty

| Challenge | Where people actually lose | Typical first-attempt outcome |
| :--- | :--- | :--- |
| 01 | The non-syntax fault that only appears at apply | Passes on second attempt |
| 02 | Getting all 20 `moved` blocks right | Passes, but slowly |
| 03 | Finding all the sub-resources; the replacement trap | Often needs the hints |
| 04 | `override_data` and the empty-mock non-determinism | Frequently abandoned partway |
| 05 | `-migrate-state` vs `-reconfigure`; cross-state move | Passes |
| 06 | Three-level `flatten`; stable `for_each` keys | Passes on second attempt |
| 07 | Credential precedence — the auditor silently being you | Nearly everyone fails task 7 first time |
| 08 | Write-only arg version semantics | Passes |
| 09 | Realising which drift is invisible | Nearly everyone misses it |
| 10 | `moved` blocks inside the module, not the consumer | The core insight; often needs hint 1 |
| 11 | The `sub` claim format | One character wrong = `AccessDenied` with no detail |
| 12 | Grouping mode `...`; setproduct ordering | The highest failure rate of all fifteen |
| 13 | Perpetual diff on the event pattern | Passes |
| 14 | Empty-collection policies that pass vacuously | Passes, then fails review |
| 15 | Doing the two refactors in one apply | Requires restarting from the base folder |
