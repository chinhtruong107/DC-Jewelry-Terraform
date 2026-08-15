resource "aws_security_group" "public_security_group" {
  name        = "public_security_group"
  description = "K3s server and Traefik ingress"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "control_security_group" {
  name        = "control_security_group"
  description = "SSH access to the Control Node from approved administrator and GitHub Actions CIDRs only"
  vpc_id      = var.vpc_id

  ingress {
    description = "SSH from approved administrator and GitHub Actions CIDRs"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = distinct(concat(
      [var.config.control_node_cidr],
      var.config.github_actions_ssh_cidrs,
    ))
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "private_security_group" {
  name        = "private_security_group"
  description = "Private K3s workers and application pods"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "database_security_group" {
  name        = "database_security_group"
  description = "MySQL access from the backend private security group only"
  vpc_id      = var.vpc_id

  ingress {
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.private_security_group.id]
  }

  ingress {
    description     = "MySQL monitoring from the private PMM bastion only"
    from_port       = 3306
    to_port         = 3306
    protocol        = "tcp"
    security_groups = [aws_security_group.monitoring_security_group.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "monitoring_security_group" {
  name        = "monitoring_security_group"
  description = "Private PMM Server access from Control Node and K3s workers only"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PMM administration from Control Node only"
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.control_security_group.id]
  }

  ingress {
    description     = "PMM UI SSH tunnel from Control Node"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.control_security_group.id]
  }

  ingress {
    description     = "PMM Client metrics from K3s workers"
    from_port       = 443
    to_port         = 443
    protocol        = "tcp"
    security_groups = [aws_security_group.private_security_group.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

# Keep public and private SG ingress as standalone resources. Mixing inline
# ingress blocks with standalone rules causes Terraform/AWS drift and can
# remove cluster transport rules during subsequent applies.
resource "aws_vpc_security_group_ingress_rule" "public_http_from_internet" {
  description       = "HTTP ingress to K3s Server"
  security_group_id = aws_security_group.public_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "public_https_from_internet" {
  description       = "HTTPS ingress to K3s Server"
  security_group_id = aws_security_group.public_security_group.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "public_ssh_from_control_node" {
  description                  = "SSH from Control Node"
  security_group_id            = aws_security_group.public_security_group.id
  referenced_security_group_id = aws_security_group.control_security_group.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "k3s_api_from_control_node" {
  description                  = "K3s API from Control Node"
  security_group_id            = aws_security_group.public_security_group.id
  referenced_security_group_id = aws_security_group.control_security_group.id
  from_port                    = 6443
  to_port                      = 6443
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "k3s_api_from_workers" {
  description                  = "K3s API from private workers"
  security_group_id            = aws_security_group.public_security_group.id
  referenced_security_group_id = aws_security_group.private_security_group.id
  from_port                    = 6443
  to_port                      = 6443
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "k3s_flannel_server_from_workers" {
  description                  = "Flannel VXLAN from K3s workers"
  security_group_id            = aws_security_group.public_security_group.id
  referenced_security_group_id = aws_security_group.private_security_group.id
  from_port                    = 8472
  to_port                      = 8472
  ip_protocol                  = "udp"
}

resource "aws_vpc_security_group_ingress_rule" "private_ssh_from_control_node" {
  description                  = "SSH from Control Node"
  security_group_id            = aws_security_group.private_security_group.id
  referenced_security_group_id = aws_security_group.control_security_group.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "k3s_flannel_workers_from_server" {
  description                  = "Flannel VXLAN from K3s Server"
  security_group_id            = aws_security_group.private_security_group.id
  referenced_security_group_id = aws_security_group.public_security_group.id
  from_port                    = 8472
  to_port                      = 8472
  ip_protocol                  = "udp"
}

resource "aws_vpc_security_group_ingress_rule" "k3s_kubelet_workers_from_server" {
  description                  = "Kubelet access from K3s Server"
  security_group_id            = aws_security_group.private_security_group.id
  referenced_security_group_id = aws_security_group.public_security_group.id
  from_port                    = 10250
  to_port                      = 10250
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "private_k3s_worker_self" {
  description                  = "K3s worker-to-worker overlay and node traffic"
  security_group_id            = aws_security_group.private_security_group.id
  referenced_security_group_id = aws_security_group.private_security_group.id
  ip_protocol                  = "-1"
}
