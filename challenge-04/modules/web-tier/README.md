# module: web-tier

> Write this module. The contract below is fixed — the graders test against it.

## Inputs (exact names and types)

| Name | Type | Required | Notes |
| :--- | :--- | :-: | :--- |
| `name` | `string` | yes | 3–20 chars, lowercase alphanumeric and hyphen only |
| `vpc_id` | `string` | yes | must start with `vpc-` |
| `subnet_ids` | `list(string)` | yes | at least 2, must be in at least 2 AZs |
| `instance_type` | `string` | no | default `t3.micro`, must be from the burstable families |
| `capacity` | `object({ min = number, max = number, desired = number })` | yes | see rules |
| `health_check` | `object({ path = optional(string, "/"), matcher = optional(string, "200"), interval = optional(number, 30) })` | no | default `{}` |
| `allowed_cidrs` | `list(string)` | no | default `["0.0.0.0/0"]`, ingress on 80 only |
| `tags` | `map(string)` | no | default `{}` |

## Outputs (exact names)

| Name | Description |
| :--- | :--- |
| `alb_dns_name` | DNS name of the load balancer |
| `alb_arn` | ARN of the load balancer |
| `asg_name` | Name of the autoscaling group |
| `security_group_ids` | Map with keys `alb` and `instance` |
| `target_group_arn` | ARN of the target group |
