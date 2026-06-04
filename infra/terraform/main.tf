data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_ami" "al2023" {
  most_recent = true
  owners      = ["amazon"]

  filter {
    name   = "name"
    values = ["al2023-ami-2023.*-x86_64"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

locals {
  az = data.aws_availability_zones.available.names[0]

  tags = {
    Project   = var.project_name
    ManagedBy = "terraform"
  }
}

resource "aws_key_pair" "deployer" {
  key_name   = "${var.project_name}-key"
  public_key = file(pathexpand(var.public_key_path))
}

resource "aws_vpc" "main" {
  cidr_block           = var.vpc_cidr
  enable_dns_support   = true
  enable_dns_hostnames = true

  tags = merge(local.tags, {
    Name = "${var.project_name}-vpc"
  })
}

resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id

  tags = merge(local.tags, {
    Name = "${var.project_name}-igw"
  })
}

resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.public_subnet_cidr
  availability_zone       = local.az
  map_public_ip_on_launch = true

  tags = merge(local.tags, {
    Name = "${var.project_name}-public"
    Tier = "public"
  })
}

resource "aws_subnet" "private" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = var.private_subnet_cidr
  availability_zone       = local.az
  map_public_ip_on_launch = false

  tags = merge(local.tags, {
    Name = "${var.project_name}-private"
    Tier = "private"
  })
}

resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-public-rt"
  })
}

resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

resource "aws_security_group" "gateway" {
  name        = "${var.project_name}-gateway-sg"
  description = "Public API gateway and NAT security group"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-gateway-sg"
  })
}

resource "aws_security_group" "private" {
  name        = "${var.project_name}-private-sg"
  description = "Private engine and worker security group"
  vpc_id      = aws_vpc.main.id

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-private-sg"
  })
}

resource "aws_security_group_rule" "gateway_http" {
  type              = "ingress"
  description       = "HTTP JSON API"
  security_group_id = aws_security_group.gateway.id
  from_port         = 80
  to_port           = 80
  protocol          = "tcp"
  cidr_blocks       = ["0.0.0.0/0"]
}

resource "aws_security_group_rule" "gateway_ssh" {
  type              = "ingress"
  description       = "SSH from operator"
  security_group_id = aws_security_group.gateway.id
  from_port         = 22
  to_port           = 22
  protocol          = "tcp"
  cidr_blocks       = [var.admin_cidr]
}

resource "aws_security_group_rule" "gateway_nat_from_private" {
  type                     = "ingress"
  description              = "NAT traffic from private VMs"
  security_group_id        = aws_security_group.gateway.id
  from_port                = 0
  to_port                  = 0
  protocol                 = "-1"
  source_security_group_id = aws_security_group.private.id
}

resource "aws_security_group_rule" "private_ssh_from_gateway" {
  type                     = "ingress"
  description              = "SSH through gateway only"
  security_group_id        = aws_security_group.private.id
  from_port                = 22
  to_port                  = 22
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.gateway.id
}

resource "aws_security_group_rule" "private_iii_rpc_self" {
  type              = "ingress"
  description       = "iii engine WebSocket RPC inside private subnet"
  security_group_id = aws_security_group.private.id
  from_port         = 49134
  to_port           = 49134
  protocol          = "tcp"
  self              = true
}

resource "aws_security_group_rule" "private_http_from_gateway" {
  type                     = "ingress"
  description              = "iii-http from API gateway only"
  security_group_id        = aws_security_group.private.id
  from_port                = 3111
  to_port                  = 3111
  protocol                 = "tcp"
  source_security_group_id = aws_security_group.gateway.id
}

resource "aws_instance" "gateway" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.gateway_instance_type
  subnet_id                   = aws_subnet.public.id
  vpc_security_group_ids      = [aws_security_group.gateway.id]
  key_name                    = aws_key_pair.deployer.key_name
  associate_public_ip_address = true
  source_dest_check           = false
  user_data_replace_on_change = true
  user_data                   = file("${path.module}/templates/gateway-user-data.sh")
  depends_on                  = [aws_route_table_association.public]

  root_block_device {
    volume_size = var.root_volume_size_gb
    volume_type = "gp3"
    encrypted   = true
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-gateway"
    Role = "api-gateway"
  })
}

resource "aws_route_table" "private" {
  vpc_id = aws_vpc.main.id

  route {
    cidr_block           = "0.0.0.0/0"
    network_interface_id = aws_instance.gateway.primary_network_interface_id
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-private-rt"
  })
}

resource "aws_route_table_association" "private" {
  subnet_id      = aws_subnet.private.id
  route_table_id = aws_route_table.private.id
}

resource "aws_instance" "engine" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.engine_instance_type
  subnet_id                   = aws_subnet.private.id
  vpc_security_group_ids      = [aws_security_group.private.id]
  key_name                    = aws_key_pair.deployer.key_name
  associate_public_ip_address = false
  user_data_replace_on_change = true
  user_data                   = file("${path.module}/templates/private-user-data.sh")
  depends_on                  = [aws_route_table_association.private]

  root_block_device {
    volume_size = var.root_volume_size_gb
    volume_type = "gp3"
    encrypted   = true
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-engine"
    Role = "iii-engine"
  })
}

resource "aws_instance" "caller" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.caller_instance_type
  subnet_id                   = aws_subnet.private.id
  vpc_security_group_ids      = [aws_security_group.private.id]
  key_name                    = aws_key_pair.deployer.key_name
  associate_public_ip_address = false
  user_data_replace_on_change = true
  user_data                   = file("${path.module}/templates/private-user-data.sh")
  depends_on                  = [aws_route_table_association.private]

  root_block_device {
    volume_size = var.root_volume_size_gb
    volume_type = "gp3"
    encrypted   = true
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-caller-worker"
    Role = "caller-worker"
  })
}

resource "aws_instance" "inference" {
  ami                         = data.aws_ami.al2023.id
  instance_type               = var.inference_instance_type
  subnet_id                   = aws_subnet.private.id
  vpc_security_group_ids      = [aws_security_group.private.id]
  key_name                    = aws_key_pair.deployer.key_name
  associate_public_ip_address = false
  user_data_replace_on_change = true
  user_data                   = file("${path.module}/templates/private-user-data.sh")
  depends_on                  = [aws_route_table_association.private]

  root_block_device {
    volume_size = var.root_volume_size_gb
    volume_type = "gp3"
    encrypted   = true
  }

  tags = merge(local.tags, {
    Name = "${var.project_name}-inference-worker"
    Role = "inference-worker"
  })
}
