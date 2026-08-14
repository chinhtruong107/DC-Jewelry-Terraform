output "k3s_server_public_ip" {
  value       = aws_eip.k3s_server.public_ip
  description = "Elastic IP for Traefik ingress on the K3s server."
}

output "k3s_server_private_ip" {
  value       = aws_instance.k3s_server.private_ip
  description = "Private address used by workers to join the K3s server."
}

output "k3s_worker_private_ips" {
  value       = aws_instance.k3s_worker[*].private_ip
  description = "Private addresses of K3s workers."
}

output "control_node_public_ip" { value = aws_eip.control_node.public_ip }

output "instance_ids" {
  value = merge(
    { k3s_server = aws_instance.k3s_server.id, control_node = aws_instance.control_node.id },
    { for index, worker in aws_instance.k3s_worker : "k3s_worker_${index + 1}" => worker.id }
  )
}
