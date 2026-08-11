<div align="center">

<img src="https://raw.githubusercontent.com/hashicorp/terraform/main/website/public/img/docs/terraform-logo.png" alt="Terraform" height="70"/>
&nbsp;&nbsp;&nbsp;&nbsp;
<img src="https://upload.wikimedia.org/wikipedia/commons/9/93/Amazon_Web_Services_Logo.svg" alt="AWS" height="60"/>

# Terraform on AWS — Professional Challenge Lab

**15 lengthy, deliberately nasty, exam-shaped challenges.**
Built for the *HashiCorp Certified: Terraform Authoring and Operations Professional* lab exam
and for people who actually have to run this stuff in production on Monday morning.

[![Terraform](https://img.shields.io/badge/Terraform-1.12.x-844FBA?style=for-the-badge&logo=terraform&logoColor=white)](https://developer.hashicorp.com/terraform)
[![HashiCorp](https://img.shields.io/badge/HashiCorp-HCP_Terraform-000000?style=for-the-badge&logo=hashicorp&logoColor=white)](https://app.terraform.io)
[![AWS](https://img.shields.io/badge/AWS-Provider_6.x-FF9900?style=for-the-badge&logo=amazonwebservices&logoColor=white)](https://registry.terraform.io/providers/hashicorp/aws/latest)
[![Linux](https://img.shields.io/badge/Shell-Linux_bash-FCC624?style=for-the-badge&logo=linux&logoColor=black)](https://www.gnu.org/software/bash/)

[![GitLab](https://img.shields.io/badge/GitLab-Module_Registry-FC6D26?style=for-the-badge&logo=gitlab&logoColor=white)](https://docs.gitlab.com/ee/user/packages/terraform_module_registry/)
[![Azure DevOps](https://img.shields.io/badge/Azure_DevOps-OIDC_Pipelines-0078D7?style=for-the-badge&logo=azuredevops&logoColor=white)](https://learn.microsoft.com/en-us/azure/devops/pipelines/)
[![Sentinel](https://img.shields.io/badge/Sentinel-Policy_as_Code-6F42C1?style=for-the-badge&logo=hashicorp&logoColor=white)](https://developer.hashicorp.com/sentinel)
[![OPA](https://img.shields.io/badge/OPA-Rego-7D9199?style=for-the-badge&logo=openpolicyagent&logoColor=white)](https://www.openpolicyagent.org/)

![Challenges](https://img.shields.io/badge/Challenges-15-success?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-140%2B-blue?style=flat-square)
![Difficulty](https://img.shields.io/badge/Difficulty-Hard-critical?style=flat-square)
![Cost](https://img.shields.io/badge/Est._AWS_cost-%3C%20%2415_if_you_destroy-important?style=flat-square)

</div>

---

## Why this exists

The Professional exam is **not** multiple choice. You get a browser-based Linux box, a real AWS
account, roughly four hours, and a grader that inspects three things independently:

| What is graded | What it means |
| :--- | :--- |
| **Your configuration** | Does the HCL do what was asked, in the way that was asked? |
| **Your state file** | Are addresses, module paths and resource identities correct? |
| **Live AWS infrastructure** | Does the thing actually exist, with the right attributes? |

That is why every challenge here ends with *"prove it"* criteria that touch all three. A challenge
that "works" but leaves an orphaned resource, a tainted address or a hardcoded value scores zero.

> [!IMPORTANT]
> Every challenge is written so that **the naive solution fails**. There is always at least one
> trap: a resource that will be destroyed when it should be moved, a value that only exists after
> apply, a provider that authenticates as the wrong principal, a CSV row that must be filtered out.

---

## The challenges

| # | Challenge | Core skill | AWS services | Difficulty | Time |
| :-: | :--- | :--- | :--- | :-: | :-: |
| [01](challenge-01) | Foundation Repair & State Surgery | Fix broken HCL, import, `state mv/rm` | ![VPC](https://img.shields.io/badge/-VPC-FF9900?logo=amazonwebservices&logoColor=white) ![EC2](https://img.shields.io/badge/-EC2-FF9900?logo=amazonec2&logoColor=white) ![S3](https://img.shields.io/badge/-S3-569A31?logo=amazons3&logoColor=white) | ⭐⭐⭐ | 90m |
| [02](challenge-02) | `count` → `for_each` Without Downtime | `moved` blocks, identity stability | ![EC2](https://img.shields.io/badge/-EC2-FF9900?logo=amazonec2&logoColor=white) ![EBS](https://img.shields.io/badge/-EBS-FF9900?logo=amazonwebservices&logoColor=white) | ⭐⭐⭐⭐ | 75m |
| [03](challenge-03) | Brownfield Import at Scale | `import` blocks, config generation, `removed` | ![DynamoDB](https://img.shields.io/badge/-DynamoDB-4053D6?logo=amazondynamodb&logoColor=white) ![S3](https://img.shields.io/badge/-S3-569A31?logo=amazons3&logoColor=white) ![IAM](https://img.shields.io/badge/-IAM-DD344C?logo=amazonwebservices&logoColor=white) | ⭐⭐⭐⭐ | 100m |
| [04](challenge-04) | Module Authoring & `terraform test` | Contracts, validation, mocks | ![ALB](https://img.shields.io/badge/-ELB-8C4FFF?logo=amazonwebservices&logoColor=white) ![ASG](https://img.shields.io/badge/-ASG-FF9900?logo=amazonec2&logoColor=white) | ⭐⭐⭐⭐⭐ | 120m |
| [05](challenge-05) | Remote State, Workspaces & Locking | Backends, migration, `force-unlock` | ![S3](https://img.shields.io/badge/-S3-569A31?logo=amazons3&logoColor=white) ![DynamoDB](https://img.shields.io/badge/-DynamoDB-4053D6?logo=amazondynamodb&logoColor=white) | ⭐⭐⭐⭐ | 90m |
| [06](challenge-06) | Dynamic Blocks & Data-Driven Networking | `dynamic`, `flatten`, `templatefile` | ![VPC](https://img.shields.io/badge/-VPC-FF9900?logo=amazonwebservices&logoColor=white) ![EC2](https://img.shields.io/badge/-EC2-FF9900?logo=amazonec2&logoColor=white) | ⭐⭐⭐⭐ | 90m |
| [07](challenge-07) | Multi-Region & Multi-Account Providers | Aliases, `providers = {}`, assume-role | ![Route53](https://img.shields.io/badge/-Route_53-8C4FFF?logo=amazonroute53&logoColor=white) ![S3](https://img.shields.io/badge/-S3-569A31?logo=amazons3&logoColor=white) | ⭐⭐⭐⭐⭐ | 110m |
| [08](challenge-08) | Secrets, Sensitive & Ephemeral Values | State exposure, write-only args | ![RDS](https://img.shields.io/badge/-RDS-527FFF?logo=amazonrds&logoColor=white) ![Secrets](https://img.shields.io/badge/-Secrets_Manager-DD344C?logo=amazonwebservices&logoColor=white) | ⭐⭐⭐⭐ | 80m |
| [09](challenge-09) | Drift Detection & Reconciliation | `-refresh-only`, `-replace`, `check` | ![EC2](https://img.shields.io/badge/-EC2-FF9900?logo=amazonec2&logoColor=white) ![CloudWatch](https://img.shields.io/badge/-CloudWatch-FF4F8B?logo=amazoncloudwatch&logoColor=white) | ⭐⭐⭐⭐ | 80m |
| [10](challenge-10) | Private Module Registry & Versioning | Publishing, constraints, lock file | ![GitLab](https://img.shields.io/badge/-GitLab-FC6D26?logo=gitlab&logoColor=white) ![VPC](https://img.shields.io/badge/-VPC-FF9900?logo=amazonwebservices&logoColor=white) | ⭐⭐⭐⭐ | 100m |
| [11](challenge-11) | CI/CD with Azure DevOps + OIDC | Plan artifacts, exit codes, gates | ![AzureDevOps](https://img.shields.io/badge/-Azure_DevOps-0078D7?logo=azuredevops&logoColor=white) ![IAM](https://img.shields.io/badge/-IAM_OIDC-DD344C?logo=amazonwebservices&logoColor=white) | ⭐⭐⭐⭐⭐ | 120m |
| [12](challenge-12) | The Expression Gauntlet | Functions, types, comprehensions | ![Terraform](https://img.shields.io/badge/-HCL_only-844FBA?logo=terraform&logoColor=white) | ⭐⭐⭐⭐⭐ | 90m |
| [13](challenge-13) | Serverless Event Pipeline | `archive_file`, `terraform_data`, triggers | ![Lambda](https://img.shields.io/badge/-Lambda-FF9900?logo=awslambda&logoColor=white) ![SQS](https://img.shields.io/badge/-SQS-FF4F8B?logo=amazonsqs&logoColor=white) ![DynamoDB](https://img.shields.io/badge/-DynamoDB-4053D6?logo=amazondynamodb&logoColor=white) | ⭐⭐⭐⭐ | 100m |
| [14](challenge-14) | Policy as Code & Governance | Sentinel, OPA, plan JSON | ![Sentinel](https://img.shields.io/badge/-Sentinel-6F42C1?logo=hashicorp&logoColor=white) ![OPA](https://img.shields.io/badge/-OPA-7D9199?logo=openpolicyagent&logoColor=white) | ⭐⭐⭐⭐ | 90m |
| [15](challenge-15) | Container Platform Refactor | Big-bang refactor under a no-destroy rule | ![ECS](https://img.shields.io/badge/-ECS-FF9900?logo=amazonecs&logoColor=white) ![Fargate](https://img.shields.io/badge/-Fargate-FF9900?logo=amazonwebservices&logoColor=white) ![ECR](https://img.shields.io/badge/-ECR-FF9900?logo=amazonwebservices&logoColor=white) | ⭐⭐⭐⭐⭐ | 130m |

---

## Exam objective coverage

| Objective domain | Challenges |
| :--- | :--- |
| Interpret and refactor existing configuration | 01, 02, 15 |
| Author reusable modules with a clean contract | 04, 06, 10, 15 |
| Manage state (move, remove, import, migrate) | 01, 02, 03, 05, 09 |
| Use provider configuration and authentication correctly | 07, 08, 11 |
| Handle secrets and sensitive data safely | 08, 11, 14 |
| Iterate over complex data structures | 06, 12, 13 |
| Detect and remediate drift | 09, 15 |
| Test and validate configuration | 04, 14 |
| Operate Terraform in automation | 05, 10, 11, 14 |
| Troubleshoot failures | every single one |

---

## Before you start

```bash
# 1. Confirm your toolchain
./scripts/preflight.sh

# 2. Set a region and a unique prefix once, export it in every shell
export AWS_REGION=us-east-1
export TF_VAR_prefix="$(whoami)-$(date +%s | tail -c 5)"

# 3. Work through a challenge
cd challenge-01 && cat Readme.md
```

**Requirements**

- Terraform **1.12.0 or newer** (challenges 08 and 12 use features that do not exist in 1.5)
- AWS account with administrative access, plus AWS CLI v2 configured
- `jq`, `curl`, `git`, `zip`, `unzip` on `PATH`
- A Linux or macOS shell. **If you normally use PowerShell, do these in WSL or a Linux container.**
  The exam is Linux, and PowerShell's argument quoting will silently corrupt `-var` flags.

> [!WARNING]
> These challenges create billable resources: NAT gateways, ALBs, RDS instances and Fargate tasks
> are the expensive ones. **Run `terraform destroy` at the end of every challenge.** Run
> `./scripts/cost-guard.sh` before you close your laptop — it lists anything still standing.

---

## Rules of engagement

1. **No console clicking**, unless a task explicitly tells you to. If you fix something by hand,
   your state is now lying to you, which is the exact failure mode being tested.
2. **No `terraform destroy` as a solution to a refactor.** Several challenges say "0 to add,
   0 to change, 0 to destroy" — that is the grade, not a suggestion.
3. **No hardcoding.** If a value can be derived from a data source, an output or a file, derive it.
   Temporary hardcoding is allowed only where a task explicitly stages it.
4. **Read the whole challenge before typing.** Task 7 frequently constrains how you should have
   solved task 2.

---

## Repository layout

```
tf-aws-pro-challenges/
├── Readme.md                  ← you are here
├── CHALLENGE-MAP.md           ← skill/service matrix and suggested order
├── scripts/
│   ├── preflight.sh           ← verifies toolchain versions
│   ├── cost-guard.sh          ← finds resources you forgot to destroy
│   └── grade.sh               ← generic self-check helper
├── challenge-01/ … challenge-15/
│   ├── Readme.md              ← the tasks
│   ├── base-folder/           ← pre-seeded infrastructure (apply this first)
│   └── *.tf / *.csv / *.yaml  ← starter material, often deliberately broken
```

---

## Hints and solutions

Each challenge README ends with collapsible hint panels. They are staged: **Nudge → Method →
Answer**. Open them in order. If you jump to the answer you will pass the challenge and fail the
exam.

<div align="center">

**Built for people who would rather break it here than in production.**

![Made with Terraform](https://img.shields.io/badge/Made_with-Terraform-844FBA?logo=terraform&logoColor=white)
![Runs on AWS](https://img.shields.io/badge/Runs_on-AWS-FF9900?logo=amazonwebservices&logoColor=white)

</div>
