variable "region" {
  type    = string
  default = "ap-southeast-1"
}

variable "aws_account_id" {
  description = "The only AWS account this stack may be applied to."
  type        = string
}

variable "cluster_name" {
  description = "Must match eks_cluster_name in modules/cicd."
  type        = string
  default     = "dcjewelry-eks"
}

variable "kubernetes_version" {
  type    = string
  default = "1.36"
}

variable "node_group" {
  description = "Managed node group. t3.small allows only 11 Pods per node."
  type = object({
    instance_type = string
    disk_size     = number
    min_size      = number
    desired_size  = number
    max_size      = number
  })
  default = {
    instance_type = "t3.medium"
    disk_size     = 30
    min_size      = 2
    desired_size  = 2
    max_size      = 3
  }
}

variable "ingress_node_ports" {
  description = "Fixed NodePorts the Traefik Service must use."
  type        = map(number)
  default = {
    http  = 30080
    https = 30443
  }
}
