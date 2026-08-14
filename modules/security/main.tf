resource "aws_security_group" "public_security_group" {
  name        = "public_security_group"
  description = "K3s server and Traefik ingress"
  vpc_id      = var.vpc_id
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.control_security_group.id]
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "control_security_group" {
  name        = "control_security_group"
  description = "SSH access to the Control Node only"
  vpc_id      = var.vpc_id

  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.config.control_node_cidr]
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
  ingress {
    from_port       = 22
    to_port         = 22
    protocol        = "tcp"
    security_groups = [aws_security_group.control_security_group.id]
  }

  ingress {
    description = "K3s worker-to-worker overlay and node traffic"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    self        = true
  }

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

# These standalone rules avoid a dependency cycle between the K3s Server and
# worker security groups while keeping all cluster transport private.
resource "aws_security_group_rule" "k3s_api_from_workers" {
  type                     = "ingress"
  description              = "K3s API from private workers"
  from_port                = 6443
  to_port                  = 6443
  protocol                 = "tcp"
  security_group_id        = aws_security_group.public_security_group.id
  source_security_group_id = aws_security_group.private_security_group.id
}

resource "aws_security_group_rule" "k3s_api_from_control_node" {
  type                     = "ingress"
  description              = "kubectl and Helm from Control Node"
  from_port                = 6443
  to_port                  = 6443
  protocol                 = "tcp"
  security_group_id        = aws_security_group.public_security_group.id
  source_security_group_id = aws_security_group.control_security_group.id
}

resource "aws_security_group_rule" "k3s_flannel_server_from_workers" {
  type                     = "ingress"
  description              = "Flannel VXLAN from K3s workers"
  from_port                = 8472
  to_port                  = 8472
  protocol                 = "udp"
  security_group_id        = aws_security_group.public_security_group.id
  source_security_group_id = aws_security_group.private_security_group.id
}

resource "aws_security_group_rule" "k3s_flannel_workers_from_server" {
  type                     = "ingress"
  description              = "Flannel VXLAN from K3s Server"
  from_port                = 8472
  to_port                  = 8472
  protocol                 = "udp"
  security_group_id        = aws_security_group.private_security_group.id
  source_security_group_id = aws_security_group.public_security_group.id
}

resource "aws_security_group_rule" "k3s_kubelet_workers_from_server" {
  type                     = "ingress"
  description              = "Kubelet access from K3s Server"
  from_port                = 10250
  to_port                  = 10250
  protocol                 = "tcp"
  security_group_id        = aws_security_group.private_security_group.id
  source_security_group_id = aws_security_group.public_security_group.id
}
