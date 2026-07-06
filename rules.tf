resource "aws_networkfirewall_rule_group" "egress_stateful" {
  name        = "${var.name}-egress-stateful"
  description = "Blocks known-bad TLDs and telnet, alerts on outbound SSH"
  type        = "STATEFUL"
  capacity    = 100

  rule_group {
    rules_source {
      rules_string = file("${path.module}/rules/egress.rules")
    }

    stateful_rule_options {
      rule_order = "STRICT_ORDER"
    }
  }
}

# Stateless: drop inbound packets that aren't part of an established connection before they
# ever reach the stateful engine. Cheap first pass, catches most scanning noise.
resource "aws_networkfirewall_rule_group" "drop_unestablished_inbound" {
  name     = "${var.name}-drop-unestablished-inbound"
  type     = "STATELESS"
  capacity = 10

  rule_group {
    rules_source {
      stateless_rules_and_custom_actions {
        stateless_rule {
          priority = 1

          rule_definition {
            actions = ["aws:drop"]

            match_attributes {
              protocols = [6]

              destination {
                address_definition = "0.0.0.0/0"
              }

              source {
                address_definition = "0.0.0.0/0"
              }

              tcp_flag {
                flags = ["SYN"]
                masks = ["SYN", "ACK"]
              }
            }
          }
        }
      }
    }
  }
}

resource "aws_networkfirewall_firewall_policy" "this" {
  name = "${var.name}-policy"

  firewall_policy {
    stateless_default_actions          = ["aws:forward_to_sfe"]
    stateless_fragment_default_actions = ["aws:forward_to_sfe"]

    stateless_rule_group_reference {
      priority     = 1
      resource_arn = aws_networkfirewall_rule_group.drop_unestablished_inbound.arn
    }

    stateful_rule_group_reference {
      resource_arn = aws_networkfirewall_rule_group.egress_stateful.arn
    }

    stateful_default_actions = ["aws:drop_established", "aws:alert_established"]

    stateful_engine_options {
      rule_order = "STRICT_ORDER"
    }
  }
}
