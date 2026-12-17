variable "config" {
  description = "Control Node EC2 configuration. Its software is installed by Ansible after provisioning."
  type = object({
    key_name     = string
    keypair_path = string
    control_node = object({ image_id = string, instance_type = string, volume_size = number })
  })
}

variable "subnet_id_control" { type = string }
variable "security_group_control" { type = list(string) }

variable "iam_instance_profile" {
  type        = string
  description = "Instance profile for the CloudWatch Agent, ECR pushes, and EKS access."
}
