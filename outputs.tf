output "firewall_arn" {
  description = "ARN of the Network Firewall."
  value       = aws_networkfirewall_firewall.firewall.arn
}

output "firewall_policy_arn" {
  description = "ARN of the firewall policy attached to the firewall."
  value       = aws_networkfirewall_firewall_policy.this.arn
}

output "firewall_endpoint_by_az" {
  description = "Map of AZ to the VPC endpoint ID AWS created for the firewall in that AZ. Useful for wiring up routing in other VPCs (spoke VPCs peered/attached via TGW)."
  value       = local.firewall_endpoint_by_az
}

output "vpc_id" {
  description = "ID of the inspection VPC."
  value       = aws_vpc.inspection.id
}

output "public_subnet_ids" {
  description = "IDs of the public subnets, keyed by AZ."
  value       = { for az, subnet in aws_subnet.public : az => subnet.id }
}

output "firewall_subnet_ids" {
  description = "IDs of the firewall subnets, keyed by AZ."
  value       = { for az, subnet in aws_subnet.firewall : az => subnet.id }
}
