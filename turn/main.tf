# coturn TURN relay for Iris Anywhere instances in private subnets.
#
#   browser --UDP/TCP 3478, TLS 443--> NLB (public subnets) --> coturn on Fargate (private subnets)
#   coturn --UDP, from its private IP--> Iris Anywhere (private subnets, UDP 53000-53400)
#
# coturn hands out relay addresses on its own private IP, so the relay-to-Iris hop stays
# inside the VPC and only the NLB is public. coturn refuses to relay anywhere but peer_cidrs.

data "aws_partition" "current" {}
data "aws_region" "current" {}

data "aws_subnet" "private" {
  id = var.private_subnet_ids[0]
}

data "aws_vpc" "this" {
  id = data.aws_subnet.private.vpc_id
}

locals {
  vpc_id      = data.aws_subnet.private.vpc_id
  vpc_cidr    = data.aws_vpc.this.cidr_block
  create_dns  = var.route53_zone_id != "" && var.hostname != ""
  create_cert = var.certificate_arn == "" && local.create_dns
  tls_enabled = var.certificate_arn != "" || local.create_cert
  cert_arn    = var.certificate_arn != "" ? var.certificate_arn : (local.create_cert ? aws_acm_certificate_validation.turn[0].certificate_arn : null)
  host        = var.hostname != "" ? var.hostname : aws_lb.turn.dns_name
  realm       = var.hostname != "" ? var.hostname : var.name

  # coturn takes peer ranges as first-last addresses.
  peer_ranges = [for c in var.peer_cidrs : "${cidrhost(c, 0)}-${cidrhost(c, -1)}"]

  # The NLB terminates TLS on 443, so coturn itself only speaks plain UDP/TCP on 3478.
  # No relay-ip/external-ip: coturn relays from the address the client reached, the task's private IP.
  turn_args = concat([
    "turnserver",
    "--listening-port=3478",
    "--min-port=${var.relay_port_min}",
    "--max-port=${var.relay_port_max}",
    "--fingerprint",
    "--lt-cred-mech",
    "--realm=${local.realm}",
    "--no-tls", # DTLS and the admin CLI are off by default in coturn 4.19+ (enabled only with --dtls / --cli)
    "--no-tcp-relay",
    "--no-multicast-peers",
    "--no-software-attribute",
    "--stale-nonce=600",
    "--total-quota=${var.total_quota}",
    "--denied-peer-ip=0.0.0.0-255.255.255.255",
    "--log-file=stdout",
    "--simple-log",
    "--pidfile=/tmp/turnserver.pid",
  ], [for r in local.peer_ranges : "--allowed-peer-ip=${r}"])

  # The password comes from Secrets Manager as an environment variable, so a shell builds the last argument.
  turn_command = "exec ${join(" ", local.turn_args)} --user=${var.username}:$TURN_PASSWORD"

  urls = concat(
    ["turn:${local.host}:3478?transport=udp", "turn:${local.host}:3478?transport=tcp"],
    local.tls_enabled ? ["turns:${local.host}:443?transport=tcp"] : []
  )

  tags = merge(var.tags, { "Name" = var.name })
}

# ---------------------------------------------------------------- credentials

resource "random_password" "turn" {
  length  = 32
  special = false
}

resource "aws_secretsmanager_secret" "turn" {
  name_prefix             = "${var.name}-credentials-"
  description             = "TURN username/password for ${var.name}. Iris Anywhere writes them into config.json Webrtc.PeerConfig at boot."
  recovery_window_in_days = 0
  tags                    = local.tags
}

resource "aws_secretsmanager_secret_version" "turn" {
  secret_id = aws_secretsmanager_secret.turn.id
  secret_string = jsonencode({
    username = var.username
    password = random_password.turn.result
  })
}

# ---------------------------------------------------------------- security groups

resource "aws_security_group" "nlb" {
  name_prefix = "${var.name}-nlb-"
  description = "${var.name} TURN load balancer"
  vpc_id      = local.vpc_id
  tags        = merge(local.tags, { "Name" = "${var.name}-nlb" })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_security_group_rule" "nlb_in_udp" {
  security_group_id = aws_security_group.nlb.id
  description       = "TURN UDP from clients"
  type              = "ingress"
  protocol          = "udp"
  from_port         = 3478
  to_port           = 3478
  cidr_blocks       = var.access_cidr
}

resource "aws_security_group_rule" "nlb_in_tcp" {
  security_group_id = aws_security_group.nlb.id
  description       = "TURN TCP from clients"
  type              = "ingress"
  protocol          = "tcp"
  from_port         = 3478
  to_port           = 3478
  cidr_blocks       = var.access_cidr
}

resource "aws_security_group_rule" "nlb_in_tls" {
  count             = local.tls_enabled ? 1 : 0
  security_group_id = aws_security_group.nlb.id
  description       = "TURN over TLS from clients"
  type              = "ingress"
  protocol          = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_blocks       = var.access_cidr
}

resource "aws_security_group_rule" "nlb_out_udp" {
  security_group_id = aws_security_group.nlb.id
  description       = "To coturn tasks"
  type              = "egress"
  protocol          = "udp"
  from_port         = 3478
  to_port           = 3478
  cidr_blocks       = [local.vpc_cidr]
}

resource "aws_security_group_rule" "nlb_out_tcp" {
  security_group_id = aws_security_group.nlb.id
  description       = "To coturn tasks and health checks"
  type              = "egress"
  protocol          = "tcp"
  from_port         = 3478
  to_port           = 3478
  cidr_blocks       = [local.vpc_cidr]
}

resource "aws_security_group" "task" {
  name_prefix = "${var.name}-task-"
  description = "${var.name} coturn tasks"
  vpc_id      = local.vpc_id
  tags        = merge(local.tags, { "Name" = "${var.name}-task" })

  lifecycle {
    create_before_destroy = true
  }
}

# Clients arrive with their own IP (client IP preservation) or the NLB's private IP (TLS, health checks).
resource "aws_security_group_rule" "task_in_udp" {
  security_group_id = aws_security_group.task.id
  description       = "TURN UDP via the NLB"
  type              = "ingress"
  protocol          = "udp"
  from_port         = 3478
  to_port           = 3478
  cidr_blocks       = distinct(concat([local.vpc_cidr], var.access_cidr))
}

resource "aws_security_group_rule" "task_in_tcp" {
  security_group_id = aws_security_group.task.id
  description       = "TURN TCP via the NLB, health checks"
  type              = "ingress"
  protocol          = "tcp"
  from_port         = 3478
  to_port           = 3478
  cidr_blocks       = distinct(concat([local.vpc_cidr], var.access_cidr))
}

resource "aws_security_group_rule" "task_in_relay" {
  security_group_id = aws_security_group.task.id
  description       = "Iris Anywhere to relay ports"
  type              = "ingress"
  protocol          = "udp"
  from_port         = var.relay_port_min
  to_port           = var.relay_port_max
  cidr_blocks       = var.peer_cidrs
}

resource "aws_security_group_rule" "task_out_iris" {
  security_group_id = aws_security_group.task.id
  description       = "Relay to Iris Anywhere WebRTC ports"
  type              = "egress"
  protocol          = "udp"
  from_port         = var.iris_port_min
  to_port           = var.iris_port_max
  cidr_blocks       = var.peer_cidrs
}

resource "aws_security_group_rule" "task_out_https" {
  security_group_id = aws_security_group.task.id
  description       = "Image pull, Secrets Manager, CloudWatch Logs"
  type              = "egress"
  protocol          = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_blocks       = ["0.0.0.0/0"]
}

# ---------------------------------------------------------------- load balancer

resource "aws_lb" "turn" {
  name                             = substr("${var.name}-nlb", 0, 32)
  load_balancer_type               = "network"
  internal                         = false
  subnets                          = var.public_subnet_ids
  security_groups                  = [aws_security_group.nlb.id]
  enable_cross_zone_load_balancing = true
  tags                             = local.tags
}

resource "aws_lb_target_group" "turn" {
  name_prefix            = "turn-"
  port                   = 3478
  protocol               = "TCP_UDP"
  target_type            = "ip"
  vpc_id                 = local.vpc_id
  deregistration_delay   = 30
  connection_termination = true

  health_check {
    protocol            = "TCP"
    port                = "traffic-port"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = local.tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_target_group" "tls" {
  count                = local.tls_enabled ? 1 : 0
  name_prefix          = "turns-"
  port                 = 3478
  protocol             = "TCP"
  target_type          = "ip"
  vpc_id               = local.vpc_id
  deregistration_delay = 30

  health_check {
    protocol            = "TCP"
    port                = "traffic-port"
    interval            = 10
    healthy_threshold   = 2
    unhealthy_threshold = 2
  }

  tags = local.tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_lb_listener" "turn" {
  load_balancer_arn = aws_lb.turn.arn
  port              = 3478
  protocol          = "TCP_UDP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.turn.arn
  }
}

resource "aws_lb_listener" "tls" {
  count             = local.tls_enabled ? 1 : 0
  load_balancer_arn = aws_lb.turn.arn
  port              = 443
  protocol          = "TLS"
  certificate_arn   = local.cert_arn
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.tls[0].arn
  }
}

# ---------------------------------------------------------------- DNS and certificate

resource "aws_acm_certificate" "turn" {
  count             = local.create_cert ? 1 : 0
  domain_name       = var.hostname
  validation_method = "DNS"
  tags              = local.tags

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_route53_record" "cert_validation" {
  for_each = local.create_cert ? {
    for o in aws_acm_certificate.turn[0].domain_validation_options : o.domain_name => o
  } : {}

  zone_id         = var.route53_zone_id
  name            = each.value.resource_record_name
  type            = each.value.resource_record_type
  records         = [each.value.resource_record_value]
  ttl             = 60
  allow_overwrite = true
}

resource "aws_acm_certificate_validation" "turn" {
  count                   = local.create_cert ? 1 : 0
  certificate_arn         = aws_acm_certificate.turn[0].arn
  validation_record_fqdns = [for r in aws_route53_record.cert_validation : r.fqdn]
}

resource "aws_route53_record" "turn" {
  count   = local.create_dns ? 1 : 0
  zone_id = var.route53_zone_id
  name    = var.hostname
  type    = "A"

  alias {
    name                   = aws_lb.turn.dns_name
    zone_id                = aws_lb.turn.zone_id
    evaluate_target_health = true
  }
}

# ---------------------------------------------------------------- ECS / Fargate

resource "aws_cloudwatch_log_group" "turn" {
  name              = "/ecs/${var.name}"
  retention_in_days = var.log_retention_days
  tags              = local.tags
}

resource "aws_iam_role" "execution" {
  name_prefix = substr("${var.name}-exec-", 0, 38)
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "ecs-tasks.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })
  tags = local.tags
}

resource "aws_iam_role_policy_attachment" "execution" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role_policy" "execution_secret" {
  name = "turn-credentials"
  role = aws_iam_role.execution.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect   = "Allow"
      Action   = ["secretsmanager:GetSecretValue"]
      Resource = [aws_secretsmanager_secret.turn.arn]
    }]
  })
}

resource "aws_ecs_cluster" "turn" {
  name = var.name
  tags = local.tags
}

resource "aws_ecs_task_definition" "turn" {
  family                   = var.name
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = var.cpu
  memory                   = var.memory
  execution_role_arn       = aws_iam_role.execution.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = var.cpu_architecture
  }

  container_definitions = jsonencode([{
    name       = "coturn"
    image      = var.image
    essential  = true
    entryPoint = ["/bin/sh", "-c"]
    command    = [local.turn_command]
    # One mapping only: ECS rejects the same port twice. In awsvpc mode the task's ENI receives
    # UDP 3478 and the relay ports anyway; the mapping is only used to register load balancer targets.
    portMappings = [
      { containerPort = 3478, protocol = "tcp" },
    ]
    secrets = [{
      name      = "TURN_PASSWORD"
      valueFrom = "${aws_secretsmanager_secret.turn.arn}:password::"
    }]
    ulimits = [{ name = "nofile", softLimit = 65536, hardLimit = 65536 }]
    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.turn.name
        "awslogs-region"        = data.aws_region.current.region
        "awslogs-stream-prefix" = "coturn"
      }
    }
  }])

  tags = local.tags

  depends_on = [aws_secretsmanager_secret_version.turn]
}

resource "aws_ecs_service" "turn" {
  name                               = var.name
  cluster                            = aws_ecs_cluster.turn.id
  task_definition                    = aws_ecs_task_definition.turn.arn
  desired_count                      = var.desired_count
  launch_type                        = "FARGATE"
  health_check_grace_period_seconds  = 30
  deployment_minimum_healthy_percent = 100
  deployment_maximum_percent         = 200
  propagate_tags                     = "SERVICE"

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.task.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.turn.arn
    container_name   = "coturn"
    container_port   = 3478
  }

  dynamic "load_balancer" {
    for_each = local.tls_enabled ? [1] : []
    content {
      target_group_arn = aws_lb_target_group.tls[0].arn
      container_name   = "coturn"
      container_port   = 3478
    }
  }

  tags = local.tags

  depends_on = [aws_lb_listener.turn, aws_lb_listener.tls, aws_iam_role_policy.execution_secret]
}
