output "cluster_name" {
  value = aws_eks_cluster.main.name
}

output "ingress_public_ip" {
  value       = aws_eip.ingress.public_ip
  description = "Static IP for the DuckDNS A record."
}

output "ingress_node_ports" {
  value       = var.ingress_node_ports
  description = "NodePorts to set on the Traefik Service."
}

output "update_kubeconfig_command" {
  value       = "aws eks update-kubeconfig --region ${var.region} --name ${aws_eks_cluster.main.name}"
  description = "Run on the Control Node."
}
