output "repository_urls" {
  value = { for name, repository in aws_ecr_repository.app : name => repository.repository_url }
}

output "control_node_instance_profile_name" {
  value = aws_iam_instance_profile.control_node.name
}
