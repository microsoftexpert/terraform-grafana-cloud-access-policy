# SCOPE.md — terraform-grafana-cloud-access-policy (lightweight, standalone)

## Design intent

Manages a single `grafana_cloud_access_policy` as one keystone resource — a caller-scoped, region-bound
authorization boundary (scopes + realm + optional IP conditions) that Grafana Cloud tokens are later
minted against. This module renders the policy definition only; it does not mint, rotate, or output any
token itself (`grafana_cloud_access_policy_token` is out of scope — see below), and it does not solve its
own bootstrap problem: a caller needs an existing `cloud_access_policy_token` (provisioned out of band,
e.g. the org's first access policy created via the Grafana Cloud UI or API) before this module can create
*additional* access policies via Terraform.

## In scope

- `grafana_cloud_access_policy` (single, keystone `this`) — `name`, `region`, `scopes` required;
  `display_name` optional (defaults to `name` per the live schema) per the live v4.40.1 schema.
- `realm` (required, min 1, repeating nested block on the keystone resource, rendered via `dynamic
  "realm"`) — `type` ("org" or "stack") and `identifier` (org slug or stack ID) required; `label_policy`
  (nested `selector`, PromQL/LogQL) optional, zero or more.
- `conditions` (optional, repeating nested block, rendered via `dynamic "conditions"`) — `allowed_subnets`
  (Set of CIDR strings) required once an entry is supplied.

## Out of scope / consumed by id

- **`grafana_cloud_access_policy_token`** — not modeled by this module at all. This is the resource that
  actually mints a usable token against a policy this module creates; a caller wires this module's
  `policy_id` output into that resource's `access_policy_id` argument directly in the root module (or a
  future dedicated module, if one is ever authored). This module's own bootstrap-ordering constraint (see
  Design intent) is a direct consequence of this boundary.
- **`grafana_cloud_access_policy_rotating_token`** — likewise not modeled; a real, live-schema alternative
  to the static token resource above, out of scope for the same reason.
- **`data.grafana_cloud_organization`** — not created by this module. A caller resolves an org's `id` via
  this data source and passes it in as a `realm.identifier` value when `realm.type = "org"`; this module
  never looks up or creates organizations itself.
- **`grafana_cloud_stack`** — owned by `terraform-grafana-cloud-stack`. That module's own resources are
  authenticated using a token minted from a policy this module creates (see the 🏗️ end-to-end composition
  example in the README) — this module does not create stacks and has no direct Terraform-level dependency
  on `terraform-grafana-cloud-stack`.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `realm[].identifier` (when `realm[].type = "org"`) | `string` | `data.grafana_cloud_organization`'s `id` (a data source, not a sibling module in this library's catalog) |
| `realm[].identifier` (when `realm[].type = "stack"`) | `string` | A stack ID — no owning sibling module in this library's current catalog resolves this by reference; caller-supplied, or read from `terraform-grafana-cloud-stack`'s own outputs once that module is fully authored |

## 🔑 Required Grafana Auth & Scope

Grafana core auth — `cloud_access_policy_token` (see this suite's Authentication model → Grafana core →
"Cloud access policy token" convention). This is a **wholly distinct mechanism** from the base Grafana core
`auth` argument (Service Account token / API key / basic auth) used against a specific Grafana instance or
stack once it exists — a provider instance configured only with `auth` cannot reach `grafana_cloud_*`
resources at all, and vice versa. Per the live schema's own header, the token backing this provider
instance must itself already carry the `accesspolicies:read`, `accesspolicies:write`, and
`accesspolicies:delete` scopes — without all three, this module's resources are unreachable regardless of
any other permission the token holds. Configured once by the caller on whichever aliased `grafana`
provider instance is passed into this module via `providers = { grafana = ... }`; this module declares no
alias, token, or credential of its own.

Narrowest explicit scope: `region` is a required input on the keystone object (never inherited from
whatever the provider block or another policy defaults to), and `realm` pins this policy to exactly the
org or stack the caller names — there is no "apply to every org/stack" shorthand in the live schema.

## Grafana Prerequisites

- The Grafana Cloud organization (and, for `realm.type = "stack"`, the target stack) referenced by
  `realm.identifier` must already exist and be reachable via the caller's `cloud_access_policy_token`.
- `region` must be one of the org's enabled Grafana Cloud regions — confirm the current region list via
  the Grafana Cloud region-list API or the live provider schema at authoring/apply time; this module does
  not hardcode or validate against a region enum (Cloud region availability is a live, platform-side
  value, not part of this provider's Terraform schema).
- `scopes` values are validated by Grafana Cloud itself against its own scope catalog at apply time — this
  module enforces only non-emptiness at plan time, not membership in a specific closed set (the scope
  catalog is documented on grafana.com and evolves independently of this provider's schema).
- No feature-flag or minimum-Grafana-version gate is currently known for the base
  `grafana_cloud_access_policy` resource itself — re-verify per this suite's provider-migration
  convention at the start of each authoring session.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `policy_id` (primary) | Computed, stable access-policy identity; the live schema's own example wires this directly into `grafana_cloud_access_policy_token.access_policy_id` | A caller-managed `grafana_cloud_access_policy_token` resource (out of scope for this module — see above); half of this resource's Import key, paired with `region` |
| `id` | The provider's own generic resource id | Informational only — prefer `policy_id` |
| `name` | Pass-through of configured name | Informational |
| `region` | Pass-through of configured region | Required by any sibling resource/token that must be created in the same region as this policy |
| `display_name` | Recorded display_name (reflects the provider's own "defaults to name" behavior) | Informational |
| `scopes` | Pass-through of configured scopes set | Informational |
| `created_at` | Computed-only diagnostic creation timestamp | Informational — never an input |
| `updated_at` | Computed-only diagnostic last-update timestamp | Informational — never an input |

## Provider gotchas

- `policy_id` is the practical cross-reference identity (computed, Read-Only), not the generic `id` — a
  naive assumption would wrongly treat `id` or the caller-supplied `name` as `primary_output`. This module
  types `policy_id` as the primary output per the live schema's own worked example and Import syntax.
- `realm` is a Required block with a schema-enforced minimum of one entry ("Block Set, Min: 1") — this
  module's `var.realm` is a required, non-defaulted variable with a `validation {}` enforcing `length(...)
  >= 1`, so an empty call fails at plan time with a clear message rather than reaching the Grafana Cloud
  API with an invalid, realm-less policy body.
- `conditions` is genuinely optional with no minimum — zero conditions blocks (no IP allow-list beyond
  `scopes`/`realm`) is a legal, common shape, not an incomplete configuration.
- `display_name`'s "defaults to the name" behavior is a provider-side default, not something this module
  re-implements — leaving `display_name` unset (null) lets the provider apply its own documented default
  rather than this module guessing at it.
- Renaming `name` was not independently confirmed as force-new this session (no RequiresReplace annotation
  surfaced in the fetched schema text) — flagged as an open question in the README's Schema notes rather
  than asserted as fact either way.

## Design decisions

- **Standalone, not composite.** `grafana_cloud_access_policy` has no owned child resource type in this
  module — `grafana_cloud_access_policy_token` is a genuinely separate resource with its own lifecycle
  (tokens are typically rotated far more often than the policy they're minted against) and is deliberately
  left to the caller's root module, consistent with this module's own bootstrap-ordering constraint.
- **`realm` and `conditions` modeled as top-level `list(object(...))` variables**, not nested inside the
  `cloud_access_policy` object — both are repeating nested BLOCKS on the one keystone resource (not
  separate resource types), rendered via `dynamic` blocks in `main.tf`, per this suite's standalone-module
  typing pattern; keeping them as separate variables (rather than embedding lists inside the scalar object)
  keeps the required/optional distinction between the two block types visible at the variable-declaration
  level (`realm` has no default; `conditions` defaults to `[]`).
- **No scope-catalog enum enforced.** Grafana Cloud's scope catalog is platform documentation, not part of
  this provider's Terraform schema — hardcoding a closed list into this module's `validation {}` would go
  stale every time Grafana Cloud adds a new scope, silently blocking legitimate callers. Only non-emptiness
  is enforced.
