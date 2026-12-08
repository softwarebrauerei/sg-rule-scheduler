variable "security_group_id" {
  description = "ID of the security group whose ingress rules are removed and re-added (the load balancer's security group)."
  type        = string
}

variable "close_schedule" {
  description = "EventBridge Scheduler expression for removing the rules."
  type        = string
  default     = "cron(0 23 * * ? *)"
}

variable "open_schedule" {
  description = "EventBridge Scheduler expression for adding the rules back."
  type        = string
  default     = "cron(0 5 * * ? *)"
}

variable "timezone" {
  description = "IANA timezone the schedules are evaluated in (daylight saving time is handled by AWS)."
  type        = string
  default     = "Europe/Zurich"
}

variable "ports" {
  description = "TCP ports to close and reopen."
  type        = list(number)
  default     = [80, 443]
}

variable "cidr_blocks" {
  description = "IPv4 source ranges of the rules. Must match the existing rules exactly."
  type        = list(string)
  default     = ["0.0.0.0/0"]
}

variable "ipv6_cidr_blocks" {
  description = "IPv6 source ranges of the rules, e.g. [\"::/0\"] for a dualstack load balancer."
  type        = list(string)
  default     = []
}
