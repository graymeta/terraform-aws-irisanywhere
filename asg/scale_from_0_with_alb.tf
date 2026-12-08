# ---- HANDLER LAMBDA (ALB target — responds instantly with "starting up" page) ----

data "archive_file" "scale_from_zero_handler_zip" {
  count       = !var.haproxy ? 1 : 0
  type        = "zip"
  output_path = "${path.module}/scale_from_zero_handler.zip"

  source {
    content  = <<EOF
import boto3, json, os

# GrayMeta logo, shared by all pages below (substituted for __LOGO__).
LOGO = "data:image/png;base64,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"

# Only a POST to this path starts the server: the button on STOPPED_HTML. Other requests
# (bots, link previews, an old Iris tab polling) get STOPPED_HTML and start nothing.
START_PATH = '/_iris_start'

# Shown while the ASG is at 0. No auto-refresh, so an open tab does not keep starting the server.
STOPPED_HTML = """<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta name="robots" content="noindex, nofollow">
  <title>Iris Anywhere is stopped</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; display: flex; justify-content: center; align-items: center; min-height: 100vh; background: #0d0d0d; color: #fff; }
    .box { text-align: center; padding: 40px 20px; }
    .logo { margin-bottom: 28px; }
    h1 { font-size: 2.4rem; font-weight: 300; margin-bottom: 28px; letter-spacing: 0.5px; }
    h2 { font-size: 1rem; font-weight: 400; color: #bbb; margin-bottom: 10px; line-height: 1.7; }
    p { font-size: 1rem; color: #bbb; margin-bottom: 10px; line-height: 1.7; }
    button { margin-top: 28px; padding: 14px 36px; font-size: 1.05rem; color: #fff; background: #29ABE2; border: 0; border-radius: 6px; cursor: pointer; }
    button:hover { background: #1f8fbf; }
    button:disabled { opacity: 0.6; cursor: default; }
  </style>
</head>
<body>
  <div class="box">
    <div class="logo">
      <img src="__LOGO__" height="110" alt="GrayMeta Iris Anywhere">
    </div>
    <h1>GrayMeta Iris Anywhere</h1>
    <h2>The Iris Anywhere server is stopped.</h2>
    <p>Click Start to start it. It takes around 2+ minutes.</p>
    <form method="post" action="/_iris_start" onsubmit="this.querySelector('button').disabled = true">
      <input type="hidden" name="start" value="1">
      <button type="submit">Start Iris Anywhere</button>
    </form>
  </div>
</body>
</html>"""

STARTING_UP_HTML = """<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta http-equiv="refresh" content="5">
  <title>Service Starting...</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; display: flex; justify-content: center; align-items: center; min-height: 100vh; background: #0d0d0d; color: #fff; }
    .box { text-align: center; padding: 40px 20px; }
    .logo { margin-bottom: 28px; }
    h1 { font-size: 2.4rem; font-weight: 300; margin-bottom: 28px; letter-spacing: 0.5px; }
    h2 { font-size: 1rem; font-weight: 400; color: #bbb; margin-bottom: 10px; line-height: 1.7; }
    p { font-size: 1rem; color: #bbb; margin-bottom: 10px; line-height: 1.7; }
    .spinner { width: 60px; height: 60px; border: 3px solid rgba(255,255,255,0.1); border-top-color: #29ABE2; border-radius: 50%; animation: spin 1s linear infinite; margin: 36px auto 0; }
    @keyframes spin { to { transform: rotate(360deg); } }
  </style>
</head>
<body>
  <div class="box">
    <div class="logo">
      <img src="__LOGO__" height="110" alt="GrayMeta Iris Anywhere">
    </div>
    <h1>GrayMeta Iris Anywhere</h1>
    <h2>Iris Anywhere server is starting.</h2>
    <p>It will take around 2+ minutes to start. You will be redirected once it loads.</p>
    <p>If it has been longer than 10 minutes, contact your Iris Administrator.</p>
    <div class="spinner"></div>
  </div>
</body>
</html>"""

READY_HTML = """<!DOCTYPE html>
<html>
<head>
  <meta charset="utf-8">
  <meta http-equiv="refresh" content="2">
  <title>Connecting...</title>
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body { font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; display: flex; justify-content: center; align-items: center; min-height: 100vh; background: #0d0d0d; color: #fff; }
    .box { text-align: center; padding: 40px 20px; }
    .logo { margin-bottom: 28px; }
    h1 { font-size: 2.4rem; font-weight: 300; margin-bottom: 28px; letter-spacing: 0.5px; }
    p { font-size: 1rem; color: #bbb; line-height: 1.7; }
    .spinner { width: 60px; height: 60px; border: 3px solid rgba(255,255,255,0.1); border-top-color: #29ABE2; border-radius: 50%; animation: spin 1s linear infinite; margin: 36px auto 0; }
    @keyframes spin { to { transform: rotate(360deg); } }
  </style>
</head>
<body>
  <div class="box">
    <div class="logo">
      <img src="__LOGO__" height="110" alt="GrayMeta Iris Anywhere">
    </div>
    <h1>GrayMeta Iris Anywhere</h1>
    <p>Service ready, connecting...</p>
    <div class="spinner"></div>
  </div>
</body>
</html>"""

STOPPED_HTML, STARTING_UP_HTML, READY_HTML = (
    h.replace("__LOGO__", LOGO) for h in (STOPPED_HTML, STARTING_UP_HTML, READY_HTML)
)

NO_CACHE = 'no-store'

def page(html):
    return {
        'statusCode': 200,
        'headers': {'Content-Type': 'text/html', 'Cache-Control': NO_CACHE},
        'body': html,
        'isBase64Encoded': False
    }

# 303 sends the browser to / with a GET, so a reload after Start does not re-send the POST.
def redirect_home():
    return {
        'statusCode': 303,
        'headers': {'Location': '/', 'Cache-Control': NO_CACHE},
        'body': '',
        'isBase64Encoded': False
    }

def handler(event, context):
    asg_name        = os.environ['ASG_NAME']
    worker_arn      = os.environ['WORKER_LAMBDA_ARN']
    rule_arn        = os.environ['LISTENER_RULE_ARN']
    ec2_tg_arn      = os.environ['EC2_TARGET_GROUP_ARN']

    method  = event.get('httpMethod', '')
    path    = event.get('path', '')
    headers = {k.lower(): v for k, v in (event.get('headers') or {}).items()}
    # One line per request, to see who is hitting the URL while the server is down.
    print(json.dumps({
        'method': method,
        'path': path,
        'ip': headers.get('x-forwarded-for', ''),
        'user_agent': headers.get('user-agent', ''),
        'referer': headers.get('referer', '')
    }))

    elbv2       = boto3.client('elbv2')
    autoscaling = boto3.client('autoscaling')

    # If EC2 is already healthy, switch the rule immediately and send user through
    health = elbv2.describe_target_health(TargetGroupArn=ec2_tg_arn)
    healthy = [t for t in health['TargetHealthDescriptions'] if t['TargetHealth']['State'] == 'healthy']
    if healthy:
        print("EC2 already healthy — switching rule to EC2 TG immediately")
        elbv2.modify_rule(
            RuleArn=rule_arn,
            Actions=[{'Type': 'forward', 'TargetGroupArn': ec2_tg_arn}]
        )
        # START_PATH does not exist on the Iris server, so send a late Start click to /.
        return redirect_home() if path == START_PATH else page(READY_HTML)

    asg = autoscaling.describe_auto_scaling_groups(
        AutoScalingGroupNames=[asg_name]
    )['AutoScalingGroups'][0]
    desired = asg['DesiredCapacity']

    if path == START_PATH:
        if method == 'POST' and desired == 0:
            print("Start clicked, ASG at 0 — setting fast health check and scaling to 1")
            elbv2.modify_target_group(
                TargetGroupArn=ec2_tg_arn,
                HealthCheckIntervalSeconds=5,
                HealthCheckTimeoutSeconds=3
            )
            autoscaling.update_auto_scaling_group(
                AutoScalingGroupName=asg_name,
                DesiredCapacity=1
            )
            boto3.client('lambda').invoke(
                FunctionName=worker_arn,
                InvocationType='Event',
                Payload=json.dumps({'action': 'wait_and_switch_to_ec2'})
            )
        elif method == 'POST':
            print(f"Start clicked, ASG desired={desired} — already starting")
        # / then shows STARTING_UP_HTML (or STOPPED_HTML again for a GET to START_PATH).
        return redirect_home()

    if desired == 0:
        print("ASG at 0 — showing Start page, not scaling")
        return page(STOPPED_HTML)

    print(f"ASG desired={desired} but no healthy targets yet — worker already running")
    return page(STARTING_UP_HTML)
EOF
    filename = "index.py"
  }
}

resource "aws_lambda_function" "scale_from_zero_handler" {
  count         = !var.haproxy ? 1 : 0
  filename      = data.archive_file.scale_from_zero_handler_zip[0].output_path
  function_name = substr(replace("${var.hostname_prefix}-${var.deployment_name != "1" ? var.deployment_name : var.instance_type}-sfz-handler", ".", ""), 0, 64)
  role          = aws_iam_role.scale_from_zero[0].arn
  handler       = "index.handler"
  runtime       = "python3.12"
  timeout       = 10

  source_code_hash = data.archive_file.scale_from_zero_handler_zip[0].output_base64sha256

  environment {
    variables = {
      ASG_NAME            = aws_autoscaling_group.iris.name
      WORKER_LAMBDA_ARN   = aws_lambda_function.scale_from_zero_worker[0].arn
      LISTENER_RULE_ARN   = aws_lb_listener_rule.port443[0].arn
      EC2_TARGET_GROUP_ARN = aws_lb_target_group.port443[0].arn
    }
  }

  tags = local.merged_tags
}

# ---- WORKER LAMBDA (async — polls for healthy EC2, switches ALB rule) ----

data "archive_file" "scale_from_zero_worker_zip" {
  count       = !var.haproxy ? 1 : 0
  type        = "zip"
  output_path = "${path.module}/scale_from_zero_worker.zip"

  source {
    content  = <<EOF
import boto3, json, os, time

def handler(event, context):
    rule_arn        = os.environ['LISTENER_RULE_ARN']
    ec2_tg_arn      = os.environ['EC2_TARGET_GROUP_ARN']
    lambda_tg_arn   = os.environ['LAMBDA_TARGET_GROUP_ARN']

    # ASG termination notification — only switch to Lambda TG if desired is now 0
    if 'Records' in event:
        asg = boto3.client('autoscaling').describe_auto_scaling_groups(
            AutoScalingGroupNames=[os.environ['ASG_NAME']]
        )['AutoScalingGroups'][0]
        in_service = sum(1 for i in asg['Instances'] if i['LifecycleState'] == 'InService')
        if asg['DesiredCapacity'] == 0 and in_service == 0:
            print("ASG at 0 — switching ALB rule to Lambda TG")
            switch_rule(rule_arn, lambda_tg_arn)
        else:
            print(f"Instance terminated but ASG still running (desired={asg['DesiredCapacity']}, in_service={in_service}) — no action")
        return

    action = event.get('action')
    if action == 'wait_and_switch_to_ec2':
        elbv2 = boto3.client('elbv2')
        print("Polling for healthy EC2 target...")
        for i in range(60):
            time.sleep(5)
            health = elbv2.describe_target_health(TargetGroupArn=ec2_tg_arn)
            healthy = [t for t in health['TargetHealthDescriptions']
                       if t['TargetHealth']['State'] == 'healthy']
            if healthy:
                print(f"EC2 healthy after {(i + 1) * 5}s — switching ALB rule to EC2 TG")
                switch_rule(rule_arn, ec2_tg_arn)
                elbv2.modify_target_group(
                    TargetGroupArn=ec2_tg_arn,
                    HealthCheckIntervalSeconds=30,
                    HealthCheckTimeoutSeconds=5
                )
                print("Health check interval restored to 30s")
                return
        print("Timed out waiting for healthy EC2 target")

def switch_rule(rule_arn, target_group_arn):
    boto3.client('elbv2').modify_rule(
        RuleArn=rule_arn,
        Actions=[{'Type': 'forward', 'TargetGroupArn': target_group_arn}]
    )
    print(f"ALB rule switched to {target_group_arn}")
EOF
    filename = "index.py"
  }
}

resource "aws_lambda_function" "scale_from_zero_worker" {
  count         = !var.haproxy ? 1 : 0
  filename      = data.archive_file.scale_from_zero_worker_zip[0].output_path
  function_name = substr(replace("${var.hostname_prefix}-${var.deployment_name != "1" ? var.deployment_name : var.instance_type}-sfz-worker", ".", ""), 0, 64)
  role          = aws_iam_role.scale_from_zero[0].arn
  handler       = "index.handler"
  runtime       = "python3.12"
  timeout       = 360

  source_code_hash = data.archive_file.scale_from_zero_worker_zip[0].output_base64sha256

  environment {
    variables = {
      ASG_NAME                = aws_autoscaling_group.iris.name
      LISTENER_RULE_ARN       = aws_lb_listener_rule.port443[0].arn
      EC2_TARGET_GROUP_ARN    = aws_lb_target_group.port443[0].arn
      LAMBDA_TARGET_GROUP_ARN = aws_lb_target_group.scale_from_zero_lambda[0].arn
    }
  }

  tags = local.merged_tags
}

# ---- LAMBDA TARGET GROUP (ALB routes to handler Lambda) ----

resource "aws_lb_target_group" "scale_from_zero_lambda" {
  count       = !var.haproxy ? 1 : 0
  name_prefix = substr(replace("${var.hostname_prefix}sfz", ".", ""), 0, 6)
  target_type = "lambda"
  tags        = local.merged_tags
}

resource "aws_lb_target_group_attachment" "scale_from_zero" {
  count            = !var.haproxy ? 1 : 0
  target_group_arn = aws_lb_target_group.scale_from_zero_lambda[0].arn
  target_id        = aws_lambda_function.scale_from_zero_handler[0].arn
  depends_on       = [aws_lambda_permission.scale_from_zero_alb]
}

resource "aws_lambda_permission" "scale_from_zero_alb" {
  count         = !var.haproxy ? 1 : 0
  statement_id  = "AllowALBInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.scale_from_zero_handler[0].function_name
  principal     = "elasticloadbalancing.amazonaws.com"
  source_arn    = aws_lb_target_group.scale_from_zero_lambda[0].arn
}

# ---- SNS + CW ALARM (ASG hits 0 → worker switches ALB rule to Lambda TG) ----

resource "aws_sns_topic" "scale_from_zero" {
  count = !var.haproxy ? 1 : 0
  name  = replace("${var.hostname_prefix}-${var.deployment_name != "1" ? var.deployment_name : var.instance_type}-scale-from-zero", ".", "")
  tags  = local.merged_tags
}

resource "aws_sns_topic_subscription" "scale_from_zero" {
  count     = !var.haproxy ? 1 : 0
  topic_arn = aws_sns_topic.scale_from_zero[0].arn
  protocol  = "lambda"
  endpoint  = aws_lambda_function.scale_from_zero_worker[0].arn
}

resource "aws_lambda_permission" "scale_from_zero_sns" {
  count         = !var.haproxy ? 1 : 0
  statement_id  = "AllowSNSInvoke"
  action        = "lambda:InvokeFunction"
  function_name = aws_lambda_function.scale_from_zero_worker[0].function_name
  principal     = "sns.amazonaws.com"
  source_arn    = aws_sns_topic.scale_from_zero[0].arn
}

resource "aws_autoscaling_notification" "scale_from_zero" {
  count       = !var.haproxy ? 1 : 0
  group_names = [aws_autoscaling_group.iris.name]
  topic_arn   = aws_sns_topic.scale_from_zero[0].arn

  notifications = [
    "autoscaling:EC2_INSTANCE_TERMINATE",
  ]
}

# ---- IAM (shared role for both Lambdas) ----

resource "aws_iam_role" "scale_from_zero" {
  count = !var.haproxy ? 1 : 0
  name  = replace("${var.hostname_prefix}-${var.deployment_name != "1" ? var.deployment_name : var.instance_type}-${data.aws_region.current.region}-scale-from-zero-role", ".", "")

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Action    = "sts:AssumeRole"
      Effect    = "Allow"
      Principal = { Service = "lambda.amazonaws.com" }
    }]
  })

  tags = local.merged_tags
}

resource "aws_iam_role_policy" "scale_from_zero" {
  count = !var.haproxy ? 1 : 0
  name  = "scale-from-zero-policy"
  role  = aws_iam_role.scale_from_zero[0].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"]
        Resource = "arn:aws:logs:*:*:*"
      },
      {
        Effect   = "Allow"
        Action   = ["autoscaling:DescribeAutoScalingGroups", "autoscaling:UpdateAutoScalingGroup"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = [
          "elasticloadbalancing:DescribeRules",
          "elasticloadbalancing:ModifyRule",
          "elasticloadbalancing:DescribeTargetHealth",
          "elasticloadbalancing:ModifyTargetGroup"
        ]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["lambda:InvokeFunction"]
        Resource = "*"
      }
    ]
  })
}
