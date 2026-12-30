# One role for the app servers and the worker.
resource "aws_iam_role" "server" {
  name = "${local.G}-refapp-server-role"
  assume_role_policy = jsonencode({
    Version   = "2012-10-17"
    Statement = [{ Effect = "Allow", Principal = { Service = "ec2.amazonaws.com" }, Action = "sts:AssumeRole" }]
  })
  tags = { Component = "app-servers" }
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.server.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy_attachment" "cwagent" {
  role       = aws_iam_role.server.name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchAgentServerPolicy"
}

resource "aws_iam_role_policy_attachment" "xray" {
  role       = aws_iam_role.server.name
  policy_arn = "arn:aws:iam::aws:policy/AWSXrayWriteOnlyAccess"
}

resource "aws_iam_role_policy" "server" {
  name = "refapp-server"
  role = aws_iam_role.server.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      { Effect = "Allow", Action = ["s3:GetObject", "s3:ListBucket"],
      Resource = [aws_s3_bucket.artifacts.arn, "${aws_s3_bucket.artifacts.arn}/*"] },
      { Effect = "Allow", Action = ["s3:PutObject", "s3:GetObject", "s3:ListBucket"],
      Resource = [aws_s3_bucket.reports.arn, "${aws_s3_bucket.reports.arn}/*"] },
      { Effect = "Allow", Action = ["secretsmanager:GetSecretValue"],
      Resource = [aws_db_instance.master.master_user_secret[0].secret_arn] },
      { Effect = "Allow", Action = ["ssm:GetParameter", "ssm:GetParameters"],
      Resource = ["arn:aws:ssm:${var.region}:${local.account}:parameter/refapp/${local.G}/*"] },
      { Effect = "Allow", Action = ["cloudwatch:PutMetricData"], Resource = "*",
      Condition = { StringEquals = { "cloudwatch:namespace" = "RefApp" } } }
    ]
  })
}

resource "aws_iam_instance_profile" "server" {
  name = "${local.G}-refapp-server"
  role = aws_iam_role.server.name
}
