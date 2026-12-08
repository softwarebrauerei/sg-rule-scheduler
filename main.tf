locals {
  name = "sg-schedule-${var.security_group_id}"

  actions = {
    close = { api = "revokeSecurityGroupIngress", schedule = var.close_schedule }
    open  = { api = "authorizeSecurityGroupIngress", schedule = var.open_schedule }
  }

  # One schedule per action and port. A single EC2 call covering several ports is
  # all-or-nothing, so one rule being out of sync would block the others.
  schedules = merge([
    for action, cfg in local.actions : {
      for port in var.ports : "${action}-${port}" => merge(cfg, { port = port })
    }
  ]...)
}

data "aws_security_group" "this" {
  id = var.security_group_id
}

resource "aws_iam_role" "this" {
  name = local.name

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "scheduler.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy" "this" {
  name = "manage-ingress"
  role = aws_iam_role.this.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["ec2:AuthorizeSecurityGroupIngress", "ec2:RevokeSecurityGroupIngress"]
      Resource = data.aws_security_group.this.arn
    }]
  })
}

# EventBridge Scheduler calls the EC2 API directly (universal target), no Lambda needed.
resource "aws_scheduler_schedule" "this" {
  for_each = local.schedules

  name                         = "${local.name}-${each.key}"
  schedule_expression          = each.value.schedule
  schedule_expression_timezone = var.timezone

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = "arn:aws:scheduler:::aws-sdk:ec2:${each.value.api}"
    role_arn = aws_iam_role.this.arn

    input = jsonencode({
      GroupId = var.security_group_id
      IpPermissions = [merge(
        {
          IpProtocol = "tcp"
          FromPort   = each.value.port
          ToPort     = each.value.port
        },
        length(var.cidr_blocks) > 0 ? { IpRanges = [for c in var.cidr_blocks : { CidrIp = c }] } : {},
        length(var.ipv6_cidr_blocks) > 0 ? { Ipv6Ranges = [for c in var.ipv6_cidr_blocks : { CidrIpv6 = c }] } : {},
      )]
    })

    # The default retries for up to 24h. A late "close" could then land after the
    # morning "open" (or the other way round), so give up after an hour.
    retry_policy {
      maximum_event_age_in_seconds = 3600
      maximum_retry_attempts       = 5
    }
  }
}
