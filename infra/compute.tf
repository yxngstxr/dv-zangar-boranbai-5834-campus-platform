# Three VMs: k3s server (public), k3s agent and database (private).
# They use the lab's instance profile, so no access keys exist on any of them.

data "aws_ssm_parameter" "al2023" {
  name = "/aws/service/ami-amazon-linux-latest/al2023-ami-kernel-default-x86_64"
}

locals {
  common_script = file("${path.module}/userdata/common.sh")
  k3s_script    = file("${path.module}/userdata/k3s-node.sh")
  server_ip     = cidrhost(aws_subnet.public.cidr_block, 10)
}

resource "aws_instance" "server" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_types["server"]
  subnet_id              = aws_subnet.public.id
  private_ip             = local.server_ip
  vpc_security_group_ids = [aws_security_group.server.id]
  iam_instance_profile   = var.instance_profile
  source_dest_check      = false # it forwards the private subnet's traffic (NAT)

  user_data = templatefile("${path.module}/userdata/server.sh.tftpl", {
    region        = var.region
    k3s_secret_id = aws_secretsmanager_secret.k3s_token.name
    k3s_version   = var.k3s_version
    private_cidr  = aws_subnet.private.cidr_block
    vpc_cidr      = var.vpc_cidr
    common        = local.common_script
    k3s_node      = local.k3s_script
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2 # pods use the instance role too
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.prefix}-k3s-server" }

  lifecycle {
    ignore_changes = [ami] # a newer image must not replace a running node
  }

  depends_on = [aws_route.public_internet, aws_route_table_association.public]
}

# A fixed public address: it survives the stop/start of lab sessions.
resource "aws_eip" "server" {
  domain   = "vpc"
  instance = aws_instance.server.id
  tags     = { Name = "${var.prefix}-server-ip" }

  depends_on = [aws_internet_gateway.main]
}

resource "aws_route" "private_nat" {
  route_table_id         = aws_route_table.private.id
  destination_cidr_block = "0.0.0.0/0"
  network_interface_id   = aws_instance.server.primary_network_interface_id
}

resource "aws_instance" "agent" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_types["agent"]
  subnet_id              = aws_subnet.private.id
  vpc_security_group_ids = [aws_security_group.agent.id]
  iam_instance_profile   = var.instance_profile

  user_data = templatefile("${path.module}/userdata/agent.sh.tftpl", {
    region        = var.region
    k3s_secret_id = aws_secretsmanager_secret.k3s_token.name
    k3s_version   = var.k3s_version
    server_ip     = local.server_ip
    common        = local.common_script
    k3s_node      = local.k3s_script
  })
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.prefix}-k3s-agent" }

  lifecycle {
    ignore_changes = [ami]
  }

  depends_on = [aws_route.private_nat, aws_route_table_association.private]
}

resource "aws_instance" "db" {
  ami                    = data.aws_ssm_parameter.al2023.value
  instance_type          = var.instance_types["db"]
  subnet_id              = aws_subnet.private.id
  private_ip             = cidrhost(aws_subnet.private.cidr_block, 20)
  vpc_security_group_ids = [aws_security_group.db.id]
  iam_instance_profile   = var.instance_profile

  # Compressed: the script carries the SQL and the ops scripts (user data limit is 16 KB).
  user_data_base64 = base64gzip(templatefile("${path.module}/userdata/db.sh.tftpl", {
    common              = local.common_script
    region              = var.region
    vpc_cidr            = var.vpc_cidr
    db_secret_id        = aws_secretsmanager_secret.db.name
    backup_bucket       = module.backups_bucket.name
    password_min_length = var.password_min_length
    credcheck_version   = "v6.0"
    clickhouse_version  = "25.3"
    schema_sql          = file("${path.module}/../db/schema.sql")
    roles_sql           = file("${path.module}/../db/roles.sql")
    ops_scripts = {
      for name in ["apply-db-passwords.sh", "backup.sh", "restore.sh", "healthcheck.sh"] :
      name => file("${path.module}/../ops/${name}")
    }
  }))
  user_data_replace_on_change = true

  metadata_options {
    http_tokens                 = "required"
    http_put_response_hop_limit = 1
  }

  root_block_device {
    volume_size = 30
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.prefix}-db" }

  lifecycle {
    ignore_changes = [ami]
  }

  depends_on = [aws_route.private_nat, aws_route_table_association.private]
}
