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

variable "ami_id" {
  description = "Ubuntu 24.04 AMI ID"
  type        = string
}

variable "security_group_id" {
  description = "Existing EC2 Security Group ID in target region"
  type        = string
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
  ami                    = var.ami_id
  instance_type          = var.instance_type
  ebs_optimized          = true
  monitoring             = true
  iam_instance_profile   = aws_iam_instance_profile.ec2_profile.name
  vpc_security_group_ids = [var.security_group_id]
  key_name = "ec2pair"
  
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