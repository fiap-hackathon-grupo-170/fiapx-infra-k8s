variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "production"
}

variable "project_name" {
  description = "Project name used as prefix for resources"
  type        = string
  default     = "fiapx-hackathon-170"
}

# VPC
variable "vpc_cidr" {
  description = "CIDR block for VPC"
  type        = string
  default     = "10.0.0.0/16"
}

# EC2
variable "ec2_instance_type" {
  description = "EC2 instance type (t3.medium minimum recommended for all containers)"
  type        = string
  default     = "t3.large"
}

variable "ec2_key_name" {
  description = "SSH key pair name for EC2 instances (vockey is default for AWS Academy)"
  type        = string
  default     = "vockey"
}
