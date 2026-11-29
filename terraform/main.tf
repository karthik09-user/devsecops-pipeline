terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region for the EC2 host"
  type        = string
  default     = "ap-south-1"
}

variable "instance_type" {
  description = "EC2 instance type"
  type        = string
  default     = "t3.micro"
}

variable "allowed_ssh_cidr" {
  description = "CIDR allowed to SSH on port 22 (replace with your IP/32 before remote SSH)"
  type        = string
  default     = "127.0.0.1/32"
}

data "aws_ami" "ubuntu_2404" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_security_group" "devsecops_sg" {
  name        = "devsecops-bluegreen-sg"
  description = "Security group for DevSecOps Blue-Green EC2 host"

  ingress {
    description = "SSH access from restricted CIDR"
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = [var.allowed_ssh_cidr]
  }

  #checkov:skip=CKV_AWS_260:Public HTTP port 80 required for Nginx reverse proxy
  ingress {
    description = "HTTP access for Nginx reverse proxy"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  #checkov:skip=CKV_AWS_382:Outbound internet access required for OS updates, package installs, and registry pulls
  egress {
    description = "Allow outbound traffic for updates, registry pulls, and health checks"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name    = "devsecops-bluegreen-sg"
    Project = "secure-devsecops-pipeline"
  }
}

resource "aws_iam_role" "ec2_role" {
  name = "devsecops-bluegreen-ec2-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name    = "devsecops-bluegreen-ec2-role"
    Project = "secure-devsecops-pipeline"
  }
}

resource "aws_iam_instance_profile" "ec2_profile" {
  name = "devsecops-bluegreen-ec2-profile"
  role = aws_iam_role.ec2_role.name
}

resource "aws_instance" "app_host" {
  ami                    = data.aws_ami.ubuntu_2404.id
  instance_type          = var.instance_type
  ebs_optimized          = true
  monitoring             = true
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name
  vpc_security_group_ids = [aws_security_group.devsecops_sg.id]

  root_block_device {
    encrypted = true
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required" # Enforce IMDSv2
  }

  tags = {
    Name    = "devsecops-bluegreen-ec2"
    Project = "secure-devsecops-pipeline"
  }
}

output "ec2_public_ip" {
  description = "Public IP address of the EC2 instance"
  value       = aws_instance.app_host.public_ip
}