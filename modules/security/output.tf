output "public_security_group_id" {
  value = aws_security_group.public_security_group.id
}

output "k3s_server_security_group_id" {
  value       = aws_security_group.public_security_group.id
  description = "Security group for the public K3s server and Traefik."
}

output "private_security_group_id" {
  value = aws_security_group.private_security_group.id
}

output "k3s_worker_security_group_id" {
  value       = aws_security_group.private_security_group.id
  description = "Security group for private K3s workers."
}

output "control_security_group_id" {
  value = aws_security_group.control_security_group.id
}

output "database_security_group_id" {
  value = aws_security_group.database_security_group.id
}

output "monitoring_security_group_id" {
  value = aws_security_group.monitoring_security_group.id
}
