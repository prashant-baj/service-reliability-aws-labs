# Log groups the CloudWatch agent writes to.
resource "aws_cloudwatch_log_group" "logs" {
  for_each          = toset(["app", "report-job", "backup", "loadgen"])
  name              = "/refapp/${local.G}/${each.value}"
  retention_in_days = var.log_retention_days
  tags              = { Component = each.value == "app" ? "app-servers" : "worker" }
}

# ---------- lab switches (Systems Manager parameters) ----------
# Participants change these in the console. Terraform creates them once and then leaves the value alone.
resource "aws_ssm_parameter" "switch" {
  for_each = { "month-end" = "off", "incident" = "off", "load" = "normal" }
  name     = "/refapp/${local.G}/${each.key}"
  type     = "String"
  value    = each.value
  lifecycle { ignore_changes = [value] }
  tags = { Component = "switches" }
}

# The backup window IS managed by Terraform, so a runbook that changes it shows up as drift (session 5).
resource "aws_ssm_parameter" "backup_window" {
  name  = "/refapp/${local.G}/backup-window"
  type  = "String"
  value = var.backup_window
  tags  = { Component = "switches" }
}

# Where the report job reads from (master or replica).
resource "aws_ssm_parameter" "report_host" {
  name  = "/refapp/${local.G}/report-db-host"
  type  = "String"
  value = local.report_host
  tags  = { Component = "switches" }
}
