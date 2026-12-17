resource "aws_iam_role" "cluster" {
  name = "${var.cluster_name}-cluster"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "eks.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "cluster" {
  role       = aws_iam_role.cluster.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonEKSClusterPolicy"
}

resource "aws_eks_cluster" "main" {
  name     = var.cluster_name
  version  = var.kubernetes_version
  role_arn = aws_iam_role.cluster.arn

  access_config {
    authentication_mode                         = "API"
    bootstrap_cluster_creator_admin_permissions = true
  }

  # The API is reachable only inside the VPC: run kubectl on the Control Node.
  vpc_config {
    subnet_ids              = local.private_subnet_ids
    endpoint_private_access = true
    endpoint_public_access  = false
  }

  # Avoids the much higher extended-support price. AWS upgrades the cluster
  # automatically when standard support for this version ends.
  upgrade_policy {
    support_type = "STANDARD"
  }

  depends_on = [aws_iam_role_policy_attachment.cluster]
}

# kubectl, Helm, and Jenkins on the Control Node authenticate with its IAM role.
resource "aws_eks_access_entry" "control_node" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = data.aws_iam_role.control_node.arn
}

resource "aws_eks_access_policy_association" "control_node" {
  cluster_name  = aws_eks_cluster.main.name
  principal_arn = aws_eks_access_entry.control_node.principal_arn
  policy_arn    = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy"

  access_scope {
    type = "cluster"
  }
}

locals {
  # Created by EKS and attached to the control plane and every managed node.
  cluster_security_group_id = aws_eks_cluster.main.vpc_config[0].cluster_security_group_id
}

resource "aws_vpc_security_group_ingress_rule" "api_from_control_node" {
  description                  = "Kubernetes API from the Control Node"
  security_group_id            = local.cluster_security_group_id
  referenced_security_group_id = data.aws_security_group.control.id
  from_port                    = 443
  to_port                      = 443
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "database_from_nodes" {
  description                  = "MySQL from EKS nodes"
  security_group_id            = data.aws_security_group.database.id
  referenced_security_group_id = local.cluster_security_group_id
  from_port                    = 3306
  to_port                      = 3306
  ip_protocol                  = "tcp"
}
