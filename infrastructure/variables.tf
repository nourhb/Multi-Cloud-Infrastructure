# =============================================================================
# VARIABLES FOR MULTI-CLOUD INFRASTRUCTURE
# =============================================================================

# AWS Variables
variable "aws_region" {
  description = "AWS region for resources"
  type        = string
  default     = "us-east-1"
  
  validation {
    condition     = can(regex("^[a-z]{2}-[a-z]+-[0-9]+$", var.aws_region))
    error_message = "AWS region must be in the format 'us-east-1'."
  }
}

variable "aws_ami_id" {
  description = "AMI ID for AWS EC2 instance"
  type        = string
  default     = "ami-0c02fb55956c7d316" # Ubuntu 20.04 LTS in us-east-1
  
  validation {
    condition     = can(regex("^ami-[a-z0-9]+$", var.aws_ami_id))
    error_message = "AWS AMI ID must start with 'ami-' followed by alphanumeric characters."
  }
}

# Azure Variables
variable "azure_subscription_id" {
  description = "Azure subscription ID"
  type        = string
  sensitive   = true
  
  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.azure_subscription_id))
    error_message = "Azure subscription ID must be a valid UUID."
  }
}

variable "azure_tenant_id" {
  description = "Azure tenant ID"
  type        = string
  sensitive   = true
  
  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.azure_tenant_id))
    error_message = "Azure tenant ID must be a valid UUID."
  }
}

variable "azure_client_id" {
  description = "Azure client ID (service principal)"
  type        = string
  sensitive   = true
  
  validation {
    condition     = can(regex("^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$", var.azure_client_id))
    error_message = "Azure client ID must be a valid UUID."
  }
}

variable "azure_client_secret" {
  description = "Azure client secret (service principal)"
  type        = string
  sensitive   = true
}

variable "azure_location" {
  description = "Azure region for resources"
  type        = string
  default     = "East US"
  
  validation {
    condition     = contains([
      "East US", "East US 2", "South Central US", "West US 2", 
      "West US 3", "Canada East", "North Europe", "West Europe",
      "France Central", "Germany West Central", "Southeast Asia",
      "East Asia", "Australia East", "Brazil South", "Central India"
    ], var.azure_location)
    error_message = "Azure location must be a valid Azure region."
  }
}

# Google Cloud Variables
variable "gcp_project_id" {
  description = "Google Cloud project ID"
  type        = string
  
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{4,28}[a-z0-9]$", var.gcp_project_id))
    error_message = "GCP project ID must be 6-30 characters, start with a letter, and contain only lowercase letters, numbers, and hyphens."
  }
}

variable "gcp_region" {
  description = "Google Cloud region for resources"
  type        = string
  default     = "us-central1"
  
  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]+$", var.gcp_region))
    error_message = "GCP region must be in the format 'us-central1'."
  }
}

variable "gcp_zone" {
  description = "Google Cloud zone for compute instances"
  type        = string
  default     = "us-central1-a"
  
  validation {
    condition     = can(regex("^[a-z]+-[a-z]+[0-9]+-[a-z]$", var.gcp_zone))
    error_message = "GCP zone must be in the format 'us-central1-a'."
  }
}

# Common Variables
variable "environment" {
  description = "Environment name (dev, staging, prod)"
  type        = string
  default     = "dev"
  
  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "project_name" {
  description = "Project name for resource naming"
  type        = string
  default     = "multicloud-pfe"
  
  validation {
    condition     = can(regex("^[a-z0-9-]+$", var.project_name))
    error_message = "Project name must contain only lowercase letters, numbers, and hyphens."
  }
}

variable "instance_count" {
  description = "Number of instances to create per cloud provider"
  type        = number
  default     = 1
  
  validation {
    condition     = var.instance_count >= 1 && var.instance_count <= 5
    error_message = "Instance count must be between 1 and 5 (free tier limits)."
  }
}

variable "instance_type_aws" {
  description = "AWS instance type (free tier: t2.micro)"
  type        = string
  default     = "t2.micro"
  
  validation {
    condition     = contains(["t2.micro", "t3.micro"], var.instance_type_aws)
    error_message = "AWS instance type must be t2.micro or t3.micro for free tier."
  }
}

variable "instance_type_azure" {
  description = "Azure VM size (free tier: B1s)"
  type        = string
  default     = "B1s"
  
  validation {
    condition     = contains(["B1s", "F1s"], var.instance_type_azure)
    error_message = "Azure VM size must be B1s or F1s for free tier."
  }
}

variable "instance_type_gcp" {
  description = "GCP machine type (free tier: e2-micro)"
  type        = string
  default     = "e2-micro"
  
  validation {
    condition     = contains(["e2-micro", "f1-micro"], var.instance_type_gcp)
    error_message = "GCP machine type must be e2-micro or f1-micro for free tier."
  }
}

variable "disk_size_gb" {
  description = "Disk size in GB for instances"
  type        = number
  default     = 10
  
  validation {
    condition     = var.disk_size_gb >= 8 && var.disk_size_gb <= 30
    error_message = "Disk size must be between 8 and 30 GB for free tier."
  }
}

variable "enable_monitoring" {
  description = "Enable monitoring and logging"
  type        = bool
  default     = true
}

variable "enable_backup" {
  description = "Enable automated backups"
  type        = bool
  default     = false
}

variable "tags" {
  description = "Additional tags for resources"
  type        = map(string)
  default = {
    Purpose     = "PFE-Project"
    Student     = "CloudEngineer"
    University  = "Tunisia"
    Graduation  = "2024"
  }
}

# Network Variables
variable "vpc_cidr_aws" {
  description = "CIDR block for AWS VPC"
  type        = string
  default     = "10.0.0.0/16"
  
  validation {
    condition     = can(cidrhost(var.vpc_cidr_aws, 0))
    error_message = "AWS VPC CIDR must be a valid CIDR block."
  }
}

variable "vpc_cidr_azure" {
  description = "CIDR block for Azure VNet"
  type        = string
  default     = "10.1.0.0/16"
  
  validation {
    condition     = can(cidrhost(var.vpc_cidr_azure, 0))
    error_message = "Azure VNet CIDR must be a valid CIDR block."
  }
}

variable "vpc_cidr_gcp" {
  description = "CIDR block for GCP VPC"
  type        = string
  default     = "10.2.0.0/16"
  
  validation {
    condition     = can(cidrhost(var.vpc_cidr_gcp, 0))
    error_message = "GCP VPC CIDR must be a valid CIDR block."
  }
}

variable "subnet_cidr_aws" {
  description = "CIDR block for AWS subnet"
  type        = string
  default     = "10.0.1.0/24"
  
  validation {
    condition     = can(cidrhost(var.subnet_cidr_aws, 0))
    error_message = "AWS subnet CIDR must be a valid CIDR block."
  }
}

variable "subnet_cidr_azure" {
  description = "CIDR block for Azure subnet"
  type        = string
  default     = "10.1.1.0/24"
  
  validation {
    condition     = can(cidrhost(var.subnet_cidr_azure, 0))
    error_message = "Azure subnet CIDR must be a valid CIDR block."
  }
}

variable "subnet_cidr_gcp" {
  description = "CIDR block for GCP subnet"
  type        = string
  default     = "10.2.1.0/24"
  
  validation {
    condition     = can(cidrhost(var.subnet_cidr_gcp, 0))
    error_message = "GCP subnet CIDR must be a valid CIDR block."
  }
}

# Security Variables
variable "allowed_ssh_cidr" {
  description = "CIDR blocks allowed for SSH access"
  type        = list(string)
  default     = ["0.0.0.0/0"]
  
  validation {
    condition = alltrue([
      for cidr in var.allowed_ssh_cidr : can(cidrhost(cidr, 0))
    ])
    error_message = "All SSH CIDR blocks must be valid CIDR notation."
  }
}

variable "allowed_http_cidr" {
  description = "CIDR blocks allowed for HTTP access"
  type        = list(string)
  default     = ["0.0.0.0/0"]
  
  validation {
    condition = alltrue([
      for cidr in var.allowed_http_cidr : can(cidrhost(cidr, 0))
    ])
    error_message = "All HTTP CIDR blocks must be valid CIDR notation."
  }
}

# Application Variables
variable "app_port" {
  description = "Port for the application"
  type        = number
  default     = 8080
  
  validation {
    condition     = var.app_port >= 1 && var.app_port <= 65535
    error_message = "App port must be between 1 and 65535."
  }
}

variable "app_health_check_path" {
  description = "Health check path for the application"
  type        = string
  default     = "/health"
}

variable "app_startup_timeout" {
  description = "Timeout for application startup in seconds"
  type        = number
  default     = 300
  
  validation {
    condition     = var.app_startup_timeout >= 60 && var.app_startup_timeout <= 1800
    error_message = "App startup timeout must be between 60 and 1800 seconds."
  }
}

# Cost Optimization Variables
variable "enable_spot_instances" {
  description = "Enable spot instances for cost optimization (AWS only)"
  type        = bool
  default     = false
}

variable "enable_auto_scaling" {
  description = "Enable auto scaling for instances"
  type        = bool
  default     = false
}

variable "min_instances" {
  description = "Minimum number of instances for auto scaling"
  type        = number
  default     = 1
  
  validation {
    condition     = var.min_instances >= 1 && var.min_instances <= 3
    error_message = "Minimum instances must be between 1 and 3 for free tier."
  }
}

variable "max_instances" {
  description = "Maximum number of instances for auto scaling"
  type        = number
  default     = 3
  
  validation {
    condition     = var.max_instances >= var.min_instances && var.max_instances <= 5
    error_message = "Maximum instances must be greater than or equal to minimum instances and not exceed 5 for free tier."
  }
}
