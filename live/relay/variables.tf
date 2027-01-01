variable "region" {
  description = "AWS region of the relay. The deploy roles allow only the region they were created for"
  type        = string
  default     = "us-east-1"
  nullable    = false
}

variable "home_public_key" {
  description = "WireGuard public key of the home router"
  type        = string
  nullable    = false
}

variable "ssh_public_key" {
  description = "OpenSSH public key for administration through the tunnel. Null uses the region's default Lightsail key pair"
  type        = string
  default     = null
}

variable "console_ssh_enabled" {
  description = "Opens port 22 to the Lightsail console's browser terminal only, for setup or an emergency"
  type        = bool
  default     = false
  nullable    = false
}

variable "budget_alert_emails" {
  description = "Addresses to warn about Lightsail spending. Empty creates no budget, for accounts that watch spending centrally"
  type        = set(string)
  default     = []
  nullable    = false
}
