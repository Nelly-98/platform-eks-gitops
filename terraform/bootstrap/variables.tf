variable "region" {
  type    = string
  default = "eu-west-3"
}

variable "budget_limit_usd" {
  type    = number
  default = 20
}

variable "alert_email" {
  type      = string
  sensitive = true
}