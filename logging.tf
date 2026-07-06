resource "aws_cloudwatch_log_group" "firewall_alert" {
  name              = "/aws/networkfirewall/${var.name}/alert"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_group" "firewall_flow" {
  name              = "/aws/networkfirewall/${var.name}/flow"
  retention_in_days = var.log_retention_days
}

resource "aws_networkfirewall_logging_configuration" "this" {
  firewall_arn = aws_networkfirewall_firewall.firewall.arn

  logging_configuration {
    log_destination_config {
      log_destination_type = "CloudWatchLogs"
      log_type             = "ALERT"

      log_destination = {
        logGroup = aws_cloudwatch_log_group.firewall_alert.name
      }
    }

    log_destination_config {
      log_destination_type = "CloudWatchLogs"
      log_type             = "FLOW"

      log_destination = {
        logGroup = aws_cloudwatch_log_group.firewall_flow.name
      }
    }
  }
}
