data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

locals {
  common_env = {
    group     = local.G
    region    = var.region
    artifacts = aws_s3_bucket.artifacts.id
    reports   = aws_s3_bucket.reports.id
    db_host   = aws_db_instance.master.address
    db_secret = aws_db_instance.master.master_user_secret[0].secret_arn
    app_hash  = local.app_hash
    alb_dns   = aws_lb.app.dns_name
  }
}

# ---------- app servers: 2 instances, one per AZ, behind the load balancer ----------
resource "aws_launch_template" "app" {
  name_prefix   = "${local.G}-refapp-app-"
  image_id      = data.aws_ssm_parameter.al2023.value
  instance_type = var.app_instance_type
  iam_instance_profile { arn = aws_iam_instance_profile.server.arn }
  vpc_security_group_ids = [aws_security_group.app.id]
  metadata_options {
    http_tokens = "required"
  }
  user_data = base64encode(templatefile("${path.module}/templates/userdata.sh.tftpl", merge(local.common_env, { role = "web" })))
  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${local.G}-refapp-app", Group = var.group, Component = "app-servers", Session = "S00", Project = "refapp" }
  }
}

resource "aws_autoscaling_group" "app" {
  name                      = "${local.G}-refapp-app-asg"
  min_size                  = 0
  max_size                  = 4
  desired_capacity          = 2
  vpc_zone_identifier       = [for s in aws_subnet.private : s.id]
  target_group_arns         = [aws_lb_target_group.app.arn]
  health_check_type         = "ELB"
  health_check_grace_period = 300
  launch_template {
    id      = aws_launch_template.app.id
    version = aws_launch_template.app.latest_version
  }
  instance_refresh {
    strategy = "Rolling"
    preferences { min_healthy_percentage = 50 }
  }
  lifecycle { ignore_changes = [desired_capacity] } # the lab team scales to 0 between sessions
  tag {
    key                 = "Component"
    value               = "app-servers"
    propagate_at_launch = true
  }
  depends_on = [aws_s3_object.app, aws_ssm_parameter.switch]
}

# ---------- worker: report job, backup export, load generator, data seeding ----------
resource "aws_instance" "worker" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.app_instance_type
  subnet_id              = aws_subnet.private["a"].id
  vpc_security_group_ids = [aws_security_group.worker.id]
  iam_instance_profile   = aws_iam_instance_profile.server.name
  metadata_options { http_tokens = "required" }
  user_data                   = templatefile("${path.module}/templates/userdata.sh.tftpl", merge(local.common_env, { role = "worker" }))
  user_data_replace_on_change = true
  tags                        = { Name = "${local.G}-refapp-worker", Component = "worker" }
  depends_on                  = [aws_s3_object.app, aws_ssm_parameter.switch, aws_ssm_parameter.report_host]
}
