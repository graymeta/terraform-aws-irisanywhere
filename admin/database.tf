terraform {
  # removed blocks require Terraform 1.7+.
  required_version = ">= 1.7"
}

locals {
  # Empty means Iris Admin installs PostgreSQL locally.
  dbserver = var.enterprise_ha ? data.aws_db_instance.existing[0].address : ""
}

output "endpoint" {
  value       = local.dbserver
  description = "Database hostname used by Iris Admin, or empty when PostgreSQL is installed locally."
}

data "aws_secretsmanager_secret_version" "application" {
  count     = var.enterprise_ha ? 1 : 0
  secret_id = var.ia_secret_arn
}

data "aws_db_instance" "existing" {
  count                  = var.enterprise_ha ? 1 : 0
  db_instance_identifier = split(".", try(jsondecode(data.aws_secretsmanager_secret_version.application[0].secret_string).admin_server, ""))[0]

  lifecycle {
    precondition {
      condition     = can(regex("(?i)^[^.]+\\.[^.]+\\.[^.]+\\.rds\\.amazonaws\\.com(\\.cn)?$", try(jsondecode(data.aws_secretsmanager_secret_version.application[0].secret_string).admin_server, "")))
      error_message = "For enterprise HA, the application secret's admin_server must be an RDS instance hostname without a port."
    }

    postcondition {
      condition     = lower(self.address) == lower(jsondecode(data.aws_secretsmanager_secret_version.application[0].secret_string).admin_server)
      error_message = "The application secret's admin_server must match the endpoint of the RDS instance in the configured AWS account and region."
    }
  }
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_admin" {
  count                        = var.enterprise_ha ? 1 : 0
  security_group_id            = tolist(data.aws_db_instance.existing[0].vpc_security_groups)[0]
  description                  = "Allow Postgresql from Iris Admin instances"
  from_port                    = 5432
  to_port                      = 5432
  ip_protocol                  = "tcp"
  referenced_security_group_id = aws_security_group.iris_adm.id
}

# Older versions created the database here. On upgrade, stop managing it instead of destroying it.
removed {
  from = aws_db_instance.default
  lifecycle {
    destroy = false
  }
}

removed {
  from = aws_db_subnet_group.default
  lifecycle {
    destroy = false
  }
}

removed {
  from = aws_security_group.rds
  lifecycle {
    destroy = false
  }
}

removed {
  from = aws_vpc_security_group_ingress_rule.rds_postgresql
  lifecycle {
    destroy = false
  }
}

variable "db_endpoint" {
  type        = string
  description = "DEPRECATED and ignored. The RDS endpoint is read from admin_server in the application secret."
  default     = ""
}

# Deprecated: the database moved to the rds module. Kept so existing configurations still plan; values are ignored.
variable "create_rds" {
  type        = bool
  description = "DEPRECATED and ignored. The database is managed by the rds module."
  default     = null
}

variable "apply_immediately" {
  type        = bool
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "allocated_storage" {
  type        = number
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "db_backup_retention" {
  type        = number
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "db_backup_window" {
  type        = string
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "db_instance_size" {
  type        = string
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "db_kms_key_id" {
  type        = string
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "db_multi_az" {
  type        = bool
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "db_snapshot" {
  type        = string
  description = "DEPRECATED and ignored."
  default     = null
}

variable "db_storage_encrypted" {
  type        = bool
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}

variable "db_version" {
  type        = string
  description = "DEPRECATED and ignored. Set in the rds module."
  default     = null
}
