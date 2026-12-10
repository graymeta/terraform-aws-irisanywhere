variable "access_cidr" {
  type        = list(string)
  description = "(Optional) List of network cidr that have access.  Default to `[\"0.0.0.0/0\"]`"
  default     = ["0.0.0.0/0"]
}

variable "alb_internal" {
  type        = bool
  description = "(Optional) sets the application load balancer for Iris Anywhere to internal mode.  Default to `false`"
  default     = false
}

variable "asg_check_interval" {
  type        = number
  description = "(Optional) Autoscale check interval.  Default to `60`"
  default     = 60
}

variable "asg_scalein_cooldown" {
  type        = number
  description = "(Optional) Scale in cooldown period.  Default to `70`"
  default     = 70
}

variable "asg_scalein_evaluation" {
  type        = number
  description = "(Optional) Scale in evaluation periods.  Default to `30` periods"
  default     = 30
}

variable "asg_scalein_threshold" {
  type        = number
  description = "(Optional) Scale in if the number of available sessions drop below.  Set to max sessions value plus 1"
  default     = 3
}

variable "asg_scaleout_cooldown" {
  type        = number
  description = "(Optional) Scale out cooldown period.  Default to `70`"
  default     = 70
}

variable "heartbeat_timeout" {
  type        = number
  description = "(Optional) Number of seconds to allow the deployed instances to run the init scripts. Should be 600 unless instance reuse multiscale warmpool is used. Default to `600`"
  default     = 600
}

variable "asg_scaleout_evaluation" {
  type        = number
  description = "(Optional) Scale out evaluation periods. Default to `2`"
  default     = 2
}

variable "asg_scaleout_adjustment" {
  type        = number
  description = "(Optional) Number of instances to scale up"
  default     = 1
}

variable "asg_scaleout_threshold" {
  type        = number
  description = "(Optional) Scale out if the number of available sessions drop below.  Default set to 1"
  default     = "1"
}

variable "asg_size_desired" {
  type        = number
  description = "(Required) The number of EC2 instances that should be running in the group."
  default     = 1
}

variable "asg_size_max" {
  type        = number
  description = "(Required) Maximum size of the Auto Scaling Group."
  default     = 1
}

variable "asg_size_min" {
  type        = number
  description = "(Required) Minimum size of the Auto Scaling Group."
  default     = 1
}

variable "base_ami" {
  type        = string
  description = "(Optional) The AMI from which to launch the instance.  Default to latest released AMI"
  default     = ""
}

variable "disk_data_iops" {
  type        = number
  description = "(Optional) The amount of provisioned IOPS in EBS. Used with a volume_type of io1/io2/gp3 (gp3: 3000-80000)."
  default     = 3000
}

variable "gp3_throughput" {
  type        = number
  description = "(Optional) gp3 throughput in MB/s (125-2000, at most disk_data_iops / 4). Ignored for other volume types. Without it gp3 runs at 125 MB/s."
  default     = 750
}

variable "disk_data_size" {
  type        = number
  description = "(Optional) EBS volume size.  Default to `300`"
  default     = "300"
}

variable "disk_data_type" {
  type        = string
  description = "(Optional) EBS volume type.  Default to `io2`"
  default     = "io2"
}

variable "disk_os_size" {
  type        = number
  description = "(Optional) EBS volume size.  Default to `60`"
  default     = "60"
}

variable "disk_os_type" {
  type        = string
  description = "(Optional) EBS volume type.  Default to `gp3`"
  default     = "gp3"
}

variable "hostname_prefix" {
  type        = string
  description = "(Required) A unique name."
}

variable "iam_policy_enabled" {
  type        = bool
  description = "(Required) Enabled custom policy for IAM/S3 objects default is true"
  default     = true
}

variable "iam_role_name" {
  type        = string
  description = "(Required) Provides the ability for customers to input their own IAM role name"
  default     = ""
}

variable "instance_type" {
  type        = string
  description = "(Required) The type of the EC2 instance. Default is 'c5n.9xlarge'"
  default     = "c5n.9xlarge"
}

variable "deployment_name" {
  type        = string
  description = "(Optional) this will over write the instance type variable for naming"
  default     = "1"
}

variable "key_name" {
  type        = string
  description = "(Required) The key name to use for the instances."
}

variable "lb_algorithm_type" {
  type        = string
  description = "(Optional) Determines how the load balancer selects targets when routing requests.  The value is round_robin or least_outstanding_requests.  Default to `least_outstanding_requests`"
  default     = "least_outstanding_requests"
}

variable "lb_check_interval" {
  type        = number
  description = "(Optional) Loadbalancer health check interval. Default to `30`"
  default     = 30
}

variable "lb_unhealthy_threshold" {
  type        = number
  description = "(Optional) Loadbalancer unhealthy threshold.  Default to `2`"
  default     = 2
}

variable "s3_policy" {
  type        = string
  description = "(Required) S3 Policy for IAM"
  default     = "{}"
}

variable "ssl_certificate_arn" {
  type        = string
  default     = null
  description = "DEPRECATED: use ssl_alb_acm_arn. Legacy ACM cert ARN."
}

variable "ssl_alb_acm_arn" {
  type        = string
  default     = null
  description = "(Required) The ARN of the acm SSL server certificate for the alb"
}

variable "subnet_id" {
  type        = list(string)
  description = "(Required) A list of subnet IDs to launch resources in."
}

variable "tags" {
  type        = map(string)
  description = "(Optional) A map of the additional tags."
  default     = {}
}

variable "ia_cert_crt_arn" {
  type        = string
  description = "(Optional) This enables SSL on server.  Certificate format must be in x509 DER.  Default to none"
  default     = ""
}

variable "ia_cert_key_arn" {
  type        = string
  description = "(Optional) This enables SSL on server.  Private Key matching the cert file.  Blank will force non-SSL between LB and Server.  Default set to none"
  default     = ""
}

variable "ia_secret_arn" {
  type        = string
  description = "(Required) arn of secrets for configuring application. See Readme for instructions for required inputs"
}

variable "ia_max_sessions" {
  type        = number
  description = "(Required) max number of sessions (users) per instance. Based on instance type and media playback requirements"
  default     = 3
}

variable "ia_domain" {
  type        = string
  description = "(Optional) domain name suffix for SSL cert used by Iris"
  default     = ""
}

variable "user_init" {
  type        = string
  description = "(Optional) Provides the ability for customers to input their own custom userinit scripts"
  default     = ""
}

variable "sqs_arn_s3" {
  type        = string
  description = "(Optional) SQS ARN for S3 poling"
  default     = ""
}

variable "search_enabled" {
  type        = bool
  description = "(Optional) OpenSearch region"
  default     = false
}

variable "es_domain_name" {
  type        = string
  description = "Required for strict OpenSearch role permissions if search_enabled = true."
  default     = ""  
}

variable "ia_video_codec" {
  type        = string
  description = "(Optional) Sets video codec for Iris Anywhere streams. Default is VP8."
  default     = "VP8"
}

variable "ia_video_bitrate" {
  type        = number
  description = "(Optional) Sets video bitrate for Iris Anywhere streams. Default is 10000 Kbps"
  default     = 10000
}

variable "asg_warm_pool_min" {
  type        = number
  description = "(Optional) Default is 1"
  default     = 1
}

variable "asg_warm_pool_max" {
  type        = number
  description = "(Optional) Default is 1"
  default     = 1
}

variable "alb_cookie_duration" {
  type        = number
  description = "(Required) Sets the age of cookie session.  Default to `3600s`"
  default     = "3600"
}

variable "s3_enterprise" {
  type        = bool
  description = "(Optional) Uses Config Map for S3 buckets configured with SSE"
  default     = true
}

variable "associate_public_ip" {
  type        = bool
  description = "(Optional) Disables public IP's on instances"
  default     = true
}

variable "update_asg_lt" {
  type        = bool
  description = "(Optional) Sets the latest configuration as the default launch template. Default is true"
  default     = true
}

variable "haproxy" {
  type        = bool
  description = "(Optional) Default is false"
  default     = false
}

variable "warm_pool" {
  type = object({
    enabled = bool
  })
  description = "DEPRECATED: this input is ignored. Warm pools are now controlled by asg_warm_pool_max (> 0 enables warm pools) and asg_warm_pool_min."
  default     = null
}

variable "terminate_on_shutdown" {
  type        = bool
  description = "Terminate ASG instances on shutdown"
  default     = false
}

variable "saml_enabled" {
  type        = bool
  description = "Enabled SAML on Iris Anywhere Instances"
  default     = false
}

variable "saml_cert_secret_arn" {
  type        = string
  description = "Specifies the AWS Secret ARN for SAML configuration"
  default     = ""
}

variable "ia_keepalivetimeout" {
  type        = number
  description = "Specifies the keep alive timeout value for iris anywhere sessions when idle"
  default     = 5
}

variable "rdp_access_cidr" {
  type        = list(string)
  description = "Specifies the network range for RDP"
  default     = ["0.0.0.0/32"]
}

variable "disable_rdp" {
  type        = bool
  description = "Disables RDP for Iris Anywhere instances. Default false"
  default     = false
}

variable "wasabi" {
  type        = bool
  description = "(Optional) Uses wasabi storage instead of s3 for rclone"
  default     = false
}

variable "deregistration_delay" {
  type        = number
  description = "(Optional) Time in seconds to wait for in-flight requests before deregistering an instance. Default 0"
  default     = 0
}

variable "otlp_enabled" {
  type        = bool
  description = "(Optional) sets the application load balancer for Iris Anywhere to internal mode.  Default to `false`"
  default     = false
}

#OTLP destination for OpenTelemetry
variable "otlp_exporter_destination" {
  type        = string
  description = "(Optional) Provides customer ability to specify an OTLP destination for IA logs/metrics"
  default     = ""
}

variable "lb_subnet_ids" {
  type        = list(string)
  description = "(Optional) Subnets for the application load balancer. Set to public subnets when subnet_id holds private subnets for the Iris Anywhere instances. Empty uses subnet_id."
  default     = []
}

variable "turn_enabled" {
  type        = bool
  description = "(Optional) Send WebRTC media through a TURN relay (see the turn module) so instances can run in private subnets. Requires turn_urls, turn_secret_arn and turn_security_group_id."
  default     = false
}

variable "turn_urls" {
  type        = list(string)
  description = "(Optional) TURN URLs written to config.json Webrtc.PeerConfig at boot. Use the turn module's ice_urls output."
  default     = []
}

variable "turn_secret_arn" {
  type        = string
  description = "(Optional) Secrets Manager secret with the TURN username and password. Use the turn module's credentials_secret_arn output."
  default     = ""
}

variable "turn_security_group_id" {
  type        = string
  description = "(Optional) Security group of the TURN relay. With turn_enabled, Iris accepts WebRTC UDP 53000-53400 only from this group instead of access_cidr."
  default     = ""
}
