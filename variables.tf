variable "aws_region" {
  description = "The AWS region to deploy resources"
  type        = string
  default     = "us-east-1"
}

variable "name_prefix" {
    description = "Name to prefix to created resources. "
    type        = string
    default     = "tofu"
}