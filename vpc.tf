resource "aws_vpc" "inspection" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = {
    Name = "${var.name}-vpc"
  }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "${var.name}-igw"
  }
}

resource "aws_subnet" "firewall" {
  for_each = local.az_index

  vpc_id            = aws_vpc.inspection.id
  cidr_block        = var.firewall_subnet_cidrs[each.value]
  availability_zone = each.key

  tags = {
    Name = "${var.name}-firewall-${each.key}"
  }
}

resource "aws_subnet" "public" {
  for_each = local.az_index

  vpc_id                  = aws_vpc.inspection.id
  cidr_block              = var.public_subnet_cidrs[each.value]
  availability_zone       = each.key
  map_public_ip_on_launch = true

  tags = {
    Name = "${var.name}-public-${each.key}"
  }
}

locals {
  # {"eu-west-1a" = 0, "eu-west-1b" = 1} — lets us index the parallel CIDR lists by AZ.
  az_index = { for idx, az in var.azs : az => idx }
}

resource "aws_eip" "nat" {
  for_each = local.az_index

  domain = "vpc"

  tags = {
    Name = "${var.name}-nat-${each.key}"
  }
}

resource "aws_nat_gateway" "this" {
  for_each = local.az_index

  allocation_id = aws_eip.nat[each.key].id
  subnet_id     = aws_subnet.public[each.key].id

  tags = {
    Name = "${var.name}-nat-${each.key}"
  }

  depends_on = [aws_internet_gateway.this]
}

# Public subnets route straight out the IGW. Firewall subnet routing (the part that matters,
# sending traffic through the firewall endpoints) lives in routes.tf.
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.inspection.id

  tags = {
    Name = "${var.name}-public-rt"
  }
}

resource "aws_route" "public_igw" {
  route_table_id         = aws_route_table.public.id
  destination_cidr_block = "0.0.0.0/0"
  gateway_id             = aws_internet_gateway.this.id
}

resource "aws_route_table_association" "public" {
  for_each = local.az_index

  subnet_id      = aws_subnet.public[each.key].id
  route_table_id = aws_route_table.public.id
}
