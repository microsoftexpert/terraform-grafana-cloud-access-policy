# variables.tf — deeply-typed input schema for terraform-grafana-cloud-access-policy
#
# Live schema verified against the live grafana/grafana v4.40.1 schema:
# - grafana_cloud_access_policy (provider_doc_id 12764726)
#
# Field mapping below is grounded directly in the live provider schema.
#
# ----------------------------------------------------------------------------------------------------
# DISCOVERY CORRECTION during initial authoring
# ----------------------------------------------------------------------------------------------------
# The scaffold named name/region/scopes as the required fields to type. The live schema additionally
# confirms `realm` itself is Required ("Block Set, Min: 1") — not merely an optional nested block to
# render "if supplied". This module types `realm` as a required, non-defaulted list(object(...)) with a
# validation{} enforcing at least one entry, matching the live schema exactly rather than the scaffold's
# partial enumeration.
#
# `conditions` is genuinely Optional in the live schema (a Block Set with no Min) — modeled as an
# optional(list(object(...)), []) variable; zero conditions blocks is a legal, common shape (no IP
# allow-list restriction beyond scopes/realm).
#
# `display_name` is Optional and the live schema states it "Defaults to the name" — this module leaves it
# `optional(string)` (null) rather than re-deriving `var.cloud_access_policy.name` itself, so the
# provider's own documented default behavior is the single source of truth.
#
# No universal tail: this resource's live schema has no `tags` block and no per-resource `timeouts {}`
# block (the live schema returned neither) — this suite's "universal_tail = none" convention applies as-is.

variable "cloud_access_policy" {
 description = <<-DESC
 Configuration for the keystone grafana_cloud_access_policy.this resource's scalar (non-repeating)
 fields.

 name = (Required) Name of the access policy. Immutable in practice — the live schema's
 Import syntax (`terraform import grafana_cloud_access_policy.name "{{ region }}:
 {{ policyId }}"`) keys on region + policy_id, not name, but Grafana Cloud access
 policy names are typically treated as stable identifiers by callers; changing this
 value was not independently schema-confirmed as force-new this session (no
 RequiresReplace annotation was surfaced in the fetched schema text) — treat as an
 inference, not a confirmed fact, and re-verify against the live schema before
 relying on it.
 region = (Required) Region where the Grafana Cloud API is deployed for this policy (e.g.
 "prod-us-east-0", "eu-west-0"). Per the live schema: "Generally where the stack is
 deployed. Use the region list API to get the list of available regions." This module
 does not enumerate or validate the region string against a hardcoded list — the set
 of valid regions is a live, Grafana-Cloud-side value, not a Terraform schema enum;
 re-confirm the current region list via the Cloud API before authoring a root config,
 not against a value baked into this module.
 scopes = (Required) Set of access-policy scope strings (e.g. "metrics:read", "logs:write",
 "accesspolicies:read"). Per the live schema: "See https://grafana.com/docs/grafana-
 cloud/security-and-account-management/authentication-and-permissions/access-policies/
 #scopes for possible values." This module does not enumerate the scope catalog as a
 closed validation{} allow-list — Grafana Cloud's own scope catalog evolves
 independently of this provider's schema and is not itself part of the Terraform
 schema; only non-emptiness is enforced (an access policy with zero scopes cannot
 authorize anything and has no legitimate use).
 display_name = (Optional) Display name of the access policy. Per the live schema: "Defaults to the
 name." Left `optional(string)` (null) — this module renders whatever the caller sets
 and otherwise omits the argument entirely so the provider's own documented default
 applies, rather than this module re-deriving `name` itself and risking drift from the
 provider's actual behavior.
 DESC
 type = object({
 name = string
 region = string
 scopes = set(string)
 display_name = optional(string)
 })

 validation {
 condition = length(trimspace(var.cloud_access_policy.name)) > 0
 error_message = "cloud_access_policy.name must be a non-empty string — Grafana requires a name for every access policy."
 }

 validation {
 condition = length(trimspace(var.cloud_access_policy.region)) > 0
 error_message = "cloud_access_policy.region must be a non-empty string — the live grafana_cloud_access_policy schema requires the Grafana Cloud region this policy is deployed against (e.g. \"prod-us-east-0\")."
 }

 validation {
 condition = length(var.cloud_access_policy.scopes) > 0
 error_message = "cloud_access_policy.scopes must contain at least one scope string — an access policy with zero scopes cannot authorize anything and has no legitimate use. See the Grafana Cloud access-policies scopes reference for valid values."
 }
}

# ----------------------------------------------------------------------------------------------------
# realm — Required, repeating nested block (live schema: "Block Set, Min: 1") on the one keystone
# resource. Rendered via `dynamic "realm"` in main.tf, NOT as a separate for_each child resource — this
# is a nested block on grafana_cloud_access_policy itself, not an independent resource type.
# ----------------------------------------------------------------------------------------------------
variable "realm" {
 description = <<-DESC
 One or more realm blocks scoping this access policy to a Grafana Cloud org or a specific stack. The
 live schema requires at least one realm block (Min: 1) — this module mirrors that as a required,
 non-defaulted variable rather than an optional(..., []) one, so an empty call fails at plan time with
 a clear validation message instead of reaching Grafana Cloud with an invalid, realm-less policy body.

 type = (Required) Whether this realm is a Cloud org ("org") or a specific stack ("stack").
 Validated below against this exact two-value closed set, per the live schema's own
 prose: "Should be one of org or stack."
 identifier = (Required) The identifier of the org or stack this realm applies to. Per the live
 schema: "For orgs, this is the slug, for stacks, this is the stack ID." This module
 does not resolve org slugs or stack IDs via a data source internally — the caller
 supplies the identifier directly (e.g. from a `grafana_cloud_organization` data
 source's `id`, or a sibling `terraform-grafana-cloud-stack` module's stack id output).
 label_policy = (Optional, default []) Zero or more label-policy blocks further restricting this
 realm to a PromQL/LogQL label selector.
 selector = (Required) The label selector to match in a metrics or logs query,
 in PromQL or LogQL format (e.g. "{namespace=\"default\"}").
 DESC
 type = list(object({
 type = string
 identifier = string
 label_policy = optional(list(object({
 selector = string
 })), [])
 }))

 validation {
 condition = length(var.realm) >= 1
 error_message = "realm must contain at least one entry — the live grafana_cloud_access_policy schema requires a minimum of one realm block per access policy."
 }

 validation {
 condition = alltrue([for r in var.realm: contains(["org", "stack"], r.type)])
 error_message = "Every realm entry's type must be exactly \"org\" or \"stack\" — per the live schema: \"Should be one of org or stack.\""
 }

 validation {
 condition = alltrue([for r in var.realm: length(trimspace(r.identifier)) > 0])
 error_message = "Every realm entry's identifier must be a non-empty string — an org slug (for type = \"org\") or a stack ID (for type = \"stack\")."
 }

 validation {
 condition = alltrue([for r in var.realm: alltrue([for lp in r.label_policy: length(trimspace(lp.selector)) > 0])])
 error_message = "Every realm.label_policy entry's selector must be a non-empty PromQL/LogQL label selector string."
 }
}

# ----------------------------------------------------------------------------------------------------
# conditions — Optional, repeating nested block (live schema: "Block Set", no Min) on the one keystone
# resource. Rendered via `dynamic "conditions"` in main.tf. Defaults to an empty list — no IP allow-list
# restriction is imposed beyond whatever `scopes`/`realm` already scope this policy to; a caller adding
# IP-based hardening does so explicitly by supplying entries here.
# ----------------------------------------------------------------------------------------------------
variable "conditions" {
 description = <<-DESC
 Zero or more conditions blocks further restricting this access policy, e.g. by source IP. Defaults to
 an empty list — this module renders no conditions block until the caller supplies at least one entry.

 allowed_subnets = (Required, once a conditions entry is supplied) Set of CIDR subnet strings this
 access policy's tokens may be used from. Per the live schema: "Conditions that
 apply to the access policy, such as IP Allow lists."
 DESC
 type = list(object({
 allowed_subnets = set(string)
 }))
 default = []

 validation {
 condition = alltrue([for c in var.conditions: length(c.allowed_subnets) > 0])
 error_message = "Every conditions entry's allowed_subnets must contain at least one CIDR subnet string — a conditions block with an empty allow-list has no meaningful effect and likely indicates a caller mistake."
 }
}
