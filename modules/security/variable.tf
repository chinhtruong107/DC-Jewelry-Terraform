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
      alltrue([
        for cidr in var.config.github_actions_ssh_cidrs :
        can(cidrnetmask(cidr))
      ])
    )

    error_message = "security.control_node_cidr and every security.github_actions_ssh_cidrs entry must be valid CIDRs."
  }
}
