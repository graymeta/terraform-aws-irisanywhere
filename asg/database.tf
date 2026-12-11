locals {
  admin_server_is_rds = nonsensitive(can(regex("(?i)^[^.]+\\.[^.]+\\.[^.]+\\.rds\\.amazonaws\\.com(\\.cn)?$", try(local.decoded_secret.admin_server, ""))))
}

data "aws_db_instance" "admin" {
  count                  = local.admin_server_is_rds ? 1 : 0
  db_instance_identifier = split(".", try(local.decoded_secret.admin_server, ""))[0]

  lifecycle {
    precondition {
      condition     = lower(split(".", local.decoded_secret.admin_server)[2]) == lower(data.aws_region.now.region)
      error_message = "The RDS endpoint in the application secret's admin_server must be in the configured AWS region."
    }
  }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_asg" {
  count                        = local.admin_server_is_rds ? 1 : 0
  security_group_id            = sort(tolist(data.aws_db_instance.admin[0].vpc_security_groups))[0]
  description                  = "Allow PostgreSQL from Iris Anywhere instances"
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.iris.id

  lifecycle {
    precondition {
      condition     = lower(data.aws_db_instance.admin[0].address) == lower(local.decoded_secret.admin_server)
      error_message = "The application secret's admin_server must match the endpoint of the RDS instance in the configured AWS region."
    }
  }
}
