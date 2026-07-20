# 📊 Grafana **Cloud Access Policy** Terraform Module

> Manages a single `grafana_cloud_access_policy` — the region-bound, scope-and-realm authorization
> boundary that Grafana Cloud tokens are minted against — as one standalone keystone resource. Targets
> `grafana/grafana` (`~> 4.0`).

---

## Badges

![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.12.0-7B42BC?style=flat-square&logo=terraform&logoColor=white)
![Provider](https://img.shields.io/badge/grafana%2Fgrafana-~%3E4.0-F46800?style=flat-square)
![Module Version](https://img.shields.io/badge/module-v1.0.0-1F6FEB?style=flat-square)
![Module Type](https://img.shields.io/badge/type-standalone-8957E5?style=flat-square)
![Resources](https://img.shields.io/badge/resources-1-2E7D32?style=flat-square)
![Posture](https://img.shields.io/badge/posture-plan--only-111217?style=flat-square)

---

## 🧩 Overview

- 🔌 Creates and manages a `grafana_cloud_access_policy` — `name`, `region`, `scopes` required;
 `display_name` optional (defaults to `name` per the live schema) per the live v4.40.1 schema.
- 🧬 Renders `realm` (min 1, required) and `conditions` (optional) — both repeating **nested blocks** on
 this one resource, not separate resource types — via `dynamic "realm"` / `dynamic "conditions"` in
 `main.tf`, with `label_policy` nested one level further inside each `realm` entry.
- 🆔 Emits `policy_id` as the primary output — the computed, stable identity the live schema's own worked
 example wires directly into `grafana_cloud_access_policy_token.access_policy_id`, and half of this
 resource's documented Import key (`region:policyId`). Never `name` — a required input, but not the
 identity other resources cross-reference.
- 🔑 Requires the `cloud_access_policy_token` auth mechanism — a wholly distinct provider-level credential
 from the base Grafana core `auth` argument, and itself scoped to `accesspolicies:read`,
 `accesspolicies:write`, `accesspolicies:delete` per the live schema's own header.
- 🧭 Does **not** solve its own bootstrap problem: a caller needs an existing `cloud_access_policy_token`
 (provisioned out of band) before this module can create *additional* access policies.

> 💡 **Why it matters:** an access policy's `scopes` and `realm` are the actual authorization boundary a
> minted token operates under — narrower than "the org" and broader than "one resource." Typing `scopes`
> and `realm` as explicit, validated fields (rather than leaving them inside a caller-assembled raw API
> payload) means a `terraform plan` diff surfaces exactly what authorization surface is changing before
> any token is ever minted against it — a material control in a regulated environment where over-scoped
> Cloud tokens are a real audit finding.

---

## ❤️ Support this project

If these Terraform modules have been helpful to you or your organization, I'd appreciate your support in any of the following ways:

- ⭐ **Star this repository** to help others discover this Terraform module.
- 🤝 **Connect with me on LinkedIn:** [linkedin.com/in/microsoftexpert](https://www.linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

Whether it's a star, a professional connection, or a coffee, every gesture helps keep these modules actively maintained and continually improving. Thank you for being part of the community!

---

## 🗺️ Where this fits

```mermaid
flowchart TD
 org["data.grafana_cloud_organization\n(org identifier for realm)"]:::sibling
 policy["terraform-grafana-cloud-access-policy"]:::this
 token["grafana_cloud_access_policy_token\n(caller-managed, out of band)"]:::sibling
 stack["terraform-grafana-cloud-stack\n(cloud_access_policy_token auth)"]:::sibling

 org -- "id (realm.identifier)" --> policy
 policy -- "policy_id (access_policy_id)" --> token
 token -- "cloud_access_policy_token" --> stack

 classDef this fill:#F46800,color:#FFFFFF,stroke:#F46800;
 classDef sibling fill:#E8E8E8,color:#111217,stroke:#8A8A8A;
```

Validated via the Mermaid Chart MCP (`valid: true`) before embedding. `data.grafana_cloud_organization`
feeds an org slug into a `realm.identifier` value when `realm.type = "org"`; this module's own `policy_id`
output feeds a caller-managed `grafana_cloud_access_policy_token` resource (out of scope for this module —
see `SCOPE.md`), whose minted token in turn authenticates a `terraform-grafana-cloud-stack` provider alias.
Neither the token resource nor `terraform-grafana-cloud-stack` is owned or created by this module — both
edges are the intended, documented contract for a caller's root module, not a direct Terraform-level
dependency this module declares.

---

## 🧬 What this builds

```mermaid
flowchart LR
 subgraph inputs["Inputs"]
 varcap["var.cloud_access_policy\n(object: name, region, scopes, display_name)"]
 varrealm["var.realm\n(list(object), min 1)"]
 varcond["var.conditions\n(list(object), default [])"]
 end

 keystone["grafana_cloud_access_policy.this\n(keystone)"]:::this

 varcap -- "name, region, scopes, display_name" --> keystone
 varrealm -- "dynamic realm (+ nested label_policy)" --> keystone
 varcond -- "dynamic conditions" --> keystone

 keystone --> outpolicyid["policy_id\n(primary_output)"]
 keystone --> outid["id"]
 keystone --> outname["name"]
 keystone --> outregion["region"]
 keystone --> outdisplay["display_name"]
 keystone --> outscopes["scopes"]
 keystone --> outcreated["created_at"]
 keystone --> outupdated["updated_at"]

 classDef this fill:#F46800,color:#FFFFFF,stroke:#F46800;
```

Validated via the Mermaid Chart MCP (`valid: true`) before embedding.

**Resource inventory:**

| Resource | Cardinality | Role |
|---|---|---|
| `grafana_cloud_access_policy.this` | 1 (keystone) | The access policy itself: name, region, scopes, realm (org/stack + label-policy selectors), optional IP-allow-list conditions |

---

## ✅ Provider / Versions

| Requirement | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `grafana/grafana` provider | `~> 4.0` (confirmed latest at authoring time: `4.40.1`, installed and locked during this session's `terraform init`) |
| Provider block | **None** — the caller configures `provider "grafana" {... }` (with the `cloud_access_policy_token` alias this module's auth mechanism requires) at the root module and passes it in via `providers = { grafana =... }` |

**Schema notes that bite:**

- `realm` is a **Required** block with a schema-enforced minimum of one entry (`Block Set, Min: 1`) — not
 merely an optional nested block. This module's `var.realm` is a required, non-defaulted variable with a
 `validation {}` enforcing `length(...) >= 1`.
- `policy_id`, not the generic `id` and not the caller-supplied `name`, is the resource's real cross-
 reference identity — confirmed by the live schema's own worked example
 (`grafana_cloud_access_policy_token.access_policy_id = grafana_cloud_access_policy.test.policy_id`) and
 its Import syntax (`terraform import grafana_cloud_access_policy.name "{{ region }}:{{ policyId }}"`).
- `display_name` is Optional and "Defaults to the name" per the live schema's own field description — this
 module leaves it unset (null) rather than re-deriving `name` itself, so the provider's documented default
 is the single source of truth.
- `scopes` is a **Set of String**, not a list — order is not significant and duplicates are collapsed by
 Terraform itself; this module types `var.cloud_access_policy.scopes` as `set(string)` to match.
- `conditions.allowed_subnets` is likewise a Set of String, nested one level inside an optional
 `conditions` block that itself has no schema-enforced minimum (zero conditions is legal).
- `realm.identifier`'s meaning is genuinely bimodal per the live schema's own text: "For orgs, this is the
 slug, for stacks, this is the stack ID" — this module does not validate the *format* of `identifier`
 against either shape, only that `type` is one of the two allowed values and `identifier` is non-empty.
- No `tags` block and no per-resource `timeouts {}` block are present in the live schema — this suite's
 `universal_tail = none` convention applies as-is; this module's `variables.tf` ends exactly where the resource's
 real schema ends.
- Renaming `name` was **not** independently confirmed as force-new this session — no RequiresReplace
 annotation was surfaced in the fetched schema text. Treat as an open question, not a confirmed fact
 either way, until re-verified against a live `plan` against a real Grafana Cloud org.
- Grafana Cloud's `scopes` value catalog (`metrics:read`, `logs:write`, `accesspolicies:delete`, etc.) is
 platform documentation, not part of this provider's Terraform schema — this module validates only
 non-emptiness, never membership in a hardcoded enum, so it never goes stale as Grafana Cloud adds scopes.

---

## 🔑 Required Grafana Auth & Scope

Grafana core auth — the **`cloud_access_policy_token`** provider argument (see this suite's
Authentication model → Grafana core → "Cloud access policy token" convention). This is a wholly distinct
mechanism from the base Grafana core `auth` argument (Service Account token / API key / basic auth) used
against a specific Grafana instance or stack once it exists — **a provider instance configured only with
`auth` cannot reach any `grafana_cloud_*` resource, including this one, and a provider instance configured
only with `cloud_access_policy_token` cannot reach folders, dashboards, teams, or any other stack-content
resource.** This module's resources are simply unreachable without a token carrying this specific scope.

Per the live schema's own header, the token backing this provider instance must itself already carry:

- `accesspolicies:read`
- `accesspolicies:write`
- `accesspolicies:delete`

Without all three, `terraform plan`/`apply` against this module's resource will fail with a platform-side
authorization error, not a Terraform-side one. Configured once by the caller on whichever aliased `grafana`
provider instance is passed into this module via `providers = { grafana =... }`; this module declares no
alias, token, or credential of its own. Narrowest explicit scope: `region` is a required input (never
inherited from a provider-block default), and `realm` pins this policy to exactly the org or stack the
caller names.

## Grafana Prerequisites

- The Grafana Cloud organization (and, for `realm.type = "stack"`, the target stack) referenced by
 `realm.identifier` must already exist and be reachable via the caller's `cloud_access_policy_token`.
- `region` must be one of the org's enabled Grafana Cloud regions — confirm the current region list via
 the Grafana Cloud region-list API or the live provider schema at authoring/apply time; this module does
 not hardcode or validate against a region enum.
- `scopes` values are validated by Grafana Cloud itself against its own scope catalog at apply time — this
 module enforces only non-emptiness at plan time.
- No feature-flag or minimum-Grafana-version gate is currently known for the base
 `grafana_cloud_access_policy` resource itself — re-verify per this suite's provider-migration
 convention at the start of each authoring session.

---

## 📁 Module Structure

```
terraform-grafana-cloud-access-policy/
├── providers.tf # required_providers: grafana/grafana ~> 4.0, required_version >= 1.12.0. No provider {} block.
├── variables.tf # var.cloud_access_policy (scalar keystone object) + var.realm (required, min 1) + var.conditions (optional)
├── main.tf # grafana_cloud_access_policy.this (keystone, no children) + dynamic "realm"/"conditions"
├── outputs.tf # policy_id (primary), id, name, region, display_name, scopes, created_at, updated_at
├── README.md # this file
├── SCOPE.md # lightweight cross-module contract, auth/scope, prerequisites, provider gotchas
└── examples/ # runnable example(s)
```

---

## ⚙️ Quick Start

```hcl
module "ci_metrics_reader_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "ci-metrics-reader"
    region = "prod-us-east-0"
    scopes = ["metrics:read"]
  }

  realm = [
    {
      type       = "org"
      identifier = "financialpartners"
    }
  ]
}
```

The caller configures the `grafana` provider (with the `cloud_access_policy_token`-scoped alias this
module's auth requires) once at the root module — this module never accepts its own `url`,
`cloud_access_policy_token`, or `org_id` default. `conditions` is omitted here entirely (defaults to `[]`
— no IP allow-list beyond `scopes`/`realm`).

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source module |
|---|---|---|
| `realm[].identifier` (when `type = "org"`) | `string` | `data.grafana_cloud_organization`'s `id` (a data source, not a sibling module in this library's catalog) |
| `realm[].identifier` (when `type = "stack"`) | `string` | A stack ID — no owning sibling module in this library's current catalog resolves this by reference; caller-supplied, or read from `terraform-grafana-cloud-stack`'s own outputs once that module is fully authored |

**Emits**

| Output | Description | Consumed by |
|---|---|---|
| `policy_id` | **Primary output.** Computed, stable access-policy identity; the live schema's own example wires this directly into `grafana_cloud_access_policy_token.access_policy_id` | A caller-managed `grafana_cloud_access_policy_token` resource (out of scope for this module) |
| `id` | Provider's own generic resource id (String) | Informational only — prefer `policy_id` |
| `name` | Pass-through of configured name | Informational |
| `region` | Pass-through of configured region | Required by any sibling resource/token that must be created in the same region as this policy |
| `display_name` | Recorded display_name (reflects the provider's own "defaults to name" behavior) | Informational |
| `scopes` | Pass-through of configured scopes set | Informational |
| `created_at` | Computed-only diagnostic creation timestamp | Informational — never an input |
| `updated_at` | Computed-only diagnostic last-update timestamp | Informational — never an input |

---

## 📚 Example Library

<details><summary><strong>1 · Minimal org-scoped, single-scope policy</strong></summary>

```hcl
module "metrics_reader_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "metrics-reader"
    region = "prod-us-east-0"
    scopes = ["metrics:read"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" }
  ]
}
```

> 💡 The smallest legal call: one scope, one org-scoped realm, no `display_name` (defaults to `name`), no
> `conditions` (defaults to `[]`).

</details>

<details><summary><strong>2 · Multi-scope observability-reader policy</strong></summary>

```hcl
module "observability_reader_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "observability-reader"
    region = "prod-us-east-0"
    scopes = ["metrics:read", "logs:read", "traces:read"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" }
  ]
}
```

> ℹ️ `scopes` is a Set — list order in HCL is not significant and Terraform will not report drift if the
> platform returns the same scopes in a different order.

</details>

<details><summary><strong>3 · Stack-scoped realm (single Grafana Cloud stack)</strong></summary>

```hcl
module "stack_write_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "primary-stack-writer"
    region = "prod-us-east-0"
    scopes = ["metrics:write", "logs:write"]
  }

  realm = [
    { type = "stack", identifier = "123456" }
  ]
}
```

> 💡 `realm.identifier` for `type = "stack"` is the numeric stack ID (as a string), not the stack `slug` —
> per the live schema's own text: "for stacks, this is the stack ID."

</details>

<details><summary><strong>4 · Combined org + stack realms on one policy</strong></summary>

```hcl
module "hybrid_scope_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "hybrid-org-and-stack-reader"
    region = "prod-us-east-0"
    scopes = ["metrics:read"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" },
    { type = "stack", identifier = "123456" },
  ]
}
```

> ℹ️ `realm` is a Set of blocks with a minimum of one — nothing in the live schema prevents mixing `org`
> and `stack` realm entries on the same policy; each is validated independently by this module's
> `alltrue([...])` checks.

</details>

<details><summary><strong>5 · Realm restricted to a namespace via label_policy</strong></summary>

```hcl
module "namespace_scoped_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "payments-namespace-reader"
    region = "prod-us-east-0"
    scopes = ["metrics:read", "logs:read"]
  }

  realm = [
    {
      type       = "org"
      identifier = "financialpartners"
      label_policy = [
        { selector = "{namespace=\"payments\"}" }
      ]
    }
  ]
}
```

> 🔒 `label_policy.selector` further restricts what this policy's tokens can actually query, in PromQL/LogQL
> format — a real narrowing of the authorization surface beyond `scopes` alone, useful for a
> tenant/team-scoped read-only token.

</details>

<details><summary><strong>6 · Realm with multiple label_policy selectors</strong></summary>

```hcl
module "multi_namespace_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "lending-and-servicing-reader"
    region = "prod-us-east-0"
    scopes = ["metrics:read"]
  }

  realm = [
    {
      type       = "org"
      identifier = "financialpartners"
      label_policy = [
        { selector = "{namespace=\"lending\"}" },
        { selector = "{namespace=\"servicing\"}" },
      ]
    }
  ]
}
```

> ℹ️ Multiple `label_policy` entries on one `realm` are additive per Grafana Cloud's own semantics (the
> union of matched series) — confirm against the platform docs referenced in `SCOPE.md` before relying on
> this for a hard security boundary between namespaces.

</details>

<details><summary><strong>7 · IP-restricted policy via conditions</strong></summary>

```hcl
module "office_network_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "office-network-admin"
    region = "prod-us-east-0"
    scopes = ["metrics:read", "metrics:write", "accesspolicies:read"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" }
  ]

  conditions = [
    { allowed_subnets = ["203.0.113.0/24"] }
  ]
}
```

> 🔒 `conditions` defaults to `[]` (no IP restriction) — this example is the explicit opt-in caller path
> per this module's own `variables.tf` documentation.

</details>

<details><summary><strong>8 · Multiple conditions entries with several subnets each</strong></summary>

```hcl
module "multi_site_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "multi-site-writer"
    region = "prod-us-east-0"
    scopes = ["metrics:write"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" }
  ]

  conditions = [
    { allowed_subnets = ["203.0.113.0/24", "198.51.100.0/24"] },
  ]
}
```

> ℹ️ A single `conditions` entry can carry multiple `allowed_subnets` — this module's validation only
> requires at least one subnet per entry supplied, not one subnet per entry.

</details>

<details><summary><strong>9 · Custom display_name distinct from name</strong></summary>

```hcl
module "friendly_named_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name         = "svc-alloy-fleet-writer"
    display_name = "Alloy Fleet — Metrics & Logs Writer"
    region       = "prod-us-east-0"
    scopes       = ["metrics:write", "logs:write"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" }
  ]
}
```

> 💡 Leaving `display_name` unset lets the provider apply its own documented "defaults to the name"
> behavior; this example shows the explicit override path for a more human-readable UI label.

</details>

<details><summary><strong>10 · Read-only viewer-scoped policy</strong></summary>

```hcl
module "viewer_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "org-wide-viewer"
    region = "prod-us-east-0"
    scopes = ["metrics:read", "logs:read", "traces:read", "alerts:read"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" }
  ]
}
```

> 🔒 Every scope in this example is a `:read` scope — a deliberate least-privilege policy shape for a
> dashboard-only or auditor-facing token, consistent with this suite's least-privilege posture.

</details>

<details><summary><strong>11 · Write-scoped CI/CD ingest policy</strong></summary>

```hcl
module "cicd_ingest_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "cicd-metrics-logs-writer"
    region = "prod-us-east-0"
    scopes = ["metrics:write", "logs:write"]
  }

  realm = [
    { type = "stack", identifier = "123456" }
  ]

  conditions = [
    { allowed_subnets = ["10.20.0.0/16"] }
  ]
}
```

> 💡 A stack-scoped, write-only, IP-restricted policy — the shape most CI/CD Alloy/Agent ingest tokens
> should take: no read scopes, no org-wide realm, no unrestricted source IP range.

</details>

<details><summary><strong>12 · Policy-management (meta) policy</strong></summary>

```hcl
module "policy_admin_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "access-policy-administrator"
    region = "prod-us-east-0"
    scopes = ["accesspolicies:read", "accesspolicies:write", "accesspolicies:delete"]
  }

  realm = [
    { type = "org", identifier = "financialpartners" }
  ]

  conditions = [
    { allowed_subnets = ["203.0.113.0/24"] }
  ]
}
```

> ⚠️ A policy carrying the `accesspolicies:*` scopes can create, modify, and delete other access
> policies — including, potentially, itself. Restrict `conditions.allowed_subnets` on any policy with this
> scope set and treat the resulting token as a high-value credential per this suite's human judgment
> guidance.

</details>

<details><summary><strong>13 · Two regional policies via for_each at the calling module</strong></summary>

```hcl
locals {
  regional_reader_policies = {
    "prod-us-east-0" = "financialpartners"
    "prod-eu-west-0" = "financialpartners-eu"
  }
}

module "regional_metrics_reader" {
  for_each  = local.regional_reader_policies
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "metrics-reader-${each.key}"
    region = each.key
    scopes = ["metrics:read"]
  }

  realm = [
    { type = "org", identifier = each.value }
  ]
}
```

> ℹ️ This module itself has no `for_each` children (standalone, one keystone resource per instance) — a
> caller wanting one policy per region wraps the module call itself in `for_each`, keyed by region (never
> by list position), so adding or removing one region never re-indexes another.

</details>

<details><summary><strong>14 · Resolving realm.identifier from a live org data source</strong></summary>

```hcl
data "grafana_cloud_organization" "current" {
  slug = "financialpartners"
}

module "dynamic_org_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "dynamic-org-reader"
    region = "prod-us-east-0"
    scopes = ["metrics:read"]
  }

  realm = [
    { type = "org", identifier = data.grafana_cloud_organization.current.id }
  ]
}
```

> 💡 Mirrors the live schema's own worked `Example Usage` block — resolving the org identifier via
> `data.grafana_cloud_organization` rather than hardcoding a slug, so the same root config can be
> reparameterized per financial-services tenant Cloud org without editing the module call body.

</details>

<details><summary><strong>15 · 🏗️ End-to-end composition — policy → token → cloud stack</strong></summary>

```hcl
data "grafana_cloud_organization" "current" {
  slug = "financialpartners"
}

module "stack_bootstrap_policy" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-access-policy.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt }

  cloud_access_policy = {
    name   = "stack-bootstrap-admin"
    region = "prod-us-east-0"
    scopes = ["stacks:read", "stacks:write", "stack-service-accounts:write"]
  }

  realm = [
    { type = "org", identifier = data.grafana_cloud_organization.current.id }
  ]

  conditions = [
    { allowed_subnets = ["10.30.0.0/16"] }
  ]
}

# This module never mints a token itself — the caller's root module wires this module's policy_id
# output into a grafana_cloud_access_policy_token resource directly.
resource "grafana_cloud_access_policy_token" "stack_bootstrap" {
  region           = module.stack_bootstrap_policy.region
  access_policy_id = module.stack_bootstrap_policy.policy_id
  name             = "stack-bootstrap-token"
  display_name     = "Stack Bootstrap Token"
}

# Conceptual downstream consumer — terraform-grafana-cloud-stack is not fully authored as of this session;
# this call shape illustrates the intended contract, not an independently verified plan.
provider "grafana" {
  alias                     = "cloud_mgmt_bootstrapped"
  cloud_access_policy_token = grafana_cloud_access_policy_token.stack_bootstrap.token
}

module "primary_stack" {
  source    = "git::https://github.com/microsoftexpert/terraform-grafana-cloud-stack.git?ref=v1.0.0"
  providers = { grafana = grafana.cloud_mgmt_bootstrapped }

  # terraform-grafana-cloud-stack's own cloud_stack object — see that module's own README/SCOPE.md for its
  # real variable names once fully authored.
}
```

> ⚠️ `grafana_cloud_access_policy_token.token` is a secret-bearing computed attribute — it must be marked
> `sensitive = true` wherever a caller's own root module re-exposes it in an output, and moved to a secrets
> manager immediately per this suite's secure-by-default convention. This module itself never handles or
> outputs a token value — only `policy_id`, which is not sensitive.

</details>

---

## 📥 Inputs

| Variable | Type (summary) | Default | Required |
|---|---|---|---|
| `cloud_access_policy` | object — `name`, `region`, `scopes` required; `display_name` optional | n/a | Yes |
| `realm` | `list(object(...))` — `type`, `identifier` required per entry; `label_policy` optional; min 1 entry | n/a | Yes |
| `conditions` | `list(object(...))` — `allowed_subnets` required per entry | `[]` | No |

<details><summary><strong>Full object schemas</strong></summary>

```hcl
variable "cloud_access_policy" {
  type = object({
    name         = string
    region       = string
    scopes       = set(string)
    display_name = optional(string)
  })
}

variable "realm" {
  type = list(object({
    type       = string # "org" or "stack"
    identifier = string # org slug (type = "org") or stack ID (type = "stack")
    label_policy = optional(list(object({
      selector = string # PromQL/LogQL label selector
    })), [])
  }))
  # No default — required, min 1 entry enforced via validation{}
}

variable "conditions" {
  type = list(object({
    allowed_subnets = set(string) # CIDR strings
  }))
  default = []
}
```

</details>

---

## 🧾 Outputs

| Output | Description | Sensitive / Conditional |
|---|---|---|
| `policy_id` | **Primary output.** Computed, stable access-policy identity | No |
| `id` | Provider's own generic resource id (String) | No |
| `name` | Pass-through of configured name | No |
| `region` | Pass-through of configured region | No |
| `display_name` | Recorded display_name (provider default applied if unset) | No |
| `scopes` | Pass-through of configured scopes set | No |
| `created_at` | Computed-only diagnostic creation timestamp | No |
| `updated_at` | Computed-only diagnostic last-update timestamp | No |

This module never outputs a token value — `grafana_cloud_access_policy_token` is a separate resource this
module does not create (see `SCOPE.md`).

---

## 🧠 Architecture Notes

- **`realm` is required with a schema-enforced minimum of one entry.** `variables.tf` types `var.realm` as
 a non-defaulted `list(object(...))` and adds a `validation { condition = length(var.realm) >= 1... }`
 block, so an empty call fails at `plan` time with a clear message rather than reaching the Grafana Cloud
 API with an invalid, realm-less policy body — a stricter posture than this module's own governing prompt
 initially enumerated (see `variables.tf`'s file-header Discovery Correction note).
- **`realm` and `conditions` are top-level variables, not nested inside `cloud_access_policy`.** Both are
 repeating nested *blocks* on the one keystone resource (not separate resource types) — modeling them as
 their own `list(object(...))` variables keeps the required-vs-optional distinction between the two block
 types visible at the variable-declaration level (`realm` has no default; `conditions` defaults to `[]`),
 rather than burying that distinction inside one large object's field defaults.
- **`label_policy` is rendered via a nested `dynamic` block inside `dynamic "realm"`.** `main.tf`'s
 `dynamic "realm"` content block contains its own `dynamic "label_policy" { for_each = try(realm.value.
 label_policy, [])... }` — two levels of `dynamic` nesting, matching the live schema's own two levels of
 block nesting (`realm` → `realm.label_policy`) exactly.
- **No scope-catalog enum enforced.** Grafana Cloud's scope catalog is platform documentation, not part of
 this provider's Terraform schema — hardcoding a closed list into this module's `validation {}` would go
 stale every time Grafana Cloud adds a new scope, silently blocking legitimate callers. Only non-emptiness
 is enforced on `scopes`, and non-emptiness of `allowed_subnets` per supplied `conditions` entry.
- **`policy_id` vs. `id` vs. `name`.** Three distinct string-shaped fields exist on this resource;
 `policy_id` is the only one the live schema's own worked example and Import syntax treat as the durable
 cross-reference identity. This module's `outputs.tf` deliberately orders `policy_id` first and documents
 why `id`/`name` are informational-only in each output's own description, not just in prose here.
- **No `for_each` children.** This is a standalone module — one `grafana_cloud_access_policy.this` per
 module instance, no owned child resource type. `grafana_cloud_access_policy_token` is explicitly out of
 scope (see `SCOPE.md`); a caller wanting one policy per region/stack wraps the *module call itself* in
 `for_each` (see Example 13), not something this module renders internally.
- **Cloud-only, no OSS/Enterprise applicability.** `grafana_cloud_access_policy` (and the
 `cloud_access_policy_token` auth mechanism it depends on) has no meaning against a self-managed
 OSS/Enterprise Grafana instance — this is a Grafana-Cloud-exclusive resource family, unlike
 `grafana_folder`/`grafana_dashboard`/`grafana_data_source`, which apply to both.

---

## 🧱 Design Principles

| Concern | Safe default (this module) | Opt-out |
|---|---|---|
| Scope breadth | `scopes` has no default — the caller must explicitly enumerate every scope; there is no "all scopes" shorthand in the live schema or this module | Caller lists exactly the scopes needed; least-privilege is structural, not a configurable toggle |
| Realm breadth | `realm` has no default and requires at least one explicit entry — there is no "apply to every org/stack" shorthand | Caller lists exactly the org(s)/stack(s) this policy should apply to |
| IP restriction | `conditions` defaults to `[]` (no IP allow-list beyond `scopes`/`realm`) | Caller supplies `conditions[].allowed_subnets` explicitly to add IP-based hardening (see Examples 7, 8, 11, 12, 15) |
| Display naming | `display_name` defaults to `null`, letting the provider apply its own documented "defaults to the name" behavior rather than this module guessing | Caller sets `cloud_access_policy.display_name` explicitly |
| Token minting | This module never mints, rotates, or outputs a `grafana_cloud_access_policy_token` — only the policy definition | Caller creates `grafana_cloud_access_policy_token` directly in the root module, wiring in this module's `policy_id`/`region` outputs (see Example 15); the token's `sensitive = true` output is the caller's responsibility to move to a secrets manager immediately |
| Org/stack scope | No implicit "whatever the provider defaults to" — `region` and every `realm.identifier` are explicit, required fields on this module's own inputs | N/A — this is not user-overridable; it is a hard module design rule per this suite's secure-by-default "Org/stack scope" convention |

---

## 🚀 Runbook

```powershell
cd C:\GitHubCode\newgrafanamodules\terraform-grafana-cloud-access-policy
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin consumers at `?ref=v1.0.0`, never a branch. This module is **plan-only** in this authoring pipeline —
no `apply` is ever run here; a human applies from CI against a real Grafana Cloud org, using a token
scoped as described in §7.

---

## 🧪 Testing

`terraform validate` + `terraform fmt -check` together confirm: every field in `var.cloud_access_policy`,
`var.realm`, and `var.conditions` type-checks against the schemas declared in `variables.tf`; the seven
`validation {}` blocks (name/region non-empty, scopes non-empty, realm min-1/type-enum/identifier-non-
empty/label_policy-selector-non-empty, conditions allowed_subnets non-empty) are themselves syntactically
valid; and the whole file set is canonically formatted. These checks run entirely offline — no
`cloud_access_policy_token` or live Grafana Cloud org is required.

What this harness **cannot** catch: whether the caller's `cloud_access_policy_token` actually carries the
`accesspolicies:read`/`write`/`delete` scopes this module's resource requires; whether a given `region`
string is a real, currently-enabled Grafana Cloud region; whether a given `scopes` entry is a real,
currently-valid scope keyword in Grafana Cloud's own catalog; whether a `realm.identifier` actually
resolves to an existing org slug or stack ID; or whether renaming `name` on an existing policy is genuinely
force-new (flagged as an open question in §6, not resolved by this offline gate). All of these surface only
at `plan`/`apply` time against a real Grafana Cloud organization.

---

## 💬 Example Output

```
$ terraform output

created_at = "2026-06-02T14:31:07Z"
display_name = "stack-bootstrap-admin"
id = "policy-a1b2c3"
name = "stack-bootstrap-admin"
policy_id = "a1b2c3d4-e5f6-7890-abcd-ef1234567890"
region = "prod-us-east-0"
scopes = [
 "stacks:read",
 "stacks:write",
 "stack-service-accounts:write",
]
updated_at = "2026-06-02T14:31:07Z"
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| `plan` fails: "cloud_access_policy.name must be a non-empty string" | `cloud_access_policy.name` was omitted or blank | Set a non-empty, unique policy name |
| `plan` fails: "cloud_access_policy.region must be a non-empty string" | `cloud_access_policy.region` was omitted or blank | Set a valid Grafana Cloud region string (e.g. `"prod-us-east-0"`) |
| `plan` fails: "cloud_access_policy.scopes must contain at least one scope string" | `scopes` was left empty | List at least one valid Grafana Cloud scope |
| `plan` fails: "realm must contain at least one entry" | `realm` was omitted or set to `[]` | Supply at least one `{ type, identifier }` entry |
| `plan` fails: "Every realm entry's type must be exactly..." | A `realm[].type` value other than `"org"`/`"stack"` | Correct the value to exactly `"org"` or `"stack"` |
| `plan` fails: "Every realm entry's identifier must be a non-empty string" | A `realm[].identifier` was blank | Supply the org slug (for `"org"`) or stack ID (for `"stack"`) |
| `plan` fails: "Every conditions entry's allowed_subnets must contain at least one CIDR subnet string" | A `conditions[]` entry was supplied with an empty `allowed_subnets` | Remove the empty entry, or supply at least one CIDR string |
| `apply` fails with an authorization/permission error against Grafana Cloud | The provider's `cloud_access_policy_token` lacks `accesspolicies:write`/`delete`, or the token is scoped to a different org than `realm.identifier` targets | Confirm the token's own scopes and org/stack binding via the Grafana Cloud UI or API before retrying |
| `apply` fails referencing an unknown `region` | The `region` string is not a currently-enabled Grafana Cloud region | Confirm against the Grafana Cloud region-list API; do not assume this module validates region strings |
| `apply` fails referencing an unknown `realm.identifier` | The org slug or stack ID does not exist, or the token cannot see it | Confirm the org/stack exists and is reachable by the same token configured on this provider alias |
| `terraform init` can't find provider version `~> 4.0` | Local provider cache is stale or offline | Re-run `terraform init -backend=false -upgrade`, or confirm network access to the Terraform Registry |

---

## 🔗 Related Docs

- Provider resource docs: `grafana_cloud_access_policy` (`grafana/grafana` provider, Terraform Registry)
- This module's `SCOPE.md` — lightweight cross-module contract, required auth/scope, Grafana
 prerequisites, provider gotchas, design decisions
- Sibling modules referenced above: `terraform-grafana-cloud-stack` (Cloud-management layer, requires
 `cloud_access_policy_token` — not yet fully authored as of this session; treat Example 15's call shape
 as illustrative)
