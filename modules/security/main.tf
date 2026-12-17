# Every ingress rule is a standalone resource. The eks/ stack adds its own rule
# to database_security_group; inline ingress blocks here would remove it on the
# next apply.
resource "aws_security_group" "control_security_group" {
  name        = "control_security_group"
  description = "SSH access to the Control Node from approved CIDRs only"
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
  description = "MySQL access from EKS nodes and PMM only"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_security_group" "monitoring_security_group" {
  name        = "monitoring_security_group"
  description = "Private PMM Server access from the Control Node only"
  vpc_id      = var.vpc_id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
}

resource "aws_vpc_security_group_ingress_rule" "control_ssh" {
  for_each = toset(concat(
    [var.config.control_node_cidr],
    var.config.github_actions_ssh_cidrs,
  ))

  description       = "SSH from an approved CIDR"
  security_group_id = aws_security_group.control_security_group.id
  cidr_ipv4         = each.value
  from_port         = 22
  to_port           = 22
  ip_protocol       = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "database_from_pmm" {
  description                  = "MySQL monitoring from PMM"
  security_group_id            = aws_security_group.database_security_group.id
  referenced_security_group_id = aws_security_group.monitoring_security_group.id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "pmm_ssh_from_control_node" {
  description                  = "PMM administration from the Control Node"
  security_group_id            = aws_security_group.monitoring_security_group.id
  referenced_security_group_id = aws_security_group.control_security_group.id
  from_port                    = 22
  to_port                      = 22
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "pmm_ui_from_control_node" {
  description                  = "PMM UI SSH tunnel from the Control Node"
  security_group_id            = aws_security_group.monitoring_security_group.id
  referenced_security_group_id = aws_security_group.control_security_group.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
}
