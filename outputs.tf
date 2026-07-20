# outputs.tf — primary_output first (policy_id), then id/name/region/display_name/scopes, then the
# computed-only diagnostic timestamps, for terraform-grafana-cloud-access-policy
#
# policy_id, not name or the generic id, is the correct primary_output — the live schema's own Import
# syntax (`terraform import grafana_cloud_access_policy.name "{{ region }}:{{ policyId }}"`) confirms
# policy_id is the resource's real, stable cross-reference identity. `name` is a required input but is
# NOT the identity sibling resources (e.g. grafana_cloud_access_policy_token.access_policy_id) key on.
# created_at/updated_at are computed-only diagnostic timestamps — secondary outputs only, never treated
# as an input or as primary_output.

output "policy_id" {
 description = "Primary output. This access policy's stable, computed policy_id (grafana_cloud_access_policy.this.policy_id) — the identity sibling resources cross-reference, most notably grafana_cloud_access_policy_token.access_policy_id (the provider's own documented example wires exactly this attribute into that resource). Also half of this resource's Import key, paired with region (`terraform import grafana_cloud_access_policy.name \"{{ region }}:{{ policyId }}\"`). Region/org-specific — do not assume portability of this value between Grafana Cloud regions or organizations."
 value = grafana_cloud_access_policy.this.policy_id
}

output "id" {
 description = "The provider's own generic resource id (grafana_cloud_access_policy.this.id) — a String per the live v4.40.1 schema (\"The ID of this resource\"). Informational only — prefer policy_id for all cross-module wiring and for terraform import, per the provider's own documented Import syntax."
 value = grafana_cloud_access_policy.this.id
}

output "name" {
 description = "Pass-through of this access policy's configured name. Informational only — not the identity other resources cross-reference; see policy_id."
 value = grafana_cloud_access_policy.this.name
}

output "region" {
 description = "Pass-through of this access policy's configured region. Required by any sibling resource (e.g. grafana_cloud_access_policy_token) that must be created in the same region as this policy — the live schema scopes access policies and their tokens per-region, not globally."
 value = grafana_cloud_access_policy.this.region
}

output "display_name" {
 description = "This access policy's display_name as recorded by Grafana Cloud. Reflects the provider's own \"Defaults to the name\" behavior when the caller left display_name unset. Informational only."
 value = grafana_cloud_access_policy.this.display_name
}

output "scopes" {
 description = "Pass-through of this access policy's configured scopes set. Informational only — the caller already holds this value; exposed for convenience when this module's outputs are the only handle a downstream root config has on the policy."
 value = grafana_cloud_access_policy.this.scopes
}

output "created_at" {
 description = "Computed-only diagnostic timestamp — this access policy's creation date, as recorded by Grafana Cloud. Never an input; informational only."
 value = grafana_cloud_access_policy.this.created_at
}

output "updated_at" {
 description = "Computed-only diagnostic timestamp — this access policy's last-update date, as recorded by Grafana Cloud. Never an input; informational only."
 value = grafana_cloud_access_policy.this.updated_at
}
