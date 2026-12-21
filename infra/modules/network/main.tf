# VPC with two public and two private subnets across two AZs.
# One NAT gateway (cheaper than one per AZ; fine for learning, a single point of failure in real prod).

variable "name" { type = string }
variable "cidr" {
  type    = string
  default = "10.20.0.0/16"
}

variable "transit_gateway_id" {
  description = "Week 9: the landing zone's Transit Gateway. Set it and this VPC uses the central egress VPC instead of its own NAT gateway."
  type        = string
  default     = ""
}

variable "flow_logs_bucket_arn" {
  description = "Week 9: the organisation flow logs bucket. Empty = no flow logs."
  type        = string
  default     = ""
}

locals {
  use_tgw = var.transit_gateway_id != ""
}

data "aws_availability_zones" "available" {
  state = "available"
}

locals {
  azs = slice(data.aws_availability_zones.available.names, 0, 2)
}

resource "aws_vpc" "this" {
  cidr_block           = var.cidr
  enable_dns_hostnames = true
  enable_dns_support   = true
  tags                 = { Name = var.name }
}

resource "aws_internet_gateway" "this" {
  vpc_id = aws_vpc.this.id
  tags   = { Name = var.name }
}

resource "aws_subnet" "public" {
  count                   = 2
  vpc_id                  = aws_vpc.this.id
  cidr_block              = cidrsubnet(var.cidr, 8, count.index)
  availability_zone       = local.azs[count.index]
  map_public_ip_on_launch = false
  tags                    = { Name = "${var.name}-public-${local.azs[count.index]}" }
}

resource "aws_subnet" "private" {
  count             = 2
  vpc_id            = aws_vpc.this.id
  cidr_block        = cidrsubnet(var.cidr, 8, count.index + 10)
  availability_zone = local.azs[count.index]
  tags              = { Name = "${var.name}-private-${local.azs[count.index]}" }
}

resource "aws_eip" "nat" {
  count  = local.use_tgw ? 0 : 1
  domain = "vpc"
  tags   = { Name = "${var.name}-nat" }
}

resource "aws_nat_gateway" "this" {
  count         = local.use_tgw ? 0 : 1
  allocation_id = aws_eip.nat[0].id
  subnet_id     = aws_subnet.public[0].id
  tags          = { Name = var.name }
  depends_on    = [aws_internet_gateway.this]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.this.id
  }
  tags = { Name = "${var.name}-public" }
}

# Private subnets leave through this VPC's own NAT, or (week 9) through the
# Transit Gateway to the central egress VPC.
resource "aws_route_table" "private" {
  vpc_id = aws_vpc.this.id
  route {
    cidr_block         = "0.0.0.0/0"
    nat_gateway_id     = one(aws_nat_gateway.this[*].id) # null when using the hub
    transit_gateway_id = local.use_tgw ? var.transit_gateway_id : null
  }
  tags       = { Name = "${var.name}-private" }
  depends_on = [aws_ec2_transit_gateway_vpc_attachment.hub]
}

resource "aws_ec2_transit_gateway_vpc_attachment" "hub" {
  count                                           = local.use_tgw ? 1 : 0
  transit_gateway_id                              = var.transit_gateway_id
  vpc_id                                          = aws_vpc.this.id
  subnet_ids                                      = aws_subnet.private[*].id
  transit_gateway_default_route_table_association = false
  transit_gateway_default_route_table_propagation = false
  tags                                            = { Name = var.name }
}

resource "aws_flow_log" "this" {
  count                = var.flow_logs_bucket_arn == "" ? 0 : 1
  vpc_id               = aws_vpc.this.id
  traffic_type         = "ALL"
  log_destination_type = "s3"
  log_destination      = var.flow_logs_bucket_arn
}

resource "aws_route_table_association" "public" {
  count          = 2
  subnet_id      = aws_subnet.public[count.index].id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  count          = 2
  subnet_id      = aws_subnet.private[count.index].id
  route_table_id = aws_route_table.private.id
}

output "vpc_id" { value = aws_vpc.this.id }
output "public_subnet_ids" { value = aws_subnet.public[*].id }
output "private_subnet_ids" { value = aws_subnet.private[*].id }
output "transit_gateway_attachment_id" {
  description = "Add this to SPOKE_ATTACHMENTS in aws-landing-zone so the hub associates it."
  value       = try(aws_ec2_transit_gateway_vpc_attachment.hub[0].id, "")
}

# The NAT gateway and its IP became optional (count). These keep the existing
# ones in place instead of destroying and recreating them.
moved {
  from = aws_eip.nat
  to   = aws_eip.nat[0]
}

moved {
  from = aws_nat_gateway.this
  to   = aws_nat_gateway.this[0]
}
