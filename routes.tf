# The firewall's VPC endpoints are created by AWS once the firewall attaches to the subnets we
# gave it in firewall.tf — we don't create those endpoints ourselves, we just read the endpoint
# ID back out of firewall_status and point routes at it. sync_states is a set keyed by AZ, so
# turn it into a map we can index with each.key from the public/firewall subnet for_each.
locals {
  firewall_endpoint_by_az = {
    for state in aws_networkfirewall_firewall.firewall.firewall_status[0].sync_states :
    state.availability_zone => state.attachment[0].endpoint_id
  }
}

# Public subnet route tables send everything through the firewall endpoint in the same AZ
# instead of straight to the NAT gateway, so return traffic gets inspected too.
resource "aws_route" "public_to_firewall" {
  for_each = local.az_index

  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  vpc_endpoint_id        = local.firewall_endpoint_by_az[each.key]

  depends_on = [aws_route.public_igw]
}

# Firewall subnets route non-local traffic to the IGW directly (this is the return path after
# inspection — traffic already passed through the firewall endpoint on the way in).
resource "aws_route_table" "firewall" {
  for_each = local.az_index

  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "${var.name}-firewall-rt-${each.key}"
  }
}

resource "aws_route" "firewall_to_igw" {
  for_each = local.az_index

  route_table_id         = aws_route_table.firewall[each.key].id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "firewall" {
  for_each = local.az_index

  subnet_id      = aws_subnet.firewall[each.key].id
  route_table_id = aws_route_table.firewall[each.key].id
}

# IGW ingress routing: traffic arriving from the internet destined for the public subnets must
# be sent to the firewall endpoint first. Without this, return traffic from NAT would bypass
# inspection on the way back in.
resource "aws_route_table" "igw_ingress" {
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "${var.name}-igw-ingress-rt"
  }
}

resource "aws_route" "igw_ingress_to_firewall" {
  for_each = local.az_index

  route_table_id         = aws_route_table.igw_ingress.id
  destination_cidr_block = var.public_subnet_cidrs[each.value]
  vpc_endpoint_id        = local.firewall_endpoint_by_az[each.key]
}

resource "aws_route_table_association" "igw_ingress" {
  gateway_id     = aws_internet_gateway.this.id
  route_table_id = aws_route_table.igw_ingress.id
}
