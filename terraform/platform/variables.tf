variable "region" {
  type    = string
  default = "eu-west-3"
}

variable "name" {
  type    = string
  default = "platform-eks"
}

variable "vpc_cidr" {
  type    = string
  default = "10.0.0.0/16"
}