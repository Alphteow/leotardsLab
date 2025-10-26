variable "vpc_id" {
  description = "VPC ID"
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs"
  type        = list(string)
}

variable "environment" {
  description = "Environment name"
  type        = string
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t4g.micro"
}

variable "db_username" {
  description = "Database master username"
  type        = string
  default     = "postgres"
}

variable "db_password_secret_arn" {
  description = "ARN of secret storing database password"
  type        = string
}

variable "allowed_cidr_blocks" {
  description = "CIDR blocks allowed to access database"
  type        = list(string)
  default     = []
}

resource "aws_db_subnet_group" "main" {
  name       = "leotardlab-${var.environment}-db-subnet-group"
  subnet_ids = var.private_subnet_ids

  tags = {
    Name        = "leotardlab-${var.environment}-db-subnet-group"
    Environment = var.environment
  }
}

resource "aws_security_group" "rds" {
  name        = "leotardlab-${var.environment}-rds-sg"
  description = "Security group for RDS PostgreSQL"
  vpc_id      = var.vpc_id

  ingress {
    description     = "PostgreSQL from VPC"
    from_port       = 5432
    to_port         = 5432
    protocol        = "tcp"
    security_groups = [aws_security_group.app_runner.id]
  }

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "leotardlab-${var.environment}-rds-sg"
    Environment = var.environment
  }
}

resource "aws_security_group" "app_runner" {
  name        = "leotardlab-${var.environment}-app-runner-sg"
  description = "Security group for App Runner"
  vpc_id      = var.vpc_id

  egress {
    description = "Allow all outbound"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = {
    Name        = "leotardlab-${var.environment}-app-runner-sg"
    Environment = var.environment
  }
}

resource "aws_db_parameter_group" "main" {
  name   = "leotardlab-${var.environment}-postgres15"
  family = "postgres15"

  tags = {
    Name        = "leotardlab-${var.environment}-postgres15"
    Environment = var.environment
  }
}

resource "aws_db_instance" "main" {
  identifier             = "leotardlab-${var.environment}"
  engine                 = "postgres"
  engine_version         = "15.4"
  instance_class         = var.db_instance_class
  allocated_storage      = 20
  max_allocated_storage  = 100
  storage_type           = "gp3"
  storage_encrypted      = true
  
  db_name  = "leotardlab"
  username = var.db_username
  password = "dummy"  # Will be overridden by Secrets Manager
  
  vpc_security_group_ids = [aws_security_group.rds.id]
  db_subnet_group_name   = aws_db_subnet_group.main.name
  parameter_group_name   = aws_db_parameter_group.main.name
  
  backup_retention_period = 7
  backup_window          = "03:00-04:00"
  maintenance_window     = "mon:04:00-mon:05:00"
  
  enabled_cloudwatch_logs_exports = ["postgresql", "upgrade"]
  
  auto_minor_version_upgrade = true
  deletion_protection        = false
  skip_final_snapshot        = true
  publicly_accessible        = false
  
  tags = {
    Name        = "leotardlab-${var.environment}-database"
    Environment = var.environment
  }
}

output "db_endpoint" {
  description = "RDS instance endpoint"
  value       = aws_db_instance.main.endpoint
}

output "db_port" {
  description = "RDS instance port"
  value       = aws_db_instance.main.port
}

output "db_name" {
  description = "Database name"
  value       = aws_db_instance.main.db_name
}

output "app_runner_security_group_id" {
  description = "App Runner security group ID"
  value       = aws_security_group.app_runner.id
}

output "database_url" {
  description = "Database connection URL"
  value       = "postgresql://${var.db_username}:dummy@${aws_db_instance.main.endpoint}/${aws_db_instance.main.db_name}"
  sensitive   = true
}
