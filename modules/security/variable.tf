variable "vpc_id" {
  type        = string
  description = "The VPC ID"
  nullable    = false

}

variable "config" {
  description = "Security group configuration."
  type = object({
    control_node_cidr        = string
    github_actions_ssh_cidrs = optional(list(string), [])
  })

  validation {
    condition = (
      can(cidrnetmask(var.config.control_node_cidr)) &&
      var.config.control_node_cidr != "0.0.0.0/0" &&
      alltrue([
        for cidr in var.config.github_actions_ssh_cidrs :
        can(cidrnetmask(cidr)) && cidr != "0.0.0.0/0"
      ])
    )
    error_message = "config.control_node_cidr and every config.github_actions_ssh_cidrs entry must be valid IPv4 CIDRs and must not be 0.0.0.0/0."
  }
}
