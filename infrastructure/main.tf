# Multi-Cloud Infrastructure Setup
# This configuration sets up free-tier resources across AWS, Azure, and GCP
# Optimized for zero-cost deployment using free tier offerings

terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 3.0"
    }
    google = {
      source  = "hashicorp/google"
      version = "~> 4.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "~> 2.0"
    }
  }
}

# AWS Provider Configuration
provider "aws" {
  region = var.aws_region
  
  default_tags {
    tags = {
      Project     = "MultiCloud-PFE"
      Environment = "Development"
      ManagedBy   = "Terraform"
      Owner       = "CloudEngineer"
    }
  }
}

# Azure Provider Configuration
provider "azurerm" {
  features {}
  
  subscription_id = var.azure_subscription_id
  tenant_id       = var.azure_tenant_id
  client_id       = var.azure_client_id
  client_secret   = var.azure_client_secret
}

# Google Cloud Provider Configuration
provider "google" {
  project = var.gcp_project_id
  region  = var.gcp_region
  zone    = var.gcp_zone
}

# Local variables for consistent naming
locals {
  project_name = "multicloud-pfe"
  environment  = "dev"
  
  # Common tags across all providers
  common_tags = {
    Project     = local.project_name
    Environment = local.environment
    ManagedBy   = "Terraform"
    Owner       = "CloudEngineer"
    Purpose     = "PFE-Project"
  }
}

# =============================================================================
# AWS RESOURCES (Free Tier)
# =============================================================================

# VPC for AWS
resource "aws_vpc" "main" {
  cidr_block           = "10.0.0.0/16"
  enable_dns_hostnames = true
  enable_dns_support   = true
  
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-vpc"
  })
}

# Internet Gateway
resource "aws_internet_gateway" "main" {
  vpc_id = aws_vpc.main.id
  
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-igw"
  })
}

# Public Subnet
resource "aws_subnet" "public" {
  vpc_id                  = aws_vpc.main.id
  cidr_block              = "10.0.1.0/24"
  availability_zone       = "${var.aws_region}a"
  map_public_ip_on_launch = true
  
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-public-subnet"
  })
}

# Route Table
resource "aws_route_table" "public" {
  vpc_id = aws_vpc.main.id
  
  route {
    cidr_block = "0.0.0.0/0"
    gateway_id = aws_internet_gateway.main.id
  }
  
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-public-rt"
  })
}

# Route Table Association
resource "aws_route_table_association" "public" {
  subnet_id      = aws_subnet.public.id
  route_table_id = aws_route_table.public.id
}

# Security Group for EC2 instances
resource "aws_security_group" "ec2" {
  name_prefix = "${local.project_name}-ec2-"
  vpc_id      = aws_vpc.main.id
  
  # SSH access
  ingress {
    from_port   = 22
    to_port     = 22
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  # HTTP access
  ingress {
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  # HTTPS access
  ingress {
    from_port   = 443
    to_port     = 443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  # Kubernetes ports
  ingress {
    from_port   = 6443
    to_port     = 6443
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  # All outbound traffic
  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }
  
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-ec2-sg"
  })
}

# EC2 Instance (Free Tier - t2.micro)
resource "aws_instance" "demo" {
  ami                    = var.aws_ami_id
  instance_type          = "t2.micro"
  subnet_id              = aws_subnet.public.id
  vpc_security_group_ids = [aws_security_group.ec2.id]
  key_name               = aws_key_pair.demo.key_name
  
  user_data = base64encode(templatefile("${path.module}/scripts/aws-init.sh", {
    project_name = local.project_name
  }))
  
  tags = merge(local.common_tags, {
    Name = "${local.project_name}-demo-instance"
  })
  
  # Free tier constraints
  lifecycle {
    ignore_changes = [
      ami,
      instance_type
    ]
  }
}

# Key Pair for SSH access
resource "aws_key_pair" "demo" {
  key_name   = "${local.project_name}-key"
  public_key = file("${path.module}/keys/id_rsa.pub")
}

# =============================================================================
# AZURE RESOURCES (Free Tier)
# =============================================================================

# Resource Group
resource "azurerm_resource_group" "main" {
  name     = "${local.project_name}-rg"
  location = var.azure_location
  
  tags = local.common_tags
}

# Virtual Network
resource "azurerm_virtual_network" "main" {
  name                = "${local.project_name}-vnet"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  address_space       = ["10.1.0.0/16"]
  
  tags = local.common_tags
}

# Subnet
resource "azurerm_subnet" "main" {
  name                 = "${local.project_name}-subnet"
  resource_group_name  = azurerm_resource_group.main.name
  virtual_network_name = azurerm_virtual_network.main.name
  address_prefixes     = ["10.1.1.0/24"]
}

# Public IP
resource "azurerm_public_ip" "main" {
  name                = "${local.project_name}-pip"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  allocation_method   = "Dynamic"
  
  tags = local.common_tags
}

# Network Security Group
resource "azurerm_network_security_group" "main" {
  name                = "${local.project_name}-nsg"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  
  security_rule {
    name                       = "SSH"
    priority                   = 1001
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
  
  security_rule {
    name                       = "HTTP"
    priority                   = 1002
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
  
  security_rule {
    name                       = "HTTPS"
    priority                   = 1003
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "443"
    source_address_prefix      = "*"
    destination_address_prefix = "*"
  }
  
  tags = local.common_tags
}

# Network Interface
resource "azurerm_network_interface" "main" {
  name                = "${local.project_name}-nic"
  location            = azurerm_resource_group.main.location
  resource_group_name = azurerm_resource_group.main.name
  
  ip_configuration {
    name                          = "internal"
    subnet_id                     = azurerm_subnet.main.id
    private_ip_address_allocation = "Dynamic"
    public_ip_address_id          = azurerm_public_ip.main.id
  }
}

# Network Interface Security Group Association
resource "azurerm_network_interface_security_group_association" "main" {
  network_interface_id      = azurerm_network_interface.main.id
  network_security_group_id = azurerm_network_security_group.main.id
}

# Virtual Machine (Free Tier - B1s)
resource "azurerm_linux_virtual_machine" "demo" {
  name                = "${local.project_name}-vm"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  size                = "B1s"
  admin_username      = "azureuser"
  
  network_interface_ids = [
    azurerm_network_interface.main.id,
  ]
  
  admin_ssh_key {
    username   = "azureuser"
    public_key = file("${path.module}/keys/id_rsa.pub")
  }
  
  os_disk {
    caching              = "ReadWrite"
    storage_account_type = "Standard_LRS"
  }
  
  source_image_reference {
    publisher = "Canonical"
    offer     = "UbuntuServer"
    sku       = "18.04-LTS"
    version   = "latest"
  }
  
  custom_data = base64encode(templatefile("${path.module}/scripts/azure-init.sh", {
    project_name = local.project_name
  }))
  
  tags = local.common_tags
}

# =============================================================================
# GOOGLE CLOUD RESOURCES (Free Tier)
# =============================================================================

# VPC Network
resource "google_compute_network" "main" {
  name                    = "${local.project_name}-vpc"
  auto_create_subnetworks = false
  
  labels = local.common_tags
}

# Subnet
resource "google_compute_subnetwork" "main" {
  name          = "${local.project_name}-subnet"
  ip_cidr_range = "10.2.1.0/24"
  network       = google_compute_network.main.id
  region        = var.gcp_region
}

# Firewall Rule
resource "google_compute_firewall" "main" {
  name    = "${local.project_name}-firewall"
  network = google_compute_network.main.name
  
  allow {
    protocol = "tcp"
    ports    = ["22", "80", "443", "6443"]
  }
  
  source_ranges = ["0.0.0.0/0"]
  
  labels = local.common_tags
}

# Compute Instance (Free Tier - e2-micro)
resource "google_compute_instance" "demo" {
  name         = "${local.project_name}-instance"
  machine_type = "e2-micro"
  zone         = var.gcp_zone
  
  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-1804-lts"
      size  = 10
    }
  }
  
  network_interface {
    subnetwork = google_compute_subnetwork.main.id
    access_config {
      // Ephemeral public IP
    }
  }
  
  metadata = {
    ssh-keys = "ubuntu:${file("${path.module}/keys/id_rsa.pub")}"
  }
  
  metadata_startup_script = templatefile("${path.module}/scripts/gcp-init.sh", {
    project_name = local.project_name
  })
  
  labels = local.common_tags
}

# =============================================================================
# OUTPUTS
# =============================================================================

output "aws_instance_public_ip" {
  description = "Public IP of AWS instance"
  value       = aws_instance.demo.public_ip
}

output "azure_vm_public_ip" {
  description = "Public IP of Azure VM"
  value       = azurerm_public_ip.main.ip_address
}

output "gcp_instance_external_ip" {
  description = "External IP of GCP instance"
  value       = google_compute_instance.demo.network_interface[0].access_config[0].nat_ip
}

output "project_summary" {
  description = "Summary of deployed infrastructure"
  value = {
    project_name = local.project_name
    environment  = local.environment
    providers    = ["AWS", "Azure", "GCP"]
    instances    = {
      aws   = aws_instance.demo.id
      azure = azurerm_linux_virtual_machine.demo.id
      gcp   = google_compute_instance.demo.id
    }
    total_cost_estimate = "Free Tier (0 USD/month)"
  }
}
