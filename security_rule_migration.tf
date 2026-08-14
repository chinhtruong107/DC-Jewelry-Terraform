# One-time state migration for ingress rules that predate
# aws_vpc_security_group_ingress_rule. These imports adopt the existing AWS
# permissions instead of attempting to create duplicate permissions.
#
# Remove these blocks after a successful apply if this configuration is reused
# against a different AWS environment.
import {
  to = module.security.aws_vpc_security_group_ingress_rule.public_http_from_internet
  id = "sgr-01b3ba0d57270a7b4"
}

import {
  to = module.security.aws_vpc_security_group_ingress_rule.public_https_from_internet
  id = "sgr-0363a8b27fd332094"
}

import {
  to = module.security.aws_vpc_security_group_ingress_rule.public_ssh_from_control_node
  id = "sgr-07a754994114478d8"
}

import {
  to = module.security.aws_vpc_security_group_ingress_rule.private_ssh_from_control_node
  id = "sgr-0b802d926b18bd5c0"
}

import {
  to = module.security.aws_vpc_security_group_ingress_rule.private_k3s_worker_self
  id = "sgr-0abbba9c5d6187975"
}
