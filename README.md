# terraform-aws-network-firewall

Centralized egress inspection VPC using AWS Network Firewall. Builds a standalone inspection
VPC with public subnets and firewall subnets in two AZs, points outbound traffic through the
firewall, and ships alert/flow logs to CloudWatch.

This is the inspection VPC only — it does not wire up Transit Gateway attachments to spoke
VPCs. In practice you'd attach spoke VPCs to a TGW that routes through this VPC, or deploy this
per-VPC if you're not using TGW yet. The `firewall_endpoint_by_az` output exists specifically so
other stacks can consume the endpoint IDs for their own route tables.

## Traffic flow

```mermaid
flowchart LR
    subgraph Internet
        ext[External network]
    end

    subgraph "Inspection VPC"
        igw[Internet Gateway]
        subgraph "Firewall subnet (per AZ)"
            fwep[Network Firewall endpoint]
        end
        subgraph "Public subnet (per AZ)"
            nat[NAT Gateway]
        end
        rt_pub[Public route table]
        rt_fw[Firewall subnet route table]
        rt_igw[IGW ingress route table]
    end

    workload[Workload VPC / TGW attachment]

    workload -->|"0.0.0.0/0"| nat
    nat -->|via rt_pub| fwep
    fwep -->|inspected| igw
    igw -->|inbound, via rt_igw| fwep
    fwep -->|via rt_fw| igw
    ext <--> igw
```

Outbound: workload traffic hits the NAT gateway in the public subnet, the public route table
sends it to the firewall endpoint for inspection, then on to the IGW. Inbound return traffic is
forced back through the firewall endpoint via the IGW ingress route table before it reaches the
public subnet — otherwise return traffic would bypass inspection entirely.

## Layout

- `vpc.tf` — VPC, IGW, NAT gateways, firewall + public subnets across `var.azs`
- `firewall.tf` — the `aws_networkfirewall_firewall` resource and its subnet mappings
- `rules.tf` — stateful rule group (loads `rules/egress.rules`) and a stateless rule group that
  drops inbound packets without SYN/ACK already set
- `rules/egress.rules` — the actual Suricata rules, kept out of .tf so they're easy to diff and
  lint with suricata-update or similar tooling
- `routes.tf` — reads `firewall_status[0].sync_states` off the firewall resource to get the
  per-AZ endpoint IDs, builds a map, and uses it to route both directions through the firewall
- `logging.tf` — alert and flow logs to CloudWatch, retention via `var.log_retention_days`

## Deployment order

Terraform handles the dependency graph, but conceptually: VPC/subnets -> firewall policy + rule
groups -> firewall -> (firewall_status becomes available) -> routes. The `routes.tf` local
depends on `aws_networkfirewall_firewall.firewall.firewall_status[0].sync_states`, which only
populates once the firewall has actually synced to READY in every AZ — first apply can take
several minutes on the firewall resource before Terraform can compute the routes. This is
normal, don't Ctrl-C it.

## Notes

- The IGW ingress route table association uses `gateway_id` on
  `aws_route_table_association`, not `subnet_id` — that's the "edge association" mechanism for
  routing traffic that enters through an IGW, not a typo.
- `rules/egress.rules` sid numbers are manually managed (1000000-1000099 reserved here). If you
  add a managed rule group later, make sure sid ranges don't collide.
- Stateful default action is `aws:drop_established` + `aws:alert_established`, meaning anything
  not explicitly passed by a stateful rule gets dropped once the flow is established. Get this
  wrong and you silently drop everything — test in a non-prod inspection VPC first.
- TODO: no Suricata IP reputation feed wired in yet, TLD blocking is a small manually maintained
  list.
