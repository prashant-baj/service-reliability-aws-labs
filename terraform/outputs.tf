output "app_url" {
  description = "Open this in a browser."
  value       = "http://${aws_lb.app.dns_name}"
}

output "master_endpoint" { value = aws_db_instance.master.address }
output "replica_endpoint" { value = local.replica_host == "" ? "not created yet (session 2)" : local.replica_host }
output "report_reads_from" { value = local.report_host }
output "reports_bucket" { value = aws_s3_bucket.reports.id }
output "switches" { value = [for p in aws_ssm_parameter.switch : p.name] }
