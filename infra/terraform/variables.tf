variable "aws_region" {
  description = "AWS region to deploy into."
  type        = string
  default     = "us-east-1"
}

variable "project_name" {
  description = "Name prefix used for AWS resources."
  type        = string
  default     = "alchemyst-devops"
}

variable "admin_cidr" {
  description = "CIDR allowed to SSH into the gateway. Use your public IP with /32."
  type        = string
  default     = "0.0.0.0/0"
}

variable "public_key_path" {
  description = "Path to the SSH public key imported into AWS."
  type        = string
  default     = "~/.ssh/id_rsa.pub"
}

variable "vpc_cidr" {
  description = "CIDR block for the VPC."
  type        = string
  default     = "10.42.0.0/16"
}

variable "public_subnet_cidr" {
  description = "CIDR block for the public gateway subnet."
  type        = string
  default     = "10.42.1.0/24"
}

variable "private_subnet_cidr" {
  description = "CIDR block for private engine and worker VMs."
  type        = string
  default     = "10.42.10.0/24"
}

variable "gateway_instance_type" {
  description = "Instance type for the public API gateway and NAT instance."
  type        = string
  default     = "t3.micro"
}

variable "engine_instance_type" {
  description = "Instance type for the private iii engine VM."
  type        = string
  default     = "t3.micro"
}

variable "caller_instance_type" {
  description = "Instance type for the private TypeScript caller worker VM."
  type        = string
  default     = "t3.micro"
}

variable "inference_instance_type" {
  description = "Instance type for the private Python inference worker VM."
  type        = string
  default     = "t3.large"
}

variable "root_volume_size_gb" {
  description = "Root EBS volume size for every VM."
  type        = number
  default     = 30
}
