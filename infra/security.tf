# Firewall rules. Only port 80 is open to the internet; there is no SSH rule
# anywhere (administration goes through SSM Session Manager).

resource "aws_security_group" "server" {
  name        = "${var.prefix}-server"
  description = "k3s server: ingress from the internet, NAT for the private subnet"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.prefix}-server" }
}

resource "aws_security_group" "agent" {
  name        = "${var.prefix}-agent"
  description = "k3s agent in the private subnet"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.prefix}-agent" }
}

resource "aws_security_group" "db" {
  name        = "${var.prefix}-db"
  description = "PostgreSQL and ClickHouse, reachable only from the cluster nodes"
  vpc_id      = aws_vpc.main.id
  tags        = { Name = "${var.prefix}-db" }
}

locals {
  security_groups = {
    server = aws_security_group.server.id
    agent  = aws_security_group.agent.id
    db     = aws_security_group.db.id
  }

  # Node-to-node and node-to-database rules.
  internal_rules = {
    api       = { to = "server", from = "agent", port = 6443, protocol = "tcp", why = "k3s API" }
    flannel_s = { to = "server", from = "agent", port = 8472, protocol = "udp", why = "pod network" }
    flannel_a = { to = "agent", from = "server", port = 8472, protocol = "udp", why = "pod network" }
    kubelet_s = { to = "server", from = "agent", port = 10250, protocol = "tcp", why = "kubelet" }
    kubelet_a = { to = "agent", from = "server", port = 10250, protocol = "tcp", why = "kubelet" }
    node_s    = { to = "server", from = "agent", port = 9100, protocol = "tcp", why = "node metrics" }
    node_a    = { to = "agent", from = "server", port = 9100, protocol = "tcp", why = "node metrics" }
    pg_s      = { to = "db", from = "server", port = 5432, protocol = "tcp", why = "PostgreSQL" }
    pg_a      = { to = "db", from = "agent", port = 5432, protocol = "tcp", why = "PostgreSQL" }
    ch_s      = { to = "db", from = "server", port = 8123, protocol = "tcp", why = "ClickHouse HTTP" }
    ch_a      = { to = "db", from = "agent", port = 8123, protocol = "tcp", why = "ClickHouse HTTP" }
    dbnode_s  = { to = "db", from = "server", port = 9100, protocol = "tcp", why = "node metrics" }
    dbnode_a  = { to = "db", from = "agent", port = 9100, protocol = "tcp", why = "node metrics" }
    pgexp_s   = { to = "db", from = "server", port = 9187, protocol = "tcp", why = "PostgreSQL metrics" }
    pgexp_a   = { to = "db", from = "agent", port = 9187, protocol = "tcp", why = "PostgreSQL metrics" }
  }
}

resource "aws_vpc_security_group_ingress_rule" "internal" {
  for_each = local.internal_rules

  security_group_id            = local.security_groups[each.value.to]
  referenced_security_group_id = local.security_groups[each.value.from]
  from_port                    = each.value.port
  to_port                      = each.value.port
  ip_protocol                  = each.value.protocol
  description                  = each.value.why
}

resource "aws_vpc_security_group_ingress_rule" "http" {
  security_group_id = aws_security_group.server.id
  cidr_ipv4         = "0.0.0.0/0"
  from_port         = 80
  to_port           = 80
  ip_protocol       = "tcp"
  description       = "Traefik ingress"
}

resource "aws_vpc_security_group_ingress_rule" "nat_https" {
  security_group_id = aws_security_group.server.id
  cidr_ipv4         = aws_subnet.private.cidr_block
  from_port         = 443
  to_port           = 443
  ip_protocol       = "tcp"
  description       = "Outbound HTTPS of the private subnet through this NAT"
}

# VMs may open connections anywhere: package repositories, ECR, SSM, Secrets Manager.
resource "aws_vpc_security_group_egress_rule" "all" {
  for_each = local.security_groups

  security_group_id = each.value
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
  description       = "Outbound"
}
