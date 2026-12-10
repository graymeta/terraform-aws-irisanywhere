provider "aws" {
  region  = "us-west-2"
  profile = "my-aws-profile"
}

# Iris Anywhere in private subnets (no public IPs), with WebRTC media through a coturn TURN relay.
#   browser --HTTPS--> ALB (public) --> Iris (private)
#   browser --TURN UDP 3478 / TLS 443--> NLB (public) --> coturn on Fargate (private) --> Iris UDP 53000-53400

locals {
  customer_name = "iris-anywhere"

  public_subnets  = ["subnet-public-aaaa", "subnet-public-bbbb"]   # internet gateway
  private_subnets = ["subnet-private-aaaa", "subnet-private-bbbb"] # NAT gateway or VPC endpoints

  allowed_cidrs = [
    "203.0.113.10/32",
  ]

  route53_zone_id = "Z0123456789ABC" # example.com
  turn_hostname   = "turn.example.com"
}

data "aws_subnet" "iris" {
  for_each = toset(local.private_subnets)
  id       = each.value
}

module "turn" {
  source = "github.com/graymeta/terraform-aws-irisanywhere//turn?ref=<version>"

  name               = "${local.customer_name}-turn"
  public_subnet_ids  = local.public_subnets
  private_subnet_ids = local.private_subnets
  peer_cidrs         = [for s in data.aws_subnet.iris : s.cidr_block]
  access_cidr        = local.allowed_cidrs
  hostname           = local.turn_hostname
  route53_zone_id    = local.route53_zone_id
}

module "irisanywhere" {
  source = "github.com/graymeta/terraform-aws-irisanywhere//asg?ref=<version>"

  hostname_prefix     = local.customer_name
  instance_type       = "c7a.4xlarge"
  key_name            = "my-key"
  subnet_id           = local.private_subnets
  lb_subnet_ids       = local.public_subnets
  associate_public_ip = false
  ia_secret_arn       = "arn:aws:secretsmanager:us-west-2:123456789012:secret:iris-anywhere"
  ssl_alb_acm_arn     = "arn:aws:acm:us-west-2:123456789012:certificate/xxxxxxxx-xxxx-xxxx-xxxx-xxxxxxxxxxxx"
  access_cidr         = local.allowed_cidrs

  asg_size_min     = 0
  asg_size_max     = 2
  asg_size_desired = 1
  ia_max_sessions  = 1

  turn_enabled           = true
  turn_urls              = module.turn.ice_urls
  turn_secret_arn        = module.turn.credentials_secret_arn
  turn_security_group_id = module.turn.security_group_id
}
