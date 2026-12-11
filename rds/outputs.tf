output "address" {
  value       = aws_db_instance.this.address
  description = "Database hostname; set as admin_server in the application secret."
}

output "identifier" {
  value = aws_db_instance.this.identifier
}

output "security_group_id" {
  value = aws_security_group.this.id
}
