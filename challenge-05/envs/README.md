# envs/

Task 6 creates `envs/dev` and `envs/prod` here. Both consume the shared network state
via `terraform_remote_state`. Neither may contain a hardcoded VPC or subnet ID.
