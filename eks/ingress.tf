# Internet -> NLB -> Traefik NodePort. Terraform owns the load balancer, so
# "terraform destroy" removes it. One created by a Kubernetes Service would be
# left behind, keep billing, and block deletion of the VPC.
resource "aws_eip" "ingress" {
  domain = "vpc"
  tags   = { Name = "DCJewelry Ingress EIP" }
}

resource "aws_security_group" "ingress" {
  name        = "dcjewelry_ingress"
  description = "Public HTTP and HTTPS to the ingress load balancer"
  vpc_id      = data.aws_vpc.main.id
}

resource "aws_vpc_security_group_ingress_rule" "public" {
  for_each = { http = 80, https = 443 }

  description       = "${each.key} from the Internet"
  security_group_id = aws_security_group.ingress.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = each.value
  to_port           = each.value
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_egress_rule" "to_nodes" {
  for_each = var.ingress_node_ports

  description                  = "Traefik ${each.key} NodePort"
  security_group_id            = aws_security_group.ingress.id
  referenced_security_group_id = local.cluster_security_group_id
  from_port                    = each.value
  to_port                      = each.value
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "nodes_from_ingress" {
  for_each = var.ingress_node_ports

  description                  = "Traefik ${each.key} NodePort from the load balancer"
  security_group_id            = local.cluster_security_group_id
  referenced_security_group_id = aws_security_group.ingress.id
  from_port                    = each.value
  to_port                      = each.value
  ip_protocol                  = "tcp"
}

# A single subnet gives a single static IP for the DuckDNS A record.
resource "aws_lb" "ingress" {
  name                             = "dcjewelry-ingress"
  load_balancer_type               = "network"
  security_groups                  = [aws_security_group.ingress.id]
  enable_cross_zone_load_balancing = true

  subnet_mapping {
    subnet_id     = data.aws_subnet.public_1.id
    allocation_id = aws_eip.ingress.id
  }
}

resource "aws_lb_target_group" "ingress" {
  for_each = var.ingress_node_ports

  name     = "dcjewelry-${each.key}"
  port     = each.value
  protocol = "TCP"
  vpc_id   = data.aws_vpc.main.id

  health_check {
    protocol = "TCP"
  }
}

resource "aws_lb_listener" "ingress" {
  for_each = { http = 80, https = 443 }

  load_balancer_arn = aws_lb.ingress.arn
  port              = each.value
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.ingress[each.key].arn
  }
}

resource "aws_autoscaling_attachment" "ingress" {
  for_each = aws_lb_target_group.ingress

  autoscaling_group_name = aws_eks_node_group.main.resources[0].autoscaling_groups[0].name
  lb_target_group_arn    = each.value.arn
}
