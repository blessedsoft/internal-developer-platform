variable "aws_region" {
  type    = string
  default = "eu-west-1"
}
variable "project" {
  type    = string
  default = "internal-platform"
}
variable "environment" {
  type = string
  validation {
    condition     = contains(["dev", "production"], var.environment)
    error_message = "environment must be dev or production"
  }
}
variable "cluster_version" {
  type    = string
  default = "1.29"
}
variable "vpc_cidr" {
  type    = string
  default = "10.20.0.0/16"
}
variable "cluster_endpoint_public_access" {
  type    = bool
  default = false
}
variable "cluster_endpoint_public_access_cidrs" {
  type    = list(string)
  default = []
}
