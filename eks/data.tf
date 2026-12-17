# Resources created by the foundation stack in the repository root.
data "aws_vpc" "main" {
  tags = { Name = "DCJewelry VPC" }
}

data "aws_subnet" "public_1" {
  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "DCJewelry Public Subnet 1" }
}

data "aws_subnet" "private" {
  for_each = toset(["1", "2"])

  vpc_id = data.aws_vpc.main.id
  tags   = { Name = "DCJewelry Private Subnet ${each.key}" }
}

data "aws_security_group" "control" {
  vpc_id = data.aws_vpc.main.id
  name   = "control_security_group"
}

data "aws_security_group" "database" {
  vpc_id = data.aws_vpc.main.id
  name   = "database_security_group"
}

data "aws_iam_role" "control_node" {
  name = "dcjewelry-control-node"
}

locals {
  private_subnet_ids = [for subnet in data.aws_subnet.private : subnet.id]
}
