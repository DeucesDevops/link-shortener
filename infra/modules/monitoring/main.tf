# Dashboard, alarms and Slack alerts for the link shortener.

variable "name" { type = string }
variable "alb_arn_suffix" { type = string }
variable "target_group_arn_suffix" { type = string }
variable "cluster_name" { type = string }
variable "service_name" { type = string }
variable "db_identifier" { type = string }
variable "log_group_name" { type = string }

variable "alert_email" {
  description = "Optional email for alarms."
  type        = string
  default     = ""
}

variable "slack_team_id" {
  description = "Slack workspace ID. Authorise AWS Chatbot with Slack once in the console first."
  type        = string
  default     = ""
}

variable "slack_channel_id" {
  type    = string
  default = ""
}

data "aws_region" "current" {}

resource "aws_sns_topic" "alerts" {
  name = "${var.name}-alerts"
}

resource "aws_sns_topic_subscription" "email" {
  count     = var.alert_email == "" ? 0 : 1
  topic_arn = aws_sns_topic.alerts.arn
  protocol  = "email"
  endpoint  = var.alert_email
}

# ---------- Slack through AWS Chatbot (optional)
data "aws_iam_policy_document" "chatbot_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["chatbot.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "chatbot" {
  count              = var.slack_team_id == "" ? 0 : 1
  name               = "${var.name}-chatbot"
  assume_role_policy = data.aws_iam_policy_document.chatbot_assume.json
}

resource "aws_iam_role_policy_attachment" "chatbot" {
  count      = var.slack_team_id == "" ? 0 : 1
  role       = aws_iam_role.chatbot[0].name
  policy_arn = "arn:aws:iam::aws:policy/CloudWatchReadOnlyAccess"
}

resource "aws_chatbot_slack_channel_configuration" "alerts" {
  count              = var.slack_team_id == "" ? 0 : 1
  configuration_name = "${var.name}-alerts"
  iam_role_arn       = aws_iam_role.chatbot[0].arn
  slack_team_id      = var.slack_team_id
  slack_channel_id   = var.slack_channel_id
  sns_topic_arns     = [aws_sns_topic.alerts.arn]
}

# ---------- errors in the app's JSON logs become a metric
resource "aws_cloudwatch_log_metric_filter" "errors" {
  name           = "${var.name}-errors"
  log_group_name = var.log_group_name
  pattern        = "{ $.level = \"ERROR\" }"

  metric_transformation {
    name      = "AppErrors"
    namespace = "LinkShortener"
    value     = "1"
  }
}

# ---------- alarms
locals {
  alb_dims = tomap({ LoadBalancer = var.alb_arn_suffix })
  tg_dims  = tomap({ LoadBalancer = var.alb_arn_suffix, TargetGroup = var.target_group_arn_suffix })
  ecs_dims = tomap({ ClusterName = var.cluster_name, ServiceName = var.service_name })
  rds_dims = tomap({ DBInstanceIdentifier = var.db_identifier })

  alarms = {
    "5xx-errors" = {
      namespace = "AWS/ApplicationELB", metric = "HTTPCode_Target_5XX_Count", stat = "Sum",
      threshold = 5, dims = local.alb_dims, text = "More than 5 server errors in 5 minutes"
    }
    "unhealthy-targets" = {
      namespace = "AWS/ApplicationELB", metric = "UnHealthyHostCount", stat = "Maximum",
      threshold = 0, dims = local.tg_dims, text = "At least one task is failing its health check"
    }
    "slow-responses" = {
      namespace = "AWS/ApplicationELB", metric = "TargetResponseTime", stat = "p95",
      threshold = 1, dims = local.alb_dims, text = "p95 response time over 1 second"
    }
    "ecs-cpu-high" = {
      namespace = "AWS/ECS", metric = "CPUUtilization", stat = "Average",
      threshold = 85, dims = local.ecs_dims, text = "App CPU over 85%"
    }
    "rds-cpu-high" = {
      namespace = "AWS/RDS", metric = "CPUUtilization", stat = "Average",
      threshold = 80, dims = local.rds_dims, text = "Database CPU over 80%"
    }
    "app-errors" = {
      namespace = "LinkShortener", metric = "AppErrors", stat = "Sum",
      threshold = 0, dims = tomap({}), text = "The app logged errors"
    }
  }
}

resource "aws_cloudwatch_metric_alarm" "this" {
  for_each            = local.alarms
  alarm_name          = "${var.name}-${each.key}"
  alarm_description   = "${each.value.text}. Runbook: docs/runbook.md#${each.key}"
  namespace           = each.value.namespace
  metric_name         = each.value.metric
  dimensions          = each.value.dims
  statistic           = each.value.stat == "p95" ? null : each.value.stat
  extended_statistic  = each.value.stat == "p95" ? "p95" : null
  period              = 300
  evaluation_periods  = 1
  threshold           = each.value.threshold
  comparison_operator = "GreaterThanThreshold"
  treat_missing_data  = "notBreaching"
  alarm_actions       = [aws_sns_topic.alerts.arn]
  ok_actions          = [aws_sns_topic.alerts.arn]
}

# ---------- dashboard
resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = var.name
  dashboard_body = jsonencode({
    widgets = [
      for i, w in [
        { title = "Requests", metrics = [["AWS/ApplicationELB", "RequestCount", "LoadBalancer", var.alb_arn_suffix, { stat = "Sum" }]] },
        { title = "5XX errors", metrics = [["AWS/ApplicationELB", "HTTPCode_Target_5XX_Count", "LoadBalancer", var.alb_arn_suffix, { stat = "Sum" }]] },
        { title = "Response time p95 (s)", metrics = [["AWS/ApplicationELB", "TargetResponseTime", "LoadBalancer", var.alb_arn_suffix, { stat = "p95" }]] },
        { title = "App CPU and memory (%)", metrics = [
          ["AWS/ECS", "CPUUtilization", "ClusterName", var.cluster_name, "ServiceName", var.service_name],
          ["AWS/ECS", "MemoryUtilization", "ClusterName", var.cluster_name, "ServiceName", var.service_name],
        ] },
        { title = "Database CPU (%) and connections", metrics = [
          ["AWS/RDS", "CPUUtilization", "DBInstanceIdentifier", var.db_identifier],
          ["AWS/RDS", "DatabaseConnections", "DBInstanceIdentifier", var.db_identifier, { yAxis = "right" }],
        ] },
        { title = "App errors (from logs)", metrics = [["LinkShortener", "AppErrors", { stat = "Sum" }]] },
      ] : {
        type   = "metric"
        x      = (i % 3) * 8
        y      = floor(i / 3) * 6
        width  = 8
        height = 6
        properties = {
          title   = w.title
          metrics = w.metrics
          region  = data.aws_region.current.region
          period  = 60
          view    = "timeSeries"
        }
      }
    ]
  })
}

output "sns_topic_arn" { value = aws_sns_topic.alerts.arn }
