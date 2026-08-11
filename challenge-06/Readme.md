<div align="center">

# Challenge 06 — Dynamic Blocks & Data-Driven Networking

![VPC](https://img.shields.io/badge/Amazon_VPC-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![EC2](https://img.shields.io/badge/Amazon_EC2-FF9900?style=flat-square&logo=amazonec2&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-90_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-9-informational?style=flat-square)

</div>

## Scenario

The security team owns `firewall.yaml`. The capacity team owns `fleet.csv`. The architecture team
owns `sizing.json`. None of them will accept a pull request that changes their file to suit your
Terraform. Your configuration must consume all three **exactly as they are**, and produce a working
three-tier estate.

**Skills under test:** `yamldecode`, `csvdecode`, `jsondecode`, `flatten`, `setproduct`, `merge`,
`try`, `coalesce`, `lookup`, `dynamic` blocks, `templatefile` with conditionals and loops, and the
difference between a `dynamic` block and `for_each` on a resource.

## Provided files

| File | Owner | Notes |
| :--- | :--- | :--- |
| `firewall.yaml` | Security | Nested, has defaults, has a decommissioned group, mixes CIDR and group-reference sources |
| `fleet.csv` | Capacity | Flat, all values are strings when decoded |
| `sizing.json` | Architecture | Lookup table keyed by instance class |
| `userdata.tftpl` | You | Template with `%{ if }`, `%{ for }` and a `join()` |
| `providers.tf` | You | Provider pins and two variables |

---

## Tasks

### 1. Build the network

Create a VPC on `var.vpc_cidr` and one subnet per availability-zone letter that appears in
`fleet.csv`. Derive the letters from the CSV — do not hardcode `["a","b","c"]`.

Subnet CIDRs come from `cidrsubnet()`. Each subnet is tagged `Name = "<prefix>-subnet-<letter>"`.

### 2. Decode and normalise the firewall

Build a local value `local.groups` from `firewall.yaml` that:

- **excludes** any group with `decommissioned = true`
- applies `defaults.protocol` and `defaults.description` wherever a rule omits them
- is a map keyed by group name

> [!TIP]
> `try(rule.protocol, local.fw.defaults.protocol)` and `coalesce()` both solve the defaulting
> problem but behave differently on `null` versus a missing key. Know which one you need and why —
> the exam asks.

### 3. Create the security groups

One `aws_security_group` resource block, `for_each` over `local.groups`. Three groups get created;
`legacy` does not.

### 4. Create the rules — CIDR rules with `for_each`

Use exactly **one** `aws_vpc_security_group_ingress_rule` block and **one**
`aws_vpc_security_group_egress_rule` block to create every rule whose source is a CIDR.

A rule with three CIDRs on one port produces three separate rules. Your `for_each` key must be
stable and human-readable, for example `web/ingress/22/10.60.0.0-16`.

> [!CAUTION]
> If your key contains the raw CIDR with its slash, or is built from a list index, you will get
> either an invalid address or a key that shifts when the YAML is reordered. Both are fails. Build
> a deterministic key from the data itself.

Expected count from the supplied YAML: **6 ingress CIDR rules, 3 egress CIDR rules.** If you get
different numbers, your flattening is wrong.

### 5. Create the rules — group-reference rules

Rules with `source_group` must reference the other security group's ID, not a CIDR. Handle these in
the same two resource blocks as task 4, not in extra blocks.

Expected: **4 ingress group rules, 1 egress group rule.**

> [!NOTE]
> `referenced_security_group_id` and `cidr_ipv4` are mutually exclusive on these resource types.
> Feeding `null` to the unused one is how you express "not this". Confirm you understand why
> `null` is not the same as `""` here.

### 6. Build the instance plan

Combine `fleet.csv` and `sizing.json` into `local.instances`, a map keyed by hostname, where each
value carries: `tier`, `instance_type`, `az`, `subnet_key`, `root_gb` (number, not string),
`extra_volumes` (number), `monitoring` (string), and `volume_type`.

Rules:

- Skip any host whose tier is decommissioned in the YAML (`legacy-01` must not appear).
- `root_gb` from the CSV overrides `sizing.json`'s `volume_gb`; if the CSV value is empty, fall back.
- Everything from `csvdecode` arrives as a string. Convert what needs converting.

Output `local.instances` as `instance_plan` and check it before creating anything.

### 7. Create the fleet with `dynamic` blocks

One `aws_instance` block, `for_each = local.instances`. Inside it:

- a `root_block_device` block with the computed size and type
- a **`dynamic "ebs_block_device"`** block that produces `extra_volumes` additional volumes, named
  `/dev/sdf`, `/dev/sdg`, `/dev/sdh` in order
- `vpc_security_group_ids` referencing the group matching the host's tier
- `subnet_id` referencing the subnet matching the host's AZ letter

`data-01` gets three extra volumes, `app-01` and `app-02` get two, `app-03` gets one, and the web
hosts get none. A host with zero extra volumes must produce **no** `ebs_block_device` block at all.

> [!TIP]
> `dynamic` iterates over a collection to produce **repeated nested blocks inside one resource**.
> `for_each` on a resource produces **multiple resources**. Task 7 needs both simultaneously, which
> is exactly the construction the exam tests.

### 8. Render user data

`user_data` comes from `templatefile("userdata.tftpl", {...})`. The template needs:

- `hostname`, `tier`, `monitoring`
- `peers` — a **list** of the other hostnames in the same tier (excluding itself)
- `mounts` — a list of objects `{ device, path }`, one per extra volume, path `/data/1`, `/data/2`, …

Render one host's user data to a local file and inspect it. `web-01` must have no CloudWatch block
and no mount lines. `data-01` must have three mount lines and `peers=` empty.

> [!CAUTION]
> `${...}` inside a `.tftpl` is Terraform interpolation. The template contains a shell variable
> `$HOSTNAME` and a heredoc — make sure you understand which parts Terraform will substitute and
> which parts survive to the instance. Getting this wrong produces a script that fails silently at
> boot.

### 9. Outputs and destroy

Produce:

```sh
rule_count = {
  "egress"  = 4
  "ingress" = 10
}

instances_by_tier = {
  "app"  = ["app-01", "app-02", "app-03"]
  "data" = ["data-01"]
  "web"  = ["web-01", "web-02"]
}

volumes_total = 8
```

Then `terraform destroy -auto-approve`.

---

## Acceptance criteria

- [ ] `legacy` group and `legacy-01` host do not exist in AWS
- [ ] Exactly one resource block each for ingress rules, egress rules, security groups, instances
- [ ] Rule counts match the expected numbers in tasks 4, 5 and 9
- [ ] `for_each` keys are stable under reordering of `firewall.yaml`
- [ ] `web-01` has 1 volume, `data-01` has 4
- [ ] Rendered user data for `web-01` contains no `mkfs` and no `cloudwatch` lines
- [ ] No hardcoded AZ letters, ports, CIDRs or instance types anywhere in `.tf` files

---

<details>
<summary><b>Hint 1 — Flattening nested YAML</b></summary>

The shape you want before `for_each` is a flat list of rule objects, then a map:

```hcl
locals {
  fw = yamldecode(file("${path.module}/firewall.yaml"))

  active_groups = { for g in local.fw.groups : g.name => g if !try(g.decommissioned, false) }

  ingress_flat = flatten([
    for gname, g in local.active_groups : [
      for r in g.ingress : [
        for cidr in try(r.cidrs, []) : {
          key         = "${gname}/ingress/${r.port}/${replace(cidr, "/", "-")}"
          group       = gname
          port        = r.port
          protocol    = try(r.protocol, local.fw.defaults.protocol)
          description = try(r.description, local.fw.defaults.description)
          cidr        = cidr
          source_sg   = null
        }
      ]
    ]
  ])

  ingress_rules = { for r in local.ingress_flat : r.key => r }
}
```

Three nested `for` expressions inside one `flatten` is normal and correct. A rule with
`source_group` has no `cidrs` key, so `try(r.cidrs, [])` yields an empty list and it drops out of
this comprehension — then you build a second comprehension for the group-reference rules and
`merge()` the two maps.

</details>

<details>
<summary><b>Hint 2 — dynamic block for volumes</b></summary>

```hcl
resource "aws_instance" "this" {
  for_each = local.instances

  # ... other arguments ...

  root_block_device {
    volume_size = each.value.root_gb
    volume_type = each.value.volume_type
  }

  dynamic "ebs_block_device" {
    for_each = range(each.value.extra_volumes)

    content {
      device_name = "/dev/sd${substr("fgh", ebs_block_device.key, 1)}"
      volume_size = 5
      volume_type = each.value.volume_type
    }
  }
}
```

Inside a `dynamic "x"` block the iterator is named `x` by default — so `ebs_block_device.key` and
`ebs_block_device.value`. Use the `iterator` argument if you want a different name, which you will
when nesting dynamic blocks.

`range(0)` produces an empty list, which produces zero blocks. That is how the web hosts end up
with no extra volumes without any conditional logic.

</details>

<details>
<summary><b>Hint 3 — csvdecode types and peers</b></summary>

`csvdecode` returns every field as a string. `"0"` is truthy-looking but `range("0")` is an error.
Convert explicitly with `tonumber()`.

Peers:

```hcl
peers = [
  for h, i in local.instances : h
  if i.tier == each.value.tier && h != each.key
]
```

Watch for the self-reference trap: you cannot compute `local.instances` from
`aws_instance.this` and then feed it back in. Compute peers from the *local*, not from the
resource.

</details>
