# One-time state migration for ingress rules that predate
# aws_vpc_security_group_ingress_rule. These imports adopt the existing AWS
# permissions instead of attempting to create duplicate permissions.
#
# Remove these blocks after a successful apply if this configuration is reused
# against a different AWS environment.

