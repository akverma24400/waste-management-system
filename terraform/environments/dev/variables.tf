
variable "aws_region" {
  description = "AWS deployment region"
  type        = string
  default     = "us-west-2"
}

variable "environment" {
  description = "Deployment environment"
  type        = string
  default     = "dev"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "ecotrack-eks"
}

variable "kubernetes_version" {
  description = "EKS Kubernetes version"
  type        = string
  default     = "1.35"
}

variable "vpc_cidr" {
  description = "VPC CIDR range"
  type        = string
  default     = "10.40.0.0/16"
}

variable "cluster_endpoint_public_access_cidrs" {
  description = "Trusted public IP CIDRs for EKS API access"
  type        = list(string)
}

variable "instance_type" {
  description = "Worker node EC2 instance type"
  type        = string
  default     = "t3.medium"
}

variable "desired_nodes" {
  description = "Desired worker nodes"
  type        = number
  default     = 1
}

variable "min_nodes" {
  description = "Minimum worker nodes"
  type        = number
  default     = 1
}

variable "max_nodes" {
  description = "Maximum worker nodes"
  type        = number
  default     = 2
}
