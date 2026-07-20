# providers.tf — required_providers pin for terraform-grafana-cloud-access-policy (standalone keystone `this`)
terraform {
 required_version = ">= 1.12.0"

 required_providers {
 grafana = {
 source = "grafana/grafana"
 version = "~> 4.0"
 }
 }
}
