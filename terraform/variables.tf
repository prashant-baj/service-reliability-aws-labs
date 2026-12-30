variable "group" {
  description = "Your group, for example G1. Set it in terraform.tfvars."
  type        = string
  validation {
    condition     = can(regex("^[Gg][0-9]$", var.group))
    error_message = "Use G1 to G9."
  }
}

variable "region" {
  description = "AWS region. Labs run in Asia Pacific (Mumbai)."
  type        = string
  default     = "ap-south-1"
}

variable "app_instance_type" {
  description = "Size of the app servers and the worker."
  type        = string
  default     = "t3.small"
}

variable "db_instance_class" {
  description = "Size of the master database (and the replica, when added)."
  type        = string
  default     = "db.t4g.micro"
}

variable "report_source" {
  description = "Where the month-end report reads from: master or replica (session 2)."
  type        = string
  default     = "master"
  validation {
    condition     = contains(["master", "replica"], var.report_source)
    error_message = "Use master or replica."
  }
}

variable "log_retention_days" {
  description = "How long app logs are kept (session 2 looks at the cost of this)."
  type        = number
  default     = 7
}

variable "backup_window" {
  description = "When the nightly backup export starts, local time. 23:00 clashes with month-end reports."
  type        = string
  default     = "23:00"
}
