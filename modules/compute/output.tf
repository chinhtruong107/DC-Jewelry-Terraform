output "control_node_public_ip" { value = aws_eip.control_node.public_ip }
output "control_node_private_ip" { value = aws_instance.control_node.private_ip }

output "instance_ids" {
  value = { control_node = aws_instance.control_node.id }
}
