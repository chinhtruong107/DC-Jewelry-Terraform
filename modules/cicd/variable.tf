variable "region" { type = string }
variable "account_id" { type = string }

variable "repository_names" {
  type    = list(string)
  default = ["dc-jewelry-backend", "dc-jewelry-frontend"]
}

variable "images_to_keep" {
  type    = number
  default = 10
}

variable "eks_cluster_name" {
  description = "Must match cluster_name in the eks/ stack."
  type        = string
  default     = "dcjewelry-eks"
}
