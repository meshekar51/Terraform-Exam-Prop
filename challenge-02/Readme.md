<div align="center">

# Challenge 02 — `count` → `for_each` Without Downtime

![EC2](https://img.shields.io/badge/Amazon_EC2-FF9900?style=flat-square&logo=amazonec2&logoColor=white)
![EBS](https://img.shields.io/badge/Amazon_EBS-FF9900?style=flat-square&logo=amazonwebservices&logoColor=white)
![Difficulty](https://img.shields.io/badge/Difficulty-⭐⭐⭐⭐-red?style=flat-square)
![Time](https://img.shields.io/badge/Time-75_min-blue?style=flat-square)
![Tasks](https://img.shields.io/badge/Tasks-8-informational?style=flat-square)

</div>

## Scenario

Five stateful nodes — `alpha`, `bravo`, `charlie`, `delta`, `echo` — each with an attached EBS
volume and an elastic IP. They were built with `count`. Last month someone decommissioned a node by
deleting a name from the middle of the list and ran apply. Four instances were destroyed and
rebuilt, the volumes were detached and reattached to the wrong hosts, and the incident review
concluded with the sentence "we should probably use `for_each`".

That is your ticket. **Zero resources may be destroyed or replaced at any point.**

## Provided files

| File | Contents |
| :--- | :--- |
| `base-folder/base.tf` | The production fleet as it exists today. Positional `count` throughout. |
| `fleet.auto.tfvars.example` | Copy to `fleet.auto.tfvars` and set a unique prefix. |

---

## Tasks

### 1. Stand up the legacy fleet

```bash
cd base-folder
cp ../fleet.auto.tfvars.example fleet.auto.tfvars   # edit the prefix
terraform init && terraform apply -auto-approve
```

Record the outputs. You will use them as your proof-of-no-destruction baseline:

```bash
terraform output -json > ../baseline.json
```

### 2. Establish the immutability baseline

Write a shell one-liner that extracts every instance ID, volume ID and EIP allocation ID from
`baseline.json` into a sorted flat file `baseline-ids.txt`. You will diff against it in task 7.

### 3. Convert all four resource types to `for_each`

Convert `aws_instance.node`, `aws_ebs_volume.data`, `aws_volume_attachment.data` and
`aws_eip.node` from `count` to `for_each`.

Requirements:

- The `for_each` key **must** be the node name (`alpha`, `bravo`, …), not a numeric string.
- `local.node_names` must change from a `list` to whatever type serves the new design.
- The `Role` tag logic must be preserved: `alpha` is `leader`, everything else is `follower`.
  You may not use an index to determine this.
- `aws_ebs_volume` size must become configurable per node, defaulting to 1 GiB, without changing
  any existing volume's size.

> [!CAUTION]
> Between the moment you change `count` to `for_each` and the moment you finish task 4, a
> `terraform apply` would destroy all fifteen resources. **Do not run apply until task 5.**

### 4. Write the `moved` blocks

Add `moved` blocks so Terraform understands that `aws_instance.node[0]` and
`aws_instance.node["alpha"]` are the same object. Twenty moves in total.

> [!TIP]
> `terraform plan` is your grader here. If it shows anything other than `0 to add, 0 to change,
> 0 to destroy` (plus the move notices), your mapping is wrong. Read the move notices — Terraform
> prints each one and you can eyeball whether `[2]` really was `charlie`.

### 5. Prove and apply

```bash
terraform plan
```

Expected shape of the output:

```sh
Terraform will perform the following actions:

  # aws_ebs_volume.data[0] has moved to aws_ebs_volume.data["alpha"]
  ...
Plan: 0 to add, 0 to change, 0 to destroy.
```

Then apply. Then diff:

```bash
terraform output -json > after.json
```

### 6. Decommission `charlie` — properly this time

Remove `charlie` from the fleet. After this task:

- `charlie`'s instance, volume, attachment and EIP are gone from AWS.
- `alpha`, `bravo`, `delta`, `echo` are **untouched** — same instance IDs, same volume IDs, same
  EIP allocation IDs as in `baseline-ids.txt`.

Show the plan before applying and confirm it reads `0 to add, 0 to change, 4 to destroy`.

### 7. Prove nothing else moved

Regenerate the ID list and diff it against `baseline-ids.txt`. The only differences permitted are
the four `charlie` resources.

```bash
diff baseline-ids.txt after-ids.txt
```

Paste the diff into `PROOF.md` alongside a one-paragraph explanation of *why* the `count` version
could not have achieved this.

### 8. Add a node without touching the others

Add a sixth node `foxtrot` with a 2 GiB volume. Plan must read `0 to change, 0 to destroy`.
Then destroy everything.

---

## Acceptance criteria

- [ ] No `count` remains anywhere in the configuration
- [ ] `for_each` keys are node names
- [ ] Every plan from task 5 onward shows `0 to change, 0 to destroy` except the intentional
      `charlie` removal (exactly 4 destroys) and the `foxtrot` addition (exactly 4 adds)
- [ ] `diff` in task 7 shows only `charlie` lines
- [ ] `foxtrot`'s volume is 2 GiB and every other volume is still 1 GiB
- [ ] `PROOF.md` exists and explains the positional-index failure mode

---

<details>
<summary><b>Hint 1 — Nudge</b></summary>

Three separate design decisions are hiding in task 3:

1. What data structure holds a per-node *size* as well as a name? A list of strings cannot.
2. How do you express "alpha is the leader" without an index? Think about what you already have
   available inside a `for_each` block that a `count` block does not give you.
3. `aws_volume_attachment` has no natural key of its own — it derives one from the two resources it
   joins. Its `for_each` should iterate the same map.

</details>

<details>
<summary><b>Hint 2 — Method</b></summary>

```hcl
locals {
  nodes = {
    alpha   = { size = 1, role = "leader" }
    bravo   = { size = 1, role = "follower" }
    charlie = { size = 1, role = "follower" }
    delta   = { size = 1, role = "follower" }
    echo    = { size = 1, role = "follower" }
  }
}
```

`each.key` is the node name and is available in every one of the four resources, so
`aws_instance.node[each.key]` inside the attachment resolves correctly.

The `moved` block form is:

```hcl
moved {
  from = aws_instance.node[0]
  to   = aws_instance.node["alpha"]
}
```

Twenty of these is tedious but correct. You cannot generate `moved` blocks with a `for_each` —
they are static configuration constructs, not resources. Write them out.

</details>

<details>
<summary><b>Hint 3 — Why this matters on the exam</b></summary>

The examiner does not check that you *know* `for_each` is better. They check state addresses.

- `count` produces `resource.name[0]` — an index into an ordered list. Delete the middle element
  and every subsequent index shifts down by one, so Terraform believes `[2]` changed from
  `charlie` to `delta` and issues a destroy/create for the tail of the list.
- `for_each` produces `resource.name["charlie"]` — a key. Deleting the key deletes exactly one
  resource. Nothing shifts.

Deleting a map entry is the *correct* way to destroy one resource. That single sentence is worth
several marks.

Also note: after task 5 succeeds, the `moved` blocks have done their job and can be deleted at your
next release — but **only after every state file that could contain the old addresses has been
applied at least once.** In a multi-workspace estate that is a real deployment consideration.

</details>
