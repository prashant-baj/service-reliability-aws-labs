# AWS Backup takes the night's recovery point of the master database (used in session 3).
resource "aws_backup_vault" "main" {
  name          = "${local.G}-refapp-vault"
  force_destroy = true
  tags          = { Component = "backup" }
}

resource "aws_backup_plan" "main" {
  name = "${local.G}-refapp-backup-plan"
  rule {
    rule_name         = "nightly"
    target_vault_name = aws_backup_vault.main.name
    schedule          = "cron(30 17 * * ? *)" # 23:00 India time
    start_window      = 60
    lifecycle { delete_after = 7 }
  }
  tags = { Component = "backup" }
}

resource "aws_iam_role" "backup" {
  name = "${local.G}-refapp-backup-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "backup.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
  tags = { Component = "backup" }
}

resource "aws_iam_role_policy_attachment" "backup" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForBackup"
}

resource "aws_iam_role_policy_attachment" "restore" {
  role       = aws_iam_role.backup.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AWSBackupServiceRolePolicyForRestores"
}

resource "aws_backup_selection" "master" {
  name         = "${local.G}-refapp-master"
  plan_id      = aws_backup_plan.main.id
  iam_role_arn = aws_iam_role.backup.arn
  resources    = [aws_db_instance.master.arn]
}
