# sg-rule-scheduler

Closes a load balancer overnight by removing ingress rules from its security group on a
schedule and adding them back in the morning.

It uses EventBridge Scheduler calling the EC2 API directly, so there is no Lambda: the
module creates one IAM role and one schedule per action and port (four by default).

## Usage

```hcl
module "lb_night_close" {
  source = "git::https://github.com/softwarebrauerei/sg-rule-scheduler.git?ref=v1.0.0"

  security_group_id = aws_security_group.lb.id
}
```

Defaults: ports 80 and 443 from `0.0.0.0/0`, closed at 23:00 and reopened at 05:00
Europe/Zurich. Everything is overridable:

```hcl
module "lb_night_close" {
  source = "git::https://github.com/softwarebrauerei/sg-rule-scheduler.git?ref=v1.0.0"

  security_group_id = aws_security_group.lb.id
  close_schedule    = "cron(0 23 * * ? *)"
  open_schedule     = "cron(0 5 * * ? *)"
  timezone          = "Europe/Zurich"
  ports             = [80, 443]
  cidr_blocks       = ["0.0.0.0/0"]
  ipv6_cidr_blocks  = ["::/0"]
}
```

## Things to know

- **Do not manage the same rules in Terraform.** If the 80/443 rules are also declared as
  Terraform resources, a `terraform apply` at night sees them missing and reopens the load
  balancer. Take them out of your configuration without deleting them:

  ```hcl
  removed {
    from = aws_vpc_security_group_ingress_rule.https

    lifecycle {
      destroy = false
    }
  }
  ```

  For inline `ingress` blocks on `aws_security_group`, use
  `lifecycle { ignore_changes = [ingress] }` instead.

- **The rules must match exactly.** A rule is identified by protocol, port and source
  range. If the existing rule uses a different source than `cidr_blocks` /
  `ipv6_cidr_blocks`, the nightly removal fails and the port stays open.

- **The module does not create the rules at apply time.** They have to exist already, or
  they appear at the next `open_schedule`.

- **Open connections are not cut at once.** Security groups track connections, so
  requests already in flight at closing time can finish. New connections are refused.

- **Failures are silent.** A failed call is retried for up to an hour and then dropped.
  Check the `AuthorizeSecurityGroupIngress` / `RevokeSecurityGroupIngress` events in
  CloudTrail if a port is in the wrong state.
