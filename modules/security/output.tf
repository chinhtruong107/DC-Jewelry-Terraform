output "control_security_group_id" {
  value = aws_security_group.control_security_group.id
}

output "database_security_group_id" {
  value = aws_security_group.database_security_group.id
}

output "monitoring_security_group_id" {
  value = aws_security_group.monitoring_security_group.id
}
