variable "config" {
  description = "K3s and Control Node EC2 configuration. K3s software is installed after provisioning, not by Terraform."
  type = object({
    key_name     = string
    keypair_path = string
    k3s_server   = object({ image_id = string, instance_type = string, volume_size = number })
    k3s_worker   = object({ image_id = string, instance_type = string, volume_size = number, count = number })
    control_node = object({ image_id = string, instance_type = string, volume_size = number })
  })
}

variable "subnet_id_k3s_server" { type = string }
variable "subnet_id_k3s_worker" { type = string }
variable "subnet_id_control" { type = string }
variable "security_group_server" { type = list(string) }
variable "security_group_worker" { type = list(string) }
variable "security_group_control" { type = list(string) }

variable "iam_instance_profile" {
  type        = string
  description = "Instance profile that permits the CloudWatch Agent to publish metrics and logs."
}
