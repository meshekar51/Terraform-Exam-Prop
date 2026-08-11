<div align="center">

# Challenge 07 — Multi-Region & Multi-Identity Providers

![Route53](https://img.shields.io/badge/Amazon_Route_53-8C4FFF?style=flat-square&logo=amazonroute53&logoColor=white)
![S3](https://img.shields.io/badge/Amazon_S3-569A31?style=flat-square&logo=amazons3&logoColor=white)
![IAM](https://img.shields.io/badge/AWS_IAM-DD344C?style=flat-square&logo=amazonwebservices&logoColor=white)
![VPC](https://img.shields.io/badge/VPC_Peering-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐⭐-critical?style=flat-square)
![Time](https://img.shields.io/badge/Time-110_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-10-informational?style=flat-square)

</div>

## Scenario

One Terraform configuration. Two regions. Three different IAM identities, each with a deliberately
narrow permission set. If you authenticate the wrong resource with the wrong principal, AWS returns
`AccessDenied` and you get to work out which of your six provider blocks was responsible.

**Skills under test:** provider aliases, `configuration_aliases`, passing providers into modules,
`assume_role` in provider blocks, shared config vs shared credentials files, `source_profile`, the
`profile` argument, cross-region resources, and provider inheritance rules for child modules.

## Provided files

| File | Contents |
| :--- | :--- |
| `base-folder/base.tf` | Creates three IAM users and three roles: network, data, auditor. Writes `persona-credentials.txt`. |
| `modules/bucket-pair/README.md` | Contract for the module you will write. |

---

## Tasks

### 1. Create the personas

```bash
export TF_VAR_prefix="hesh-c07"
cd base-folder && terraform init && terraform apply -auto-approve
cat persona-credentials.txt
```

Three principals now exist:

| Persona | May do | May **not** do |
| :--- | :--- | :--- |
| `net-eng` → `NetworkEngineerRole` | Everything VPC | S3, IAM |
| `data-eng` → `DataEngineerRole` | Everything S3 + IAM | VPC writes |
| `auditor` → `AuditorRole` | Read anything | Write anything |

### 2. Build `.aws/config` and `.aws/credentials`

Inside `challenge-07/.aws/`, create both files.

`credentials` must contain **exactly two** profiles: `net-source` and `data-source`, holding the
raw access keys for `net-eng` and `data-eng`.

`config` must contain **exactly four** profiles:

```
[profile net-use1]     role_arn = ...NetworkEngineerRole, source_profile = net-source,  region = us-east-1
[profile net-usw2]     role_arn = ...NetworkEngineerRole, source_profile = net-source,  region = us-west-2
[profile data-use1]    role_arn = ...DataEngineerRole,    source_profile = data-source, region = us-east-1
[profile data-usw2]    role_arn = ...DataEngineerRole,    source_profile = data-source, region = us-west-2
```

There must be **no `[default]` profile** in either file.

> [!CAUTION]
> The `auditor` persona's credentials must **not** appear in either file. Task 6 authenticates the
> auditor entirely from inside the provider block. That is a deliberate contrast: config-file
> authentication versus inline authentication, and knowing both is exam material.

Point Terraform at these files without touching your real `~/.aws`:

```bash
export AWS_CONFIG_FILE="$PWD/.aws/config"
export AWS_SHARED_CREDENTIALS_FILE="$PWD/.aws/credentials"
```

### 3. Declare the provider matrix

In the root module declare **five** `aws` provider configurations:

| Alias | Profile / auth | Purpose |
| :--- | :--- | :--- |
| *(default)* | `net-use1` | primary-region networking |
| `net_west` | `net-usw2` | secondary-region networking |
| `data_east` | `data-use1` | primary-region storage |
| `data_west` | `data-usw2` | secondary-region storage |
| `audit` | inline `assume_role` + inline keys | read-only verification |

### 4. Cross-region VPC peering

- VPC `10.71.0.0/16` in `us-east-1`, VPC `10.72.0.0/16` in `us-west-2`, both created by the
  network personas.
- An `aws_vpc_peering_connection` from east to west and the matching
  `aws_vpc_peering_connection_accepter` in the west.
- Routes on both sides so the CIDRs can reach each other.

> [!NOTE]
> The requester resource and the accepter resource need providers in different regions. The
> accepter is not optional for cross-region peering — a peering connection created without one sits
> in `pending-acceptance` forever. Your apply will "succeed" and the network will not work.

### 5. Write the `bucket-pair` module

Implement `modules/bucket-pair` to the contract in its README:

- accepts two provider configurations via `configuration_aliases`, named `aws.primary` and
  `aws.secondary`
- creates a versioned bucket in each
- creates an IAM role and policy for replication, and an
  `aws_s3_bucket_replication_configuration` on the primary

> [!CAUTION]
> A child module that declares `provider "aws" { region = ... }` inside itself will appear to work
> and then make the module impossible to destroy cleanly, impossible to use with `for_each`, and
> illegal in a registry. Use `required_providers` + `configuration_aliases` only. Be able to state
> the three reasons why.

### 6. Call the module with explicit providers

```hcl
module "artifacts" {
  source = "./modules/bucket-pair"

  providers = {
    aws.primary   = aws.data_east
    aws.secondary = aws.data_west
  }
  # ...
}
```

Call it **twice** — once for `artifacts`, once for `backups` — with the regions swapped the second
time (primary west, secondary east).

### 7. Audit with the read-only identity

Add a `data "aws_caller_identity"` and a `data "aws_s3_bucket"` for each of the four buckets, all
using `provider = aws.audit`.

Write the auditor's account ID and assumed-role ARN to `audit-report.json` and confirm the ARN
contains `AuditorRole`, **not** your own user.

> [!TIP]
> If `data.aws_caller_identity.audit.arn` shows your own IAM user, your `assume_role` block is
> being ignored — usually because credentials elsewhere in the chain are taking precedence. The
> AWS credential resolution order is: explicit provider arguments → environment variables → shared
> credentials file → shared config file → container/instance metadata. Know it cold.

### 8. Prove permission boundaries

Deliberately mis-wire one resource: point the S3 bucket at the `net_west` provider and run
`terraform plan`, then `apply`. Capture the exact `AccessDenied` error into `PERMISSION-PROOF.txt`,
then fix it.

Do the same in reverse: point a VPC at `data_east` and capture that error too.

This task exists because the single most common multi-provider failure in the exam is silently
using the wrong alias. Learning to read the error is the skill.

### 9. Region-aware naming without hardcoding

Every bucket name must embed its own region, resolved from the provider that creates it, not from a
variable. Same for a `Region` tag on the VPCs.

```sh
bucket_names = {
  "artifacts_primary"   = "hesh-c07-artifacts-us-east-1"
  "artifacts_secondary" = "hesh-c07-artifacts-us-west-2"
  "backups_primary"     = "hesh-c07-backups-us-west-2"
  "backups_secondary"   = "hesh-c07-backups-us-east-1"
}
```

### 10. Destroy

Destroy in the root, then the base folder. Confirm the peering connection is gone in both regions
and no buckets remain in either.

---

## Acceptance criteria

- [ ] `.aws/credentials` has exactly two profiles, `.aws/config` exactly four, no `[default]` anywhere
- [ ] Auditor credentials appear only inside the provider block, never in a file
- [ ] Five provider configurations in the root, zero in any module
- [ ] `bucket-pair` uses `configuration_aliases`, called twice with swapped regions
- [ ] Peering connection status is `active`, not `pending-acceptance`
- [ ] `audit-report.json` shows an assumed-role ARN containing `AuditorRole`
- [ ] `PERMISSION-PROOF.txt` contains two genuine `AccessDenied` responses
- [ ] No region string appears literally in any bucket name expression

---

<details>
<summary><b>Hint 1 — Provider declarations</b></summary>

```hcl
provider "aws" {
  profile = "net-use1"
}

provider "aws" {
  alias   = "net_west"
  profile = "net-usw2"
}

provider "aws" {
  alias      = "audit"
  region     = "us-east-1"
  access_key = var.auditor_access_key
  secret_key = var.auditor_secret_key

  assume_role {
    role_arn     = var.auditor_role_arn
    session_name = "terraform-audit"
  }
}
```

Note that `region` is set explicitly on the inline provider. Relying on a profile's region for a
provider that does not use a profile is a classic CI failure — the build agent has no
`~/.aws/config`.

</details>

<details>
<summary><b>Hint 2 — Module provider plumbing</b></summary>

Inside `modules/bucket-pair/versions.tf`:

```hcl
terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      version               = "~> 5.80"
      configuration_aliases = [aws.primary, aws.secondary]
    }
  }
}
```

Then inside the module, every resource carries `provider = aws.primary` or `provider = aws.secondary`.
There is **no default** provider in this module — that is intentional. A resource without an
explicit `provider` argument here is a bug.

The three reasons a module must not declare its own provider:

1. Providers configured inside a module cannot be removed cleanly — Terraform needs the provider
   configuration to destroy the resources, and it disappears with the module block.
2. A module with its own provider cannot be used with `count`, `for_each` or `depends_on`.
3. The registry rejects it, and consumers cannot override region, credentials or endpoints.

</details>

<details>
<summary><b>Hint 3 — Region without hardcoding</b></summary>

```hcl
data "aws_region" "primary" {
  provider = aws.primary
}

resource "aws_s3_bucket" "primary" {
  provider = aws.primary
  bucket   = "${var.prefix}-${var.name}-${data.aws_region.primary.name}"
}
```

On AWS provider 6.x, `data.aws_region.x.name` is deprecated in favour of `.region`. If your plan
emits a deprecation warning here, that is challenge 09's territory — but fixing it now is free
marks.

</details>
