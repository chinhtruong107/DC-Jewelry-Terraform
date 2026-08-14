output "k3s_server_public_ip" {
  value       = module.compute.k3s_server_public_ip
  description = "Elastic IP for Traefik ingress."
}

output "k3s_server_private_ip" {
  value       = module.compute.k3s_server_private_ip
  description = "Private endpoint used by workers to join K3s."
}

output "control_node_public_ip" {
  value = module.compute.control_node_public_ip
}

output "k3s_worker_private_ips" {
  value       = module.compute.k3s_worker_private_ips
  description = "Private K3s worker addresses."
}

output "pmm_private_ip" {
  value = module.monitoring.private_ip
}

output "rds_endpoint" {
  value = module.database.endpoint
}

output "sns_alert_topic_arn" {
  value       = module.observability.alert_topic_arn
  description = "SNS topic to use as the target of CloudWatch alarms."
}

output "telegram_alerts_enabled" {
  value       = nonsensitive(module.observability.telegram_alerts_enabled)
  description = "True when SNS alerts are forwarded to the configured Telegram chat."
}
