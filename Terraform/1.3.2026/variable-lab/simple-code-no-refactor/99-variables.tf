variable "region" {
  description = "provider region"
  type        = string
  default     = "us-west-2"
}

# improve if we have time
variable "common_tags" {
  description = "tags for all resources with aws provider"
  type        = map(string)
  default = {
    ManagedBy = "Terraform"
    Team      = "Platform"
  }
}

variable "project_name" {
  description = "The name for this project and prefix to  all resources"
  type        = string
  default     = "terraform-vars-lab"
}

variable "env" {
  description = "env that this infrastructure is for; accetable values are dev, test, prod"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "test", "prod"], var.env)
    error_message = "The environment must be one of: dev, test, or prod."
  }
}

################################ Network Variables ################################
variable "cidr_block" {
  description = "VPC CIDR Block"
  type        = string
  default     = "10.20.0.0/16"
}

variable "dns_hostnames" {
  description = "boolean for private dns hostnames"
  type        = bool
  default     = true
}

variable "dns_support" {
  description = "boolean for private dns support"
  type        = bool
  default     = true
}

variable "subnet_cidr" {
  description = "the public subnet cider ranges"
  type        = list(string)
  default     = ["10.20.1.0/24", "10.20.2.0/24", "10.20.3.0/24"]
}


######################## security group variables #####################

variable "http_ingress_rule" {
  description = "demo for object data type for http ingress in SG"
  type = object({
    cidr        = string
    port        = number
    description = string
  })
  default = {
    cidr        = "0.0.0.0/0"
    description = "HTTP ingress rule"
    port        = 80
  }
}
variable "ssh_ingress_rule" {
  description = "demo for object data type for ssh ingress in SG"
  type = object({
    cidr        = string
    port        = number
    description = string
  })
  default = {
    cidr        = "10.10.0.0/16"
    description = "SSH ingress rule"
    port        = 22
  }
}

########################## EC2 Variables ##############################
variable "ebs_volume_size" {
  description = "root EBS volume size in GB"
  type        = number
  default     = 20

  validation {
    condition     = var.ebs_volume_size >= 20
    error_message = "EBS volume must be at least 20 GB"
  }
}
