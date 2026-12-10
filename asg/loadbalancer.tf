resource "aws_lb" "iris_alb" {
  count                      = var.haproxy ? 0 : 1
  name_prefix                = substr(replace("${var.hostname_prefix}-${var.deployment_name != "1" ? var.deployment_name : var.instance_type}-alb", ".", ""), 0, 6)
  internal                   = var.alb_internal
  security_groups            = [aws_security_group.alb.id]
  subnets                    = length(var.lb_subnet_ids) > 0 ? var.lb_subnet_ids : var.subnet_id
  enable_deletion_protection = false

  tags = merge(
    local.merged_tags, {
    "Name" = replace("${var.hostname_prefix}-${var.deployment_name != "1" ? var.deployment_name : var.instance_type}-alb", ".", "") }
  )
}

resource "aws_lb_listener" "port80" {
  count             = var.haproxy ? 0 : 1
  load_balancer_arn = aws_lb.iris_alb[0].arn
  port              = "80"
  protocol          = "HTTP"

  default_action {
    type = "redirect"

    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}

locals {
  acm_cert_effective = var.haproxy ? null : (
    length(trimspace(var.ssl_alb_acm_arn != null ? var.ssl_alb_acm_arn : "")) > 0 ? trimspace(var.ssl_alb_acm_arn) :
    length(trimspace(var.ssl_certificate_arn != null ? var.ssl_certificate_arn : "")) > 0 ? trimspace(var.ssl_certificate_arn) :
    null
  )
}

resource "aws_lb_listener" "port443" {
  count             = var.haproxy ? 0 : 1
  load_balancer_arn = aws_lb.iris_alb[0].arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-2015-05"
  certificate_arn   = local.acm_cert_effective

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.port443[0].arn
  }

  lifecycle {
    precondition {
      condition     = var.haproxy || (local.acm_cert_effective != null)
      error_message = "Provide ssl_alb_acm_arn (or legacy ssl_certificate_arn) when haproxy = false."
    }
  }
}
  

resource "aws_lb_target_group" "port443" {
  count       = var.haproxy ? 0 : 1
  name_prefix = substr(replace("${var.hostname_prefix}-${var.deployment_name != "1" ? var.deployment_name : var.instance_type}-ScaleIn", ".", ""), 0, 6)
  port        = var.ia_cert_key_arn != "" ? "443" : "8081"
  protocol    = var.ia_cert_key_arn != "" ? "HTTPS" : "HTTP"
  vpc_id      = data.aws_subnet.subnet.0.vpc_id

  load_balancing_algorithm_type = var.lb_algorithm_type
  deregistration_delay          = var.deregistration_delay

  health_check {
    path                = "/"
    port                = "9000"
    interval            = var.lb_check_interval
    timeout             = 5
    protocol            = "HTTP"
    matcher             = "200,429"
    healthy_threshold   = 2
    unhealthy_threshold = var.lb_unhealthy_threshold
  }

  stickiness {
    type            = "lb_cookie"
    cookie_duration = var.alb_cookie_duration
    enabled         = true
  }

  tags = local.merged_tags
}

resource "aws_lb_listener_rule" "port443" {
  count        = var.haproxy ? 0 : 1
  listener_arn = aws_lb_listener.port443[0].arn
  priority     = 100

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.port443[0].arn
  }

  condition {
    path_pattern {
      values = ["/*"]
    }
  }

  lifecycle {
    ignore_changes = [action]
  }
}
