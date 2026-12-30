# Report bucket: finished month-end reports and nightly backup exports.
resource "aws_s3_bucket" "reports" {
  bucket        = "${local.g}-refapp-reports-${local.account}"
  force_destroy = true
  tags          = { Component = "report-bucket" }
}

resource "aws_s3_bucket_public_access_block" "reports" {
  bucket                  = aws_s3_bucket.reports.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "reports" {
  bucket = aws_s3_bucket.reports.id
  rule {
    apply_server_side_encryption_by_default { sse_algorithm = "AES256" }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "reports" {
  bucket = aws_s3_bucket.reports.id
  rule {
    id     = "expire-backup-exports"
    status = "Enabled"
    filter { prefix = "backups/" }
    expiration { days = 3 }
  }
}

# Artifacts bucket: the app code the servers download at start-up.
resource "aws_s3_bucket" "artifacts" {
  bucket        = "${local.g}-refapp-artifacts-${local.account}"
  force_destroy = true
  tags          = { Component = "artifacts" }
}

resource "aws_s3_bucket_public_access_block" "artifacts" {
  bucket                  = aws_s3_bucket.artifacts.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

locals {
  app_files = fileset("${path.module}/../app", "**")
  app_hash  = sha1(join("", [for f in sort(local.app_files) : filesha1("${path.module}/../app/${f}")]))
}

resource "aws_s3_object" "app" {
  for_each = local.app_files
  bucket   = aws_s3_bucket.artifacts.id
  key      = "app/${each.value}"
  source   = "${path.module}/../app/${each.value}"
  etag     = filemd5("${path.module}/../app/${each.value}")
}
