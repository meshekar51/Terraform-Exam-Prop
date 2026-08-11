<div align="center">

# Challenge 12 — The Expression Gauntlet

![Terraform](https://img.shields.io/badge/HCL_only-844FBA?style=flat-square&logo=terraform&logoColor=white)
![NoAWS](https://img.shields.io/badge/AWS_resources_created-0-green?style=flat-square)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐⭐-critical?style=flat-square)
![Time](https://img.shields.io/badge/Time-90_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-12-informational?style=flat-square)

</div>

## Scenario

No infrastructure. No providers. Nothing gets created. This challenge is **only** locals, functions
and outputs — which is precisely why it is the one people fail.

Every reference output below was computed independently. Match them **exactly**, including ordering
and numeric precision. Every value must be derived from the three data files; hardcoding a single
service name, region, port or number in an output fails that task.

**Skills under test:** `csvdecode`, `jsondecode`, `yamldecode`, `for` expressions with grouping,
`flatten`, `setproduct`, `chunklist`, `zipmap`, `merge`, `distinct`, `sort`, `sum`, `cidrsubnet`,
`try` / `can` / `coalesce`, `lookup`, `format`, `regex`, `startswith`, type conversion, and the
`...` grouping-mode ellipsis that almost nobody knows about.

## Provided files

| File | Shape |
| :--- | :--- |
| `inventory.csv` | 18 rows, 11 columns. Everything decodes as **string**. |
| `policies.json` | Nested defaults: retention, network, tagging, maintenance. |
| `overrides.yaml` | Per-service partial overrides. Missing keys mean "inherit". |

```bash
terraform init && terraform apply -auto-approve   # must create 0 resources
terraform output -json | jq
```

---

## Tasks

### 1. Load the data

Create `local.inventory`, `local.policies`, `local.overrides`. Then output `row_count = 18` and
`column_names` as a sorted list.

### 2. `services`

Sorted, distinct service names.

```sh
services = [
  "cart",
  "catalogue",
  "dispatch",
  "frontend",
  "mysql",
  "payment",
  "rabbitmq",
  "redis",
  "shipping",
  "user",
]
```

### 3. `prod_hourly_by_team` and `prod_monthly_by_team`

Sum `hourly_usd` for **prod rows only**, grouped by team. Hourly rounded to 4 decimal places,
monthly at 730 hours rounded to 2.

```sh
prod_hourly_by_team = {
  "commerce"  = 0.3168
  "data"      = 0.378
  "identity"  = 0.0872
  "logistics" = 0.0416
  "platform"  = 0.0456
}

prod_monthly_by_team = {
  "commerce"  = 231.26
  "data"      = 275.94
  "identity"  = 63.66
  "logistics" = 30.37
  "platform"  = 33.29
}
```

> [!CAUTION]
> `csvdecode` gives you `"0.0416"`, a string. Summing strings concatenates or errors. Also, Terraform
> has no `round(x, n)` — there is only `ceil` and `floor`. Work out the idiom.

### 4. `az_coverage`

For prod rows only, map each service to the sorted distinct list of `region` + `az` it occupies.

```sh
az_coverage = {
  "cart"      = ["us-east-1c"]
  "catalogue" = ["us-east-1a", "us-east-1b"]
  "frontend"  = ["us-east-1a", "us-east-1b"]
  "mysql"     = ["us-east-1a", "us-east-1b"]
  "payment"   = ["us-east-1a"]
  "rabbitmq"  = ["eu-west-1b"]
  "redis"     = ["us-east-1a"]
  "shipping"  = ["us-east-1a"]
  "user"      = ["eu-west-1a", "us-east-1a"]
}
```

### 5. `single_az_prod`

Prod services with exactly one AZ — the single points of failure.

```sh
single_az_prod = [
  "cart",
  "payment",
  "rabbitmq",
  "redis",
  "shipping",
]
```

> [!TIP]
> Look at `user` in the previous output. It has two entries and therefore does not appear here —
> but they are in **different regions**. Add a second output `false_ha` listing services whose AZ
> spread is across regions rather than within one, and think about why a naive resilience report
> would call `user` healthy. This is the kind of subtlety that separates a passing answer from a
> correct one.

### 6. `capacity_by_tier`

Prod only. Count, total vCPU, total memory per tier.

```sh
capacity_by_tier = {
  "app"   = { "count" = 7, "memory_gb" = 36, "vcpu" = 14 }
  "cache" = { "count" = 1, "memory_gb" = 16, "vcpu" = 2 }
  "db"    = { "count" = 2, "memory_gb" = 32, "vcpu" = 4 }
  "queue" = { "count" = 1, "memory_gb" = 4,  "vcpu" = 2 }
  "web"   = { "count" = 2, "memory_gb" = 4,  "vcpu" = 4 }
}
```

### 7. `subnet_plan`

Using `setproduct` over `policies.network.envs` × `policies.network.zones`, allocate a `/20` from
the supernet. Key is `env-zone`. The netnum is the **position in the setproduct result**, so
ordering is env-major.

```sh
subnet_plan = {
  "dev-a"   = "10.128.96.0/20"
  "dev-b"   = "10.128.112.0/20"
  "dev-c"   = "10.128.128.0/20"
  "prod-a"  = "10.128.0.0/20"
  "prod-b"  = "10.128.16.0/20"
  "prod-c"  = "10.128.32.0/20"
  "stage-a" = "10.128.48.0/20"
  "stage-b" = "10.128.64.0/20"
  "stage-c" = "10.128.80.0/20"
}
```

> [!CAUTION]
> `setproduct` returns a **list of lists**, in the order of the inputs, and it is not a set despite
> the name. If your `prod-a` is not `10.128.0.0/20` your iteration order is wrong. Do not sort the
> setproduct result — sorting changes the allocation and would renumber every subnet on a future
> change, which in real life means recreating them.

Also produce `subnet_plan_cidrsubnets` using the `cidrsubnets()` function (plural) instead, and
explain in `ANSWERS.md` when each is appropriate.

### 8. `retention_effective`

Deep-merge `policies.retention.prod` with each service's `overrides.yaml` retention block. Services
absent from the overrides file, and services present with an empty block, both inherit fully.

```sh
retention_effective = {
  "cart"      = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
  "catalogue" = { "backups_days" = 35, "logs_days" = 180, "snapshot_hour" = 2 }
  "dispatch"  = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
  "frontend"  = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
  "mysql"     = { "backups_days" = 90, "logs_days" = 365, "snapshot_hour" = 2 }
  "payment"   = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
  "rabbitmq"  = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
  "redis"     = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
  "shipping"  = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
  "user"      = { "backups_days" = 35, "logs_days" = 90,  "snapshot_hour" = 2 }
}
```

> [!NOTE]
> `merge()` is shallow. `overrides.yaml` gives `redis` an *empty* retention map and `catalogue` a
> map with one key. Both must behave correctly. Also note `policies.retention.dev` has **no**
> `snapshot_hour` key — write a second output `retention_effective_dev` and make sure your
> expression does not explode on the missing key.

### 9. `maintenance_assignment`

Every service gets a window. If `overrides.yaml` specifies one, use it verbatim — **even if it is
not in the policy list** (`mysql` uses `Sun:04:00-06:00`, which is not an approved window).
Otherwise assign round-robin from `policies.maintenance.windows`, indexed by the service's position
in the **full sorted service list** from task 2.

```sh
maintenance_assignment = {
  "cart"      = "Mon:03:00-04:00"
  "catalogue" = "Sat:01:00-03:00"
  "dispatch"  = "Sat:01:00-03:00"
  "frontend"  = "Wed:03:00-04:00"
  "mysql"     = "Sun:04:00-06:00"
  "payment"   = "Sat:01:00-03:00"
  "rabbitmq"  = "Mon:03:00-04:00"
  "redis"     = "Wed:03:00-04:00"
  "shipping"  = "Sat:01:00-03:00"
  "user"      = "Mon:03:00-04:00"
}
```

Then invert it:

```sh
services_by_window = {
  "Mon:03:00-04:00" = ["cart", "rabbitmq", "user"]
  "Sat:01:00-03:00" = ["catalogue", "dispatch", "payment", "shipping"]
  "Sun:04:00-06:00" = ["mysql"]
  "Wed:03:00-04:00" = ["frontend", "redis"]
}
```

And produce `unapproved_windows = ["Sun:04:00-06:00"]` — windows in use that are not in the policy.

> [!TIP]
> The inversion is the classic use of **grouping mode**: `{ for k, v in map : v => k... }`. The
> trailing `...` is not a typo and not a range operator. Without it, duplicate keys are an error.
> Almost nobody knows this operator exists until the exam asks for a grouped map.

### 10. `tag_matrix`

For every row, build the full required tag set from `policies.tagging.required`, resolving
`CostCentre` from `policies.tagging.cost_centres` by team. Key the map by
`<service>-<env>-<region><az>`. Output only the entries for `catalogue`:

```sh
tag_matrix_catalogue = {
  "catalogue-dev-us-east-1a" = {
    "CostCentre" = "CC-1001"
    "Env"        = "dev"
    "Service"    = "catalogue"
    "Team"       = "commerce"
  }
  "catalogue-prod-us-east-1a" = { ... }
  "catalogue-prod-us-east-1b" = { ... }
}
```

The tag **keys** must come from `policies.tagging.required`, not be typed out by you. If someone
adds `Compliance` to that list, your code must produce it (with a value of `"UNSET"`).

### 11. Defensive parsing

The data files could change. Write outputs that survive it:

- `safe_lookup_demo` — the cost centre for team `logistics`, which is **not** in `cost_centres`,
  falling back to `"CC-0000"`. Show the `lookup()` form and the `try()` form and explain the
  difference in `ANSWERS.md`.
- `type_probe` — a map showing the result of `can(tonumber(x))` for `"2"`, `"2.5"`, `"yes"`, `""`
  and `"0x10"`.
- `critical_services` — services where `critical` is `"yes"`; then explain why
  `if row.critical` alone would be wrong.
- `region_parse` — use `regex()` to split `us-east-1` into `{ partition_hint, direction, ordinal }`
  and handle `eu-west-1` correctly with the same expression.

### 12. Chunking and pairing

- `deployment_waves` — split the sorted service list into waves of 4 using `chunklist`, output as a
  map keyed `wave-1`, `wave-2`, `wave-3`.
- `service_ports` — `zipmap` the sorted service list against a generated port list starting at 8080.
- `pairwise_peers` — every unordered pair of **prod db and cache** hosts that share a region, as a
  list of `"a<->b"` strings. Use `setproduct` and then filter out self-pairs and mirrored duplicates.

---

## Acceptance criteria

- [ ] `terraform apply` creates zero resources
- [ ] Every reference output matches **byte for byte** after `terraform output -json | jq -S`
- [ ] No service name, team name, region, port, tag key or retention number is hardcoded in any output
- [ ] `ANSWERS.md` explains: `round` idiom, `merge` shallowness, grouping-mode `...`,
      `lookup` vs `try`, `setproduct` ordering, `cidrsubnet` vs `cidrsubnets`, and the `false_ha` finding
- [ ] Nothing errors when a key is missing from `policies.retention.dev`

---

<details>
<summary><b>Hint 1 — the three idioms you will need repeatedly</b></summary>

**Rounding to n places** (there is no `round(x, n)`):

```hcl
locals {
  round4 = { for k, v in local.raw : k => floor(v * 10000 + 0.5) / 10000 }
}
```

**Grouping (the `...` ellipsis):**

```hcl
services_by_window = { for svc, win in local.maintenance_assignment : win => svc... }
```

Produces `window => [svc, svc, ...]`. Wrap in `sort()` per group if you need deterministic order:

```hcl
{ for win, svcs in { for s, w in local.assign : w => s... } : win => sort(svcs) }
```

**Summing a filtered projection:**

```hcl
sum([for r in local.inventory : tonumber(r.hourly_usd) if r.env == "prod" && r.team == "data"])
```

`sum()` errors on an empty list — guard with `length(...) > 0 ? sum(...) : 0`.

</details>

<details>
<summary><b>Hint 2 — grouped aggregation without a nested loop</b></summary>

Two-stage is cleaner than one clever expression:

```hcl
locals {
  prod_rows = [for r in local.inventory : r if r.env == "prod"]

  by_team = { for r in local.prod_rows : r.team => tonumber(r.hourly_usd)... }

  prod_hourly_by_team = {
    for team, costs in local.by_team : team => floor(sum(costs) * 10000 + 0.5) / 10000
  }
}
```

Same pattern solves tasks 4, 6 and 9. Learn it once, apply it five times.

</details>

<details>
<summary><b>Hint 3 — setproduct ordering and the deep merge</b></summary>

```hcl
locals {
  pairs = setproduct(local.policies.network.envs, local.policies.network.zones)
  # => [["prod","a"],["prod","b"],["prod","c"],["stage","a"], ...]

  subnet_plan = {
    for i, p in local.pairs :
    "${p[0]}-${p[1]}" => cidrsubnet(local.policies.network.supernet, 8, i)
  }
}
```

The left-most input varies slowest. That is why all three `prod` entries come first and why
`dev-a` is `10.128.96.0/20` (index 6) rather than index 0.

Deep merge for task 8:

```hcl
retention_effective = {
  for s in local.services : s => merge(
    local.policies.retention.prod,
    try(local.overrides[s].retention, {})
  )
}
```

`try(...)` covers three cases at once: the service missing from the file, the service present with
no `retention` key, and the service present with an empty map. `lookup()` would need nesting to do
the same, and would still error on the intermediate missing key.

</details>
