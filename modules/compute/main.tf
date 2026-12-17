# Administration host: SSH entry point, Ansible, kubectl/Helm, and Jenkins.
resource "aws_instance" "control_node" {
  ami                    = var.config.control_node.image_id
  instance_type          = var.config.control_node.instance_type
  key_name               = var.config.key_name
  vpc_security_group_ids = var.security_group_control
  subnet_id              = var.subnet_id_control
  iam_instance_profile   = var.iam_instance_profile
  user_data              = file("${path.module}/cloudwatch_agent.sh")

  # Jenkins runs in a container, which adds one network hop. With the default
  # limit of 1 it could not obtain the instance role credentials for ECR/EKS.
  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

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
