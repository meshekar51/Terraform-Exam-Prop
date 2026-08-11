<div align="center">

# Challenge 08 — Secrets, Sensitive & Ephemeral Values

![RDS](https://img.shields.io/badge/Amazon_RDS-527FFF?style=flat-square&logo=amazonrds&logoColor=white)
![SecretsManager](https://img.shields.io/badge/Secrets_Manager-DD344C?style=flat-square&logo=amazonwebservices&logoColor=white)
![SSM](https://img.shields.io/badge/SSM_Parameter_Store-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-80_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-9-informational?style=flat-square)

</div>

## Scenario

`leaky.tf` provisions a working PostgreSQL database and an API key. It also puts the database
password in five different places an attacker would look. Your job is to plug every hole **without
changing what gets provisioned**, and to be able to prove each fix.

**Skills under test:** `sensitive = true` and its limits, `nonsensitive()`, ephemeral resources and
values, write-only arguments, `terraform show -json` forensics, `TF_LOG` redaction, Secrets Manager
and SSM `SecureString`, `random_password` versus a managed secret, and the difference between
"hidden from the CLI" and "not in the state file".

## Provided files

| File | Contents |
| :--- | :--- |
| `leaky.tf` | A working, insecure configuration with five numbered leaks. |

> [!WARNING]
> RDS is the most expensive thing in this repository. `db.t4g.micro` on 20 GiB costs roughly
> $0.02/hour. Destroy it when you finish. Set an alarm.

---

## Tasks

### 1. Apply it and find the leaks yourself

```bash
export TF_VAR_prefix="hesh-c08"
terraform init && terraform apply -auto-approve
```

Before reading further, produce `LEAK-REPORT.md` listing **every** location where the plaintext
password now exists. Include the exact command that proves each one. There are more than five —
the comments in `leaky.tf` mark the causes, not all the consequences.

Candidate places to check:

```bash
grep -c "Sup3rS3cret" terraform.tfstate
terraform show -json | jq '.values.root_module.resources[] | select(.type=="aws_db_instance") | .values.password'
cat app.env
terraform output
aws ssm get-parameter --name "/${TF_VAR_prefix}/api-key" --query 'Parameter.Value' --output text
```

### 2. Mark things sensitive, then prove it did not help

Add `sensitive = true` to `var.db_password` and to both outputs. Re-apply.

Now demonstrate, with evidence in `LEAK-REPORT.md`, that:

- `terraform output` hides it
- `terraform output -json` **still shows it**
- `terraform.tfstate` **still contains it in plaintext**
- a `terraform plan` no longer prints it, but `TF_LOG=DEBUG terraform plan` may still print
  the value in provider request bodies

> [!CAUTION]
> `sensitive` is a display control. It does not encrypt, it does not remove from state, and it does
> not protect against anyone with read access to your backend. Being able to say that sentence
> precisely is worth marks, and being able to demonstrate it is worth more.

### 3. Stop generating the password in Terraform

Replace `var.db_password` with a password that Terraform never sees in a persistable form.

Use `aws_db_instance`'s **`manage_master_user_password`** so that RDS generates and rotates the
credential into Secrets Manager, and Terraform only ever references the secret ARN.

Requirements:

- No `password` argument anywhere in the configuration
- `grep -c "Sup3rS3cret" terraform.tfstate` returns 0
- The database must **not** be replaced. Check the plan before applying.

### 4. Use an ephemeral resource

The application also needs a short-lived token to bootstrap. Fetch an existing Secrets Manager
secret with the **ephemeral** `aws_secretsmanager_secret_version` resource and use it in a
write-only argument.

```hcl
ephemeral "aws_secretsmanager_secret_version" "bootstrap" {
  secret_id = aws_secretsmanager_secret.bootstrap.id
}
```

Prove that the value never lands in state:

```bash
terraform show -json | jq '.. | strings' | grep -c "$(the secret value)"   # must be 0
```

> [!NOTE]
> Ephemeral values arrived in Terraform 1.10 and write-only arguments in 1.11. If your Terraform
> is older, this task will not parse. `terraform version` — check before you start debugging your
> syntax.

### 5. Convert the SSM parameter properly

- Change the parameter type from `String` to `SecureString`.
- Set `value_wo` (write-only) rather than `value`, together with `value_wo_version`.
- Add a customer-managed KMS key and use it.

Then prove the parameter value is absent from state, and demonstrate what happens on the next plan
when you bump `value_wo_version` versus when you do not.

> [!TIP]
> This is the single most misunderstood feature in recent Terraform. A write-only argument is sent
> to the provider on apply and then **discarded** — it is not stored in state, so Terraform cannot
> detect drift on it. That is why it needs a companion `_version` argument: you tell Terraform when
> to resend, because it cannot work that out for itself.

### 6. Fix the local file leak

`local_file.app_env` writes plaintext to disk with default permissions. Either:

- delete it and have the application read from SSM at runtime (preferred — implement this), **and**
- document in `LEAK-REPORT.md` what `local_sensitive_file` would and would not have fixed

Note that `local_file` content ends up in state regardless of file permissions.

### 7. Fix the outputs

`connection_string` must remain useful without exposing the password. Produce:

```sh
connection_string = "postgres://appadmin@hesh-c08-db.abc123.us-east-1.rds.amazonaws.com:5432/appdb"
secret_arn        = "arn:aws:secretsmanager:us-east-1:111122223333:secret:rds!db-..."
api_key           = <sensitive>
```

Then demonstrate `nonsensitive()` by producing an output containing only the **length** of the API
key, and explain in `LEAK-REPORT.md` when using `nonsensitive()` is legitimate and when it is
somebody quietly disabling a safety feature.

### 8. Harden the state itself

Given that state will always contain *some* sensitive attribute, list in `LEAK-REPORT.md` the
controls you would apply, and implement at least three:

- S3 backend with SSE-KMS and a restrictive bucket policy
- versioning plus MFA delete consideration
- IAM policy restricting `s3:GetObject` on the state prefix
- `.gitignore` for `*.tfstate*`, `*.tfvars`, `app.env`, `.terraform/`
- pre-commit secret scanning

### 9. Destroy

```bash
terraform destroy -auto-approve
aws secretsmanager list-secrets --query "SecretList[?contains(Name,'${TF_VAR_prefix}')].Name"
```

Secrets Manager secrets enter a recovery window rather than deleting immediately. Deal with that,
and explain in `LEAK-REPORT.md` why `force_destroy` / `recovery_window_in_days = 0` is convenient in
a lab and dangerous in production.

---

## Acceptance criteria

- [ ] `grep -c "Sup3rS3cret" terraform.tfstate` returns 0 after task 3
- [ ] No `password` argument in any resource
- [ ] Ephemeral resource used, and its value provably absent from state
- [ ] SSM parameter is `SecureString`, uses a CMK, and uses `value_wo` + `value_wo_version`
- [ ] `app.env` no longer exists and is gitignored
- [ ] Outputs match the shape in task 7
- [ ] `LEAK-REPORT.md` answers every "explain" prompt above
- [ ] RDS instance destroyed, no lingering secrets

---

<details>
<summary><b>Hint 1 — What sensitive actually does</b></summary>

| Concern | `sensitive = true` | Ephemeral / write-only | External secret store |
| :--- | :-: | :-: | :-: |
| Hidden in CLI output | ✅ | ✅ | ✅ |
| Hidden in `output -json` | ❌ | ✅ | ✅ |
| Absent from state file | ❌ | ✅ | ✅ |
| Absent from plan file | ❌ | ✅ | ✅ |
| Rotatable without Terraform | ❌ | ❌ | ✅ |
| Auditable access | ❌ | ❌ | ✅ |

The exam-level takeaway: `sensitive` is display-only; **state remains plaintext**. Short-lived,
externally-managed credentials are the real answer to state exposure.

</details>

<details>
<summary><b>Hint 2 — managed master password</b></summary>

```hcl
resource "aws_db_instance" "this" {
  # ...
  username                      = var.db_username
  manage_master_user_password   = true
  master_user_secret_kms_key_id = aws_kms_key.db.key_id
}

output "secret_arn" {
  value = aws_db_instance.this.master_user_secret[0].secret_arn
}
```

Removing `password` and adding `manage_master_user_password` is an **in-place update**, not a
replacement — but only if you do both in the same apply. Doing them in two applies will fail with
"one of password or manage_master_user_password must be set".

</details>

<details>
<summary><b>Hint 3 — write-only arguments</b></summary>

```hcl
ephemeral "random_password" "api_key" {
  length  = 32
  special = false
}

resource "aws_ssm_parameter" "api_key" {
  name             = "/${var.prefix}/api-key"
  type             = "SecureString"
  key_id           = aws_kms_key.app.key_id
  value_wo         = ephemeral.random_password.api_key.result
  value_wo_version = var.api_key_version
}
```

Bump `var.api_key_version` → Terraform resends the value → the ephemeral resource regenerates →
a new password is written. Leave it alone → Terraform sends nothing and reports no changes, even
though the ephemeral value differs on every run. That is the whole design.

</details>
