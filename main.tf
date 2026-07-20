# main.tf — thin renderer for terraform-grafana-cloud-access-policy
#
# Keystone: grafana_cloud_access_policy.this. No for_each children — standalone module, single resource.
# `realm` and `conditions` are nested, repeating BLOCKS on this one resource (per the live v4.40.1
# schema), not separate resource types — both rendered via `dynamic` blocks, never as for_each child
# resources. `label_policy` nests one level further inside each `realm` block and is rendered via its own
# nested `dynamic` block.

resource "grafana_cloud_access_policy" "this" {
 name = var.cloud_access_policy.name
 region = var.cloud_access_policy.region
 scopes = var.cloud_access_policy.scopes
 display_name = try(var.cloud_access_policy.display_name, null)

 dynamic "realm" {
 for_each = var.realm
 content {
 type = realm.value.type
 identifier = realm.value.identifier

 dynamic "label_policy" {
 for_each = try(realm.value.label_policy, [])
 content {
 selector = label_policy.value.selector
 }
 }
 }
 }

 dynamic "conditions" {
 for_each = var.conditions
 content {
 allowed_subnets = conditions.value.allowed_subnets
 }
 }
}
