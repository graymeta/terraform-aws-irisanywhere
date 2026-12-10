# TURN relay for Iris Anywhere in private subnets

Iris Anywhere streams media to the browser over WebRTC. With public IPs, the browser
sends media straight to each instance on UDP 53000-53400. This module lets the
instances run in private subnets without public IPs: browsers reach a coturn TURN
relay instead, and the relay forwards media to Iris over the VPC's private network.

```
browser --HTTPS 443----------------> ALB (public subnets) ---------> Iris Anywhere (private subnets)
browser --UDP/TCP 3478, TLS 443----> NLB (public subnets) --> coturn on Fargate (private subnets)
                                                              coturn --UDP, private IP--> Iris UDP 53000-53400
```

* Only the two load balancers are public. coturn and Iris have no public IPs.
* coturn relays from its own private IP, so the relay-to-Iris hop never leaves the VPC
  and does not go through a NAT gateway.
* coturn refuses to relay anywhere except `peer_cidrs` (the Iris subnets).
* coturn runs on Fargate: AWS patches the hosts, and the image is a minor-version tag
  (`coturn/coturn:4.19`), so a new deployment picks up patch releases.
* The NLB terminates TLS on 443 with an ACM certificate, for networks that allow only HTTPS.

No Iris Anywhere code change or AMI change is needed. Iris already reads
`Webrtc.PeerConfig` from `config.json` and passes it to the browser; the asg module
writes it at boot when `turn_enabled = true`.

## Usage

```hcl
data "aws_subnet" "iris" {
  for_each = toset(local.private_subnets)
  id       = each.value
}

module "turn" {
  source = "github.com/graymeta/terraform-aws-irisanywhere//turn?ref=<version>"

  name               = "iris-turn"
  public_subnet_ids  = local.public_subnets
  private_subnet_ids = local.private_subnets
  peer_cidrs         = [for s in data.aws_subnet.iris : s.cidr_block]
  access_cidr        = local.allowed_cidrs
  hostname           = "turn.example.com"
  route53_zone_id    = "Z0123456789ABC" # or certificate_arn = "..." and create the DNS record yourself
}

module "irisanywhere" {
  source = "github.com/graymeta/terraform-aws-irisanywhere//asg?ref=<version>"

  subnet_id           = local.private_subnets # Iris instances
  lb_subnet_ids       = local.public_subnets  # ALB
  associate_public_ip = false

  turn_enabled           = true
  turn_urls              = module.turn.ice_urls
  turn_secret_arn        = module.turn.credentials_secret_arn
  turn_security_group_id = module.turn.security_group_id

  # ...other asg inputs
}
```

See [examples/anywhere-private-turn](../examples/anywhere-private-turn/main.tf) for a full root module.

## Requirements

* Public subnets (internet gateway) for the NLB and the ALB, in the same Availability Zones as the private subnets.
* Private subnets with outbound access (NAT gateway or VPC endpoints) for both coturn and Iris:
  coturn pulls its image from Docker Hub and reads Secrets Manager; Iris needs S3,
  Secrets Manager, SSM and its Iris Admin server.
* An S3 gateway endpoint attached to the private subnets' route tables. Without it every
  S3 read goes through the NAT gateway at $0.045/GB: opening one file in testing pulled
  about 25 GB through NAT. The gateway endpoint is free.
* The Iris Admin server must accept the private Iris subnets on its API port (8021) and Postgres (5432),
  or users get "No available license slot".
* For TURN over TLS: `hostname`, plus either `route53_zone_id` or `certificate_arn`.

## Inputs

* `name` optional, default `"iris-turn"`. Name for the ECS cluster/service, NLB and log group. The NLB name is limited to 32 characters.
* `public_subnet_ids` required. Public subnets for the NLB.
* `private_subnet_ids` required. Private subnets for the coturn tasks.
* `peer_cidrs` required. Iris Anywhere subnet CIDRs; the only relay destinations coturn allows.
* `access_cidr` optional, default `["0.0.0.0/0"]`. Client networks allowed to use TURN. Match the Iris `access_cidr`.
* `hostname` optional, default `""`. DNS name for the TURN server. Empty uses the NLB DNS name, with no TLS.
* `route53_zone_id` optional, default `""`. Zone for `hostname`; the module creates the record and, unless `certificate_arn` is set, a DNS-validated certificate.
* `certificate_arn` optional, default `""`. Existing ACM certificate for `hostname`.
* `username` optional, default `"iris"`. TURN username. The password is generated and kept in Secrets Manager.
* `image` optional, default `"coturn/coturn:4.19"`.
* `desired_count` optional, default `2`. Fargate spreads the tasks across Availability Zones.
* `cpu` / `memory` optional, defaults `1024` / `2048`.
* `cpu_architecture` optional, default `"ARM64"`.
* `iris_port_min` / `iris_port_max` optional, defaults `53000` / `53400`. Iris WebRTC ports.
* `relay_port_min` / `relay_port_max` optional, defaults `49152` / `65535`. coturn relay ports.
* `total_quota` optional, default `0` (no limit). Maximum relay allocations per task.
* `log_retention_days` optional, default `30`.
* `tags` optional, default `{}`.

## Outputs

* `ice_urls` TURN URLs for the asg module's `turn_urls`.
* `credentials_secret_arn` Secret with the TURN username and password, for `turn_secret_arn`.
* `security_group_id` coturn task security group, for `turn_security_group_id`.
* `hostname`, `nlb_dns_name`, `ecs_cluster_name`, `ecs_service_name`, `log_group_name`.

## Notes

* The TURN login is fixed, not per session: Iris reads `config.json` once at startup.
  Browsers can see it, so treat it as public. That is acceptable because coturn only
  relays to the Iris subnets and only for `access_cidr`.
* Iris applies `Webrtc.PeerConfig` to its own side of the connection too, so it also tries the
  TURN servers. From a private subnet that would go out through NAT and be blocked by
  `access_cidr`. The asg module points the TURN hostname at 127.0.0.1 in the instance's hosts
  file, so those attempts fail at once and never leave the instance. Browsers are unaffected.
* Never add `iceTransportPolicy` to `Webrtc.PeerConfig`. Iris applies `PeerConfig` to its
  own side as well, and `"relay"` leaves the server with no address to offer (black video).
  Relay-only is not needed: the instances have no public IP, so the relay is the only path.
* Sizing: each stream is up to 10 Mbps, so 50 concurrent sessions is about 500 Mbps through
  the relay in each direction. Load-test before choosing `cpu`/`memory` for large deployments;
  AWS does not publish Fargate network bandwidth.
* Over UDP and TCP, coturn sees the client's real IP. Over TLS, the NLB terminates the
  connection, so coturn sees the NLB's private IP.
* The NLB drops idle UDP flows after about 2 minutes. WebRTC sends keep-alives every few
  seconds while a session is open, so active sessions are not affected.
