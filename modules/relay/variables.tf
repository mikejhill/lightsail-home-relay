variable "create" {
  description = "Controls whether any resource in this module is created"
  type        = bool
  default     = true
  nullable    = false
}

variable "create_key_pair" {
  description = "Controls whether ssh_public_key is imported as a Lightsail key pair. When false, key_pair_name or the region's default key pair is used"
  type        = bool
  default     = false
  nullable    = false
}

variable "create_budget" {
  description = "Controls whether a monthly budget for Lightsail spending is created. It warns by email; it does not stop spending"
  type        = bool
  default     = false
  nullable    = false
}

variable "name" {
  description = "Name of the instance, static IP, key pair, and budget"
  type        = string
  default     = "home-relay"
  nullable    = false

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9-]{1,62}$", var.name))
    error_message = "name must be 2-63 letters, digits, and hyphens, starting with a letter or digit."
  }
}

variable "availability_zone" {
  description = "Availability Zone of the instance, such as us-east-1a. Choose the region closest to home, because all traffic passes through both"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9][a-z]$", var.availability_zone))
    error_message = "availability_zone must look like us-east-1a."
  }
}

variable "blueprint_id" {
  description = "Lightsail operating system image. The setup script supports Debian 13"
  type        = string
  default     = "debian_13"
  nullable    = false

  validation {
    condition     = startswith(var.blueprint_id, "debian_")
    error_message = "blueprint_id must be a Debian blueprint, such as debian_13."
  }
}

variable "bundle_id" {
  description = "Lightsail plan. nano_3_0 is the smallest Linux plan with a public IPv4 address"
  type        = string
  default     = "nano_3_0"
  nullable    = false

  validation {
    condition     = can(regex("^(nano|micro|small|medium)_[0-9]+_[0-9]+$", var.bundle_id))
    error_message = "bundle_id must be a Linux plan with public IPv4, from nano to medium, such as nano_3_0."
  }
}

variable "home_public_key" {
  description = "WireGuard public key of the home router"
  type        = string
  nullable    = false

  validation {
    condition     = can(regex("^[A-Za-z0-9+/]{42}[AEIMQUYcgkosw048]=$", var.home_public_key))
    error_message = "home_public_key must be a WireGuard public key: 44 base64 characters ending in =."
  }
}

variable "wireguard_port" {
  description = "Public UDP port the relay listens on for the home router's tunnel"
  type        = number
  default     = 51820
  nullable    = false

  validation {
    condition     = var.wireguard_port >= 1024 && var.wireguard_port <= 65535 && floor(var.wireguard_port) == var.wireguard_port
    error_message = "wireguard_port must be a whole number from 1024 to 65535."
  }
}

variable "tunnel_cidr" {
  description = "Private /30 network of the tunnel. The relay takes the first address and the home router the second. It must not overlap a network at home"
  type        = string
  default     = "10.77.0.0/30"
  nullable    = false

  validation {
    condition     = can(cidrhost(var.tunnel_cidr, 2)) && can(regex("^(10|172\\.(1[6-9]|2[0-9]|3[01])|192\\.168)\\..*/30$", var.tunnel_cidr))
    error_message = "tunnel_cidr must be a private IPv4 /30, such as 10.77.0.0/30."
  }
}

variable "reboot_time" {
  description = "Time of day, in UTC, when the relay may restart to finish a security update"
  type        = string
  default     = "08:30"
  nullable    = false

  validation {
    condition     = can(regex("^([01][0-9]|2[0-3]):[0-5][0-9]$", var.reboot_time))
    error_message = "reboot_time must be a 24-hour time, such as 08:30."
  }
}

variable "console_ssh_enabled" {
  description = "Opens port 22 to the Lightsail console's browser terminal only. Turn it on to read the relay's public key or for an emergency, then off"
  type        = bool
  default     = false
  nullable    = false
}

variable "ssh_public_key" {
  description = "OpenSSH public key for administration through the tunnel. Required when create_key_pair is true"
  type        = string
  default     = null

  validation {
    condition     = !var.create_key_pair || can(regex("^(ssh-ed25519|ssh-rsa) [A-Za-z0-9+/]+={0,3}( .*)?$", var.ssh_public_key))
    error_message = "ssh_public_key must be an ssh-ed25519 or ssh-rsa public key when create_key_pair is true."
  }
}

variable "key_pair_name" {
  description = "Existing Lightsail key pair to use when create_key_pair is false. Null uses the region's default key pair"
  type        = string
  default     = null

  validation {
    condition     = var.key_pair_name == null || !var.create_key_pair
    error_message = "key_pair_name must be null when create_key_pair is true."
  }
}

variable "budget_limit_usd" {
  description = "Monthly Lightsail spending, in US dollars, above which the budget warns"
  type        = number
  default     = 7
  nullable    = false

  validation {
    condition     = var.budget_limit_usd > 0
    error_message = "budget_limit_usd must be above 0."
  }
}

variable "budget_alert_emails" {
  description = "Addresses the budget warns. Required when create_budget is true. They are stored in the Terraform state"
  type        = set(string)
  default     = []
  nullable    = false

  validation {
    condition     = !var.create_budget || (length(var.budget_alert_emails) >= 1 && length(var.budget_alert_emails) <= 10)
    error_message = "budget_alert_emails needs 1 to 10 addresses when create_budget is true."
  }

  validation {
    condition     = alltrue([for email in var.budget_alert_emails : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", email))])
    error_message = "budget_alert_emails must hold email addresses."
  }
}

variable "tags" {
  description = "Tags added to every resource that supports them. Lightsail static IPs take none through Terraform"
  type        = map(string)
  default     = {}
  nullable    = false
}
