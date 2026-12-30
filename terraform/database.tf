# Master database: the system of record. Multi-AZ: primary in AZ-a, standby in AZ-b.
resource "aws_db_subnet_group" "main" {
  name       = "${local.g}-refapp-db"
  subnet_ids = [for s in aws_subnet.private : s.id]
  tags       = { Component = "master-db" }
}

resource "aws_db_parameter_group" "main" {
  name   = "${local.g}-refapp-pg16"
  family = "postgres16"
  parameter {
    name  = "log_min_duration_statement"
    value = "2000" # log queries slower than 2 seconds
  }
  tags = { Component = "master-db" }
}

resource "aws_db_instance" "master" {
  identifier                      = "${local.g}-refapp-master"
  engine                          = "postgres"
  engine_version                  = "16"
  instance_class                  = var.db_instance_class
  allocated_storage               = 20
  storage_type                    = "gp3"
  storage_encrypted               = true
  db_name                         = "refapp"
  username                        = "refapp"
  manage_master_user_password     = true
  multi_az                        = true
  availability_zone               = null
  db_subnet_group_name            = aws_db_subnet_group.main.name
  vpc_security_group_ids          = [aws_security_group.db.id]
  parameter_group_name            = aws_db_parameter_group.main.name
  backup_retention_period         = 1 # needed for a read replica; AWS Backup keeps the recovery points
  performance_insights_enabled    = true
  enabled_cloudwatch_logs_exports = ["postgresql"]
  skip_final_snapshot             = true
  deletion_protection             = false
  apply_immediately               = true
  tags                            = { Component = "master-db" }
}

# ------------------------------------------------------------------
# READ REPLICA (session 2)
# Today count = 0, so no replica exists. In session 2 you change 0 to 1,
# check the instance size and zone, run terraform plan, then apply.
# ------------------------------------------------------------------
resource "aws_db_instance" "replica" {
  count                        = 0 # session 2: change to 1
  identifier                   = "${local.g}-refapp-replica"
  replicate_source_db          = aws_db_instance.master.identifier
  instance_class               = var.db_instance_class
  availability_zone            = local.az_b
  vpc_security_group_ids       = [aws_security_group.db.id]
  parameter_group_name         = aws_db_parameter_group.main.name
  performance_insights_enabled = true
  skip_final_snapshot          = true
  apply_immediately            = true
  tags                         = { Component = "read-replica", Session = "S02" }
}

locals {
  replica_host = try(aws_db_instance.replica[0].address, "")
  report_host  = var.report_source == "replica" && local.replica_host != "" ? local.replica_host : aws_db_instance.master.address
}
