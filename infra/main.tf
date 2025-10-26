terraform {
  required_version = ">= 1.0"
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = "~> 3.5"
    }
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
  }
  
  backend "s3" {
    # Configure with: terraform init -backend-config="backend-config.tfvars"
    # bucket = "leotardlab-terraform-state"
    # key    = "terraform.tfstate"
    # region = "us-east-1"
  }
}

provider "aws" {
  region = var.aws_region
}

variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Environment name"
  type        = string
  default     = "dev"
}

variable "domain_name" {
  description = "Domain name for the application"
  type        = string
  default     = "leotardlab.com"
}

variable "app_domain" {
  description = "App subdomain"
  type        = string
  default     = "app"
}

variable "api_domain" {
  description = "API subdomain"
  type        = string
  default     = "api"
}

variable "create_vpc" {
  description = "Create VPC resources"
  type        = bool
  default     = true
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "app_runner_cpu" {
  description = "App Runner CPU units"
  type        = string
  default     = "1 vCPU"
}

variable "app_runner_memory" {
  description = "App Runner memory"
  type        = string
  default     = "2 GB"
}

data "aws_availability_zones" "available" {
  state = "available"
}

data "aws_caller_identity" "current" {}

# Random password for RDS
resource "random_password" "db_password" {
  length  = 16
  special = false
}

# Store RDS password in Secrets Manager
resource "aws_secretsmanager_secret" "db_password" {
  name = "leotardlab/${var.environment}/db-password"
}

resource "aws_secretsmanager_secret_version" "db_password" {
  secret_id     = aws_secretsmanager_secret.db_password.id
  secret_string = random_password.db_password.result
}

# VPC Module
module "vpc" {
  source = "./modules/vpc"
  
  vpc_cidr           = "10.0.0.0/16"
  availability_zones = slice(data.aws_availability_zones.available.names, 0, 2)
  environment        = var.environment
}

# Database Module
module "database" {
  source = "./modules/database"
  
  vpc_id                 = module.vpc.vpc_id
  private_subnet_ids     = module.vpc.private_subnet_ids
  environment            = var.environment
  db_instance_class      = var.db_instance_class
  db_username            = "postgres"
  db_password_secret_arn = aws_secretsmanager_secret.db_password.arn
  
  depends_on = [module.vpc]
}

# TODO: Add additional modules as they are created
# module "app_runner" { ... }
# module "frontend" { ... }
# module "auth" { ... }
# module "assets" { ... }
# module "monitoring" { ... }

# Outputs
output "vpc_id" {
  description = "VPC ID"
  value       = var.create_vpc ? module.vpc.vpc_id : ""
}

output "db_endpoint" {
  description = "RDS endpoint"
  value       = var.create_vpc ? module.database.db_endpoint : ""
}

output "app_runner_url" {
  description = "App Runner service URL"
  value       = ""  # TODO: module.app_runner.service_url
}

output "cloudfront_domain" {
  description = "CloudFront distribution domain"
  value       = ""  # TODO: module.frontend.cloudfront_domain
}

output "cognito_user_pool_id" {
  description = "Cognito User Pool ID"
  value       = ""  # TODO: module.auth.user_pool_id
}

output "cognito_client_id" {
  description = "Cognito App Client ID"
  value       = ""  # TODO: module.auth.client_id
}

output "assets_bucket" {
  description = "S3 bucket for assets"
  value       = ""  # TODO: module.assets.bucket_name
}

output "db_secret_arn" {
  description = "RDS password secret ARN"
  value       = aws_secretsmanager_secret.db_password.arn
}
