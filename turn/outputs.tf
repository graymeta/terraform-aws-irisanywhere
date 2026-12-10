output "ice_urls" {
  description = "TURN URLs for Iris Anywhere. Pass to the asg module's turn_urls."
  value       = local.urls
}

output "credentials_secret_arn" {
  description = "Secrets Manager secret holding the TURN username and password. Pass to the asg module's turn_secret_arn."
  value       = aws_secretsmanager_secret.turn.arn
}

output "security_group_id" {
  description = "Security group of the coturn tasks. Pass to the asg module's turn_security_group_id so Iris accepts WebRTC traffic only from TURN."
  value       = aws_security_group.task.id
}

output "hostname" {
  description = "Name browsers use to reach the TURN server."
  value       = local.host
}

output "nlb_dns_name" {
  description = "DNS name of the TURN load balancer."
  value       = aws_lb.turn.dns_name
}

output "ecs_cluster_name" {
  value = aws_ecs_cluster.turn.name
}

output "ecs_service_name" {
  value = aws_ecs_service.turn.name
}

output "log_group_name" {
  value = aws_cloudwatch_log_group.turn.name
}
