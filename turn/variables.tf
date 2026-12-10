variable "name" {
  type        = string
  description = "(Optional) Name for the TURN resources (ECS cluster/service, load balancer, log group). Keep it short: the load balancer name is limited to 32 characters."
  default     = "iris-turn"
}

variable "public_subnet_ids" {
  type        = list(string)
  description = "(Required) Public subnets for the internet-facing Network Load Balancer. Use the same Availability Zones as private_subnet_ids."
}

variable "private_subnet_ids" {
  type        = list(string)
  description = "(Required) Private subnets for the coturn tasks. They need outbound access (NAT gateway or VPC endpoints) to pull the image, read the credentials secret and write logs."
}

variable "peer_cidrs" {
  type        = list(string)
  description = "(Required) CIDR blocks of the Iris Anywhere subnets. coturn relays only to addresses in these ranges and refuses every other destination."
}

variable "access_cidr" {
  type        = list(string)
  description = "(Optional) Client networks allowed to use the TURN server. Match the Iris Anywhere access_cidr."
  default     = ["0.0.0.0/0"]
}

variable "hostname" {
  type        = string
  description = "(Optional) DNS name browsers use for the TURN server, such as turn.example.com. Required for TURN over TLS on 443. Empty uses the load balancer's DNS name, with UDP/TCP 3478 only."
  default     = ""
}

variable "route53_zone_id" {
  type        = string
  description = "(Optional) Route 53 hosted zone for hostname. When set, the module creates the DNS record and, unless certificate_arn is given, a DNS-validated ACM certificate."
  default     = ""
}

variable "certificate_arn" {
  type        = string
  description = "(Optional) Existing ACM certificate covering hostname, for TURN over TLS on 443."
  default     = ""
}

variable "username" {
  type        = string
  description = "(Optional) TURN username. The password is generated and stored in Secrets Manager."
  default     = "iris"
}

variable "image" {
  type        = string
  description = "(Optional) coturn container image. A minor-version tag picks up patch releases on each new deployment."
  default     = "coturn/coturn:4.19"
}

variable "desired_count" {
  type        = number
  description = "(Optional) Number of coturn tasks. Two spreads them across Availability Zones."
  default     = 2
}

variable "cpu" {
  type        = number
  description = "(Optional) Fargate task CPU units (1024 = 1 vCPU)."
  default     = 1024
}

variable "memory" {
  type        = number
  description = "(Optional) Fargate task memory in MiB."
  default     = 2048
}

variable "cpu_architecture" {
  type        = string
  description = "(Optional) Fargate CPU architecture: ARM64 (Graviton, cheaper) or X86_64."
  default     = "ARM64"
}

variable "iris_port_min" {
  type        = number
  description = "(Optional) Lowest Iris Anywhere WebRTC UDP port."
  default     = 53000
}

variable "iris_port_max" {
  type        = number
  description = "(Optional) Highest Iris Anywhere WebRTC UDP port."
  default     = 53400
}

variable "relay_port_min" {
  type        = number
  description = "(Optional) Lowest UDP port coturn relays from."
  default     = 49152
}

variable "relay_port_max" {
  type        = number
  description = "(Optional) Highest UDP port coturn relays from."
  default     = 65535
}

variable "total_quota" {
  type        = number
  description = "(Optional) Maximum relay allocations per task. 0 means no limit."
  default     = 0
}

variable "log_retention_days" {
  type        = number
  description = "(Optional) CloudWatch log retention for coturn."
  default     = 30
}

variable "tags" {
  type        = map(string)
  description = "(Optional) Tags for all resources."
  default     = {}
}
