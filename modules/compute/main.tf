## Preserve the existing public addresses when this Terraform state was created
## by the prior Frontend/Control Node model. The EC2 instances themselves can
## still be replaced when their K3s configuration changes.
moved {
  from = aws_eip.demo-eip
  to   = aws_eip.k3s_server
}

moved {
  from = aws_eip.control-node-eip
  to   = aws_eip.control_node
}

resource "aws_instance" "k3s_server" {
  ami                    = var.config.k3s_server.image_id
  instance_type          = var.config.k3s_server.instance_type
  key_name               = var.config.key_name
  vpc_security_group_ids = var.security_group_server
  subnet_id              = var.subnet_id_k3s_server
  iam_instance_profile   = var.iam_instance_profile
  user_data              = file("${path.module}/cloudwatch_agent.sh")

  root_block_device {
    volume_size = var.config.k3s_server.volume_size
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "K3s Server", Role = "k3s-server" }
}

resource "aws_eip" "k3s_server" {
  domain   = "vpc"
  instance = aws_instance.k3s_server.id
  tags     = { Name = "K3s Server EIP" }
}

resource "aws_instance" "k3s_worker" {
  count = var.config.k3s_worker.count

  ami                         = var.config.k3s_worker.image_id
  instance_type               = var.config.k3s_worker.instance_type
  key_name                    = var.config.key_name
  vpc_security_group_ids      = var.security_group_worker
  subnet_id                   = var.subnet_id_k3s_worker
  iam_instance_profile        = var.iam_instance_profile
  associate_public_ip_address = false
  user_data                   = file("${path.module}/cloudwatch_agent.sh")

  root_block_device {
    volume_size = var.config.k3s_worker.volume_size
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "K3s Worker ${count.index + 1}", Role = "k3s-worker" }
}

resource "aws_instance" "control_node" {
  ami                    = var.config.control_node.image_id
  instance_type          = var.config.control_node.instance_type
  key_name               = var.config.key_name
  vpc_security_group_ids = var.security_group_control
  subnet_id              = var.subnet_id_control
  iam_instance_profile   = var.iam_instance_profile
  user_data              = file("${path.module}/cloudwatch_agent.sh")

  root_block_device {
    volume_size = var.config.control_node.volume_size
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "Control Node", Role = "control-node" }
}

resource "aws_eip" "control_node" {
  domain   = "vpc"
  instance = aws_instance.control_node.id
  tags     = { Name = "Control Node EIP" }
}
