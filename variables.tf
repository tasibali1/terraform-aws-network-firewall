variable "region" {
  description = "Region to deploy the inspection VPC and firewall into."
  type        = string
  default     = "eu-west-1"
}

variable "name" {
  description = "Prefix used for naming resources."
  type        = string
  default     = "inspection"
}

variable "vpc_cidr" {
  description = "CIDR for the inspection VPC."
  type        = string
  default     = "10.90.0.0/16"
}

variable "azs" {
  description = "Availability zones to spread firewall and public subnets across. Exactly 2 expected."
  type        = list(string)
  default     = ["eu-west-1a", "eu-west-1b"]
}

variable "firewall_subnet_cidrs" {
  description = "CIDRs for the AWS Network Firewall subnets, one per AZ."
  type        = list(string)
  default     = ["10.90.0.0/24", "10.90.1.0/24"]
}

variable "public_subnet_cidrs" {
  description = "CIDRs for the public (NAT/IGW-facing) subnets, one per AZ."
  type        = list(string)
  default     = ["10.90.10.0/24", "10.90.11.0/24"]
}

variable "blocked_tlds" {
  description = "TLDs to drop outbound traffic to in the stateful rule group. Documentation only — actual rules live in rules/egress.rules."
  type        = list(string)
  default     = [".xyz", ".top"]
}

variable "log_retention_days" {
  description = "CloudWatch Logs retention for firewall alert and flow logs."
  type        = number
  default     = 90
}
