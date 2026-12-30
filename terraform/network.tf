# Two Availability Zones. Only the load balancer is in the public subnets.
resource "aws_vpc" "main" {
  cidr_block           = "10.20.0.0/16"
  enable_dns_hostnames = true
  tags                 = { Name = "${local.G}-refapp-vpc", Component = "network" }
}

resource "aws_internet_gateway" "igw" {
  vpc_id = aws_vpc.main.id
  tags   = { Name = "${local.G}-refapp-igw", Component = "network" }
}

resource "aws_subnet" "public" {
  for_each                = { a = ["10.20.0.0/24", local.az_a], b = ["10.20.1.0/24", local.az_b] }
  vpc_id                  = aws_vpc.main.id
  cidr_block              = each.value[0]
  availability_zone       = each.value[1]
  map_public_ip_on_launch = false
  tags                    = { Name = "${local.G}-refapp-public-${each.key}", Component = "network" }
}

resource "aws_subnet" "private" {
  for_each          = { a = ["10.20.10.0/24", local.az_a], b = ["10.20.11.0/24", local.az_b] }
  vpc_id            = aws_vpc.main.id
  cidr_block        = each.value[0]
  availability_zone = each.value[1]
  tags              = { Name = "${local.G}-refapp-private-${each.key}", Component = "network" }
}

# One NAT gateway (in AZ-a) lets the servers install packages. One NAT keeps cost down;
# in production you would have one per AZ.
resource "aws_eip" "nat" {
  domain = "vpc"
  tags   = { Name = "${local.G}-refapp-nat", Component = "network" }
}

resource "aws_nat_gateway" "nat" {
  allocation_id = aws_eip.nat.id
  subnet_id     = aws_subnet.public["a"].id
  tags          = { Name = "${local.G}-refapp-nat", Component = "network" }
  depends_on    = [aws_internet_gateway.igw]
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.igw.id
  }
  tags = { Name = "${local.G}-refapp-public", Component = "network" }
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id
  route {
    cidr_block     = "0.0.0.0/0"
    nat_gateway_id = aws_nat_gateway.nat.id
  }
  tags = { Name = "${local.G}-refapp-private", Component = "network" }
}

resource "aws_route_table_association" "public" {
  for_each       = aws_subnet.public
  subnet_id      = each.value.id
  route_table_id = aws_route_table.public.id
}

resource "aws_route_table_association" "private" {
  for_each       = aws_subnet.private
  subnet_id      = each.value.id
  route_table_id = aws_route_table.private.id
}

# S3 traffic stays inside AWS (no NAT charge for app code, reports and backups).
resource "aws_vpc_endpoint" "s3" {
  vpc_id            = aws_vpc.main.id
  service_name      = "com.amazonaws.${var.region}.s3"
  vpc_endpoint_type = "Gateway"
  route_table_ids   = [aws_route_table.private.id]
  tags              = { Name = "${local.G}-refapp-s3-endpoint", Component = "network" }
}

# ---------- security groups ----------
resource "aws_security_group" "alb" {
  name        = "${local.G}-refapp-alb"
  description = "Internet to load balancer, HTTP only"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Component = "network" }
}

resource "aws_security_group" "app" {
  name        = "${local.G}-refapp-app"
  description = "Load balancer to app servers"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port       = 8080
    to_port         = 8080
    protocol        = "tcp"
    security_groups = [aws_security_group.alb.id]
  }
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Component = "network" }
}

resource "aws_security_group" "worker" {
  name        = "${local.G}-refapp-worker"
  description = "Report job, backup export and load generator; no inbound"
  vpc_id      = aws_vpc.main.id
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  tags = { Component = "network" }
}

resource "aws_security_group" "db" {
  name        = "${local.G}-refapp-db"
  description = "App servers and worker to the database"
  vpc_id      = aws_vpc.main.id
  ingress {
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app.id, aws_security_group.worker.id]
  }
  tags = { Component = "network" }
}
