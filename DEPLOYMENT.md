# LeotardLab Deployment Guide

## Prerequisites

1. AWS Account with administrative access
2. AWS CLI installed and configured
3. Terraform >= 1.0 installed
4. Docker installed
5. Domain name (optional)
6. Black Forest Labs API key
7. Stripe account
8. GitHub repository

## Phase 1: Pre-Deployment Setup

### 1. Create AWS Secrets

```bash
# BFL API Key
aws secretsmanager create-secret \
  --name leotardlab/dev/bfl-api-key \
  --secret-string "YOUR_BFL_API_KEY" \
  --region us-east-1

# Stripe Secret Key
aws secretsmanager create-secret \
  --name leotardlab/dev/stripe-secret-key \
  --secret-string "sk_test_YOUR_STRIPE_KEY" \
  --region us-east-1

# Stripe Webhook Secret (create after webhook setup)
aws secretsmanager create-secret \
  --name leotardlab/dev/stripe-webhook-secret \
  --secret-string "whsec_YOUR_WEBHOOK_SECRET" \
  --region us-east-1
```

### 2. Configure Terraform State Backend (Optional)

```bash
# Create S3 bucket for Terraform state
aws s3 mb s3://leotardlab-terraform-state --region us-east-1
aws s3api put-bucket-versioning \
  --bucket leotardlab-terraform-state \
  --versioning-configuration Status=Enabled

# Create DynamoDB table for state locking
aws dynamodb create-table \
  --table-name leotardlab-terraform-locks \
  --attribute-definitions AttributeName=LockID,AttributeType=S \
  --key-schema AttributeName=LockID,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST
```

### 3. Update Infrastructure Variables

Edit `infra/dev.tfvars`:

```hcl
aws_region = "us-east-1"
environment = "dev"
domain_name = "leotardlab.com"
app_domain = "app"
api_domain = "api"
db_instance_class = "db.t4g.micro"
app_runner_cpu = "1 vCPU"
app_runner_memory = "2 GB"
```

## Phase 2: Infrastructure Deployment

### 1. Initialize Terraform

```bash
cd infra
terraform init -backend-config=backend-config.tfvars
```

### 2. Review Infrastructure Plan

```bash
terraform plan -var-file=dev.tfvars
```

### 3. Apply Infrastructure

```bash
terraform apply -var-file=dev.tfvars
```

This creates:
- VPC with public/private subnets
- RDS PostgreSQL database
- ECR repository for backend
- App Runner service
- S3 buckets for frontend and assets
- CloudFront distribution
- Cognito User Pool
- Secrets for configuration
- VPC Connector for App Runner to RDS
- Security groups and IAM roles
- CloudWatch alarms

### 4. Save Terraform Outputs

```bash
terraform output > ../terraform-outputs.txt
```

Important outputs:
- `cloudfront_domain`
- `app_runner_url`
- `cognito_user_pool_id`
- `cognito_client_id`
- `db_endpoint`
- `assets_bucket`

## Phase 3: Configure Cognito

### 1. Update Cognito Callback URLs

In AWS Console → Cognito → User Pools:

1. Select your user pool
2. Go to "App integration" → "App client settings"
3. Add callback URLs:
   - `http://localhost:5173`
   - `https://app.leotardlab.com`
4. Add sign-out URLs:
   - `http://localhost:5173`
   - `https://app.leotardlab.com`

### 2. Configure Hosted UI Domain

1. In Cognito, go to "App integration" → "Domain"
2. Create a Cognito domain or use custom domain
3. Note the domain for frontend configuration

## Phase 4: Configure Stripe

### 1. Create Products and Prices

In Stripe Dashboard:

1. Create product: "LeotardLab Pro"
2. Set price: $29/month (or your price)
3. Note the Price ID

### 2. Add Price ID to Secrets

```bash
aws secretsmanager put-secret-value \
  --secret-id leotardlab/dev/stripe-price-ids \
  --secret-string '{"PRO":"price_xxxxx"}' \
  --region us-east-1
```

### 3. Set Up Webhook

1. In Stripe Dashboard → Developers → Webhooks
2. Add endpoint: `https://api.leotardlab.com/api/stripe/webhook`
3. Select events:
   - `customer.subscription.created`
   - `customer.subscription.updated`
   - `customer.subscription.deleted`
   - `checkout.session.completed`
   - `invoice.payment_succeeded`
   - `invoice.payment_failed`
4. Copy webhook signing secret
5. Update secret:

```bash
aws secretsmanager put-secret-value \
  --secret-id leotardlab/dev/stripe-webhook-secret \
  --secret-string "whsec_xxxxx" \
  --region us-east-1
```

## Phase 5: Deploy Backend

### 1. Create Database Migrations

```bash
cd app/backend

# Create migration
alembic revision --autogenerate -m "Initial schema"

# Edit migration file if needed
# Then run migration locally to test
DATABASE_URL="postgresql://user:pass@localhost/leotardlab" alembic upgrade head
```

### 2. Build and Push Docker Image

```bash
# Login to ECR
aws ecr get-login-password --region us-east-1 | \
  docker login --username AWS --password-stdin \
  $(aws sts get-caller-identity --query Account --output text).dkr.ecr.us-east-1.amazonaws.com

# Build image
docker build -t leotardlab-backend .

# Tag and push
ECR_URI=$(terraform output -raw ecr_repository_uri -state=../infra/terraform.tfstate)
docker tag leotardlab-backend:latest $ECR_URI:latest
docker push $ECR_URI:latest
```

### 3. Deploy App Runner Service

Terraform already creates the service. To update:

```bash
# Trigger new deployment
aws apprunner start-deployment \
  --service-arn $(terraform output -raw app_runner_service_arn)
```

### 4. Run Database Migrations

```bash
# Get database endpoint
DB_ENDPOINT=$(terraform output -raw db_endpoint)

# Temporarily allow inbound from your IP
# Update security group temporarily

# Run migrations
cd app/backend
DATABASE_URL="postgresql://postgres:password@$DB_ENDPOINT/leotardlab" \
  alembic upgrade head

# Or use a migration script in App Runner
```

## Phase 6: Deploy Frontend

### 1. Configure Environment Variables

Create `app/frontend/.env.production`:

```env
VITE_API_URL=https://api.leotardlab.com
VITE_COGNITO_USER_POOL_ID=us-east-1_xxxxx
VITE_COGNITO_CLIENT_ID=xxxxx
VITE_COGNITO_REGION=us-east-1
VITE_STRIPE_PUBLISHABLE_KEY=pk_test_xxxxx
```

### 2. Build Frontend

```bash
cd app/frontend
npm install
npm run build
```

### 3. Deploy to S3

```bash
# Get bucket name from Terraform
BUCKET=$(terraform output -raw frontend_bucket)

# Sync to S3
aws s3 sync dist/ s3://$BUCKET/ --delete

# Invalidate CloudFront
CF_ID=$(terraform output -raw cloudfront_distribution_id)
aws cloudfront create-invalidation \
  --distribution-id $CF_ID \
  --paths "/*"
```

## Phase 7: Configure DNS (Optional)

### 1. Create Route 53 Records

```bash
# Get CloudFront domain
CF_DOMAIN=$(terraform output -raw cloudfront_domain)

# Get App Runner custom domain (after attaching)
APP_DOMAIN="api.leotardlab.com"

# Create A/AAAA records via Route 53 Console
# CloudFront: CNAME to CloudFront domain
# App Runner: CNAME to App Runner domain
```

### 2. Request ACM Certificates

```bash
# Request certificate for app.leotardlab.com
aws acm request-certificate \
  --domain-name app.leotardlab.com \
  --validation-method DNS \
  --region us-east-1

# Request certificate for api.leotardlab.com (regional)
aws acm request-certificate \
  --domain-name api.leotardlab.com \
  --validation-method DNS \
  --region us-east-1
```

### 3. Validate Certificates

1. Add DNS validation records to Route 53
2. Wait for validation
3. Attach certificates to CloudFront and App Runner

## Phase 8: Set Up CI/CD

### 1. Configure GitHub Secrets

In GitHub → Settings → Secrets:

- `AWS_ACCESS_KEY_ID`
- `AWS_SECRET_ACCESS_KEY`
- `AWS_REGION`
- `ECR_REGISTRY`
- `STRIPE_SECRET_KEY`
- `BFL_API_KEY`

### 2. Create GitHub Actions Workflows

See `.github/workflows/*.yml` for workflow files.

### 3. Test CI/CD

```bash
git add .
git commit -m "Initial deployment"
git push origin main
```

Workflows should:
1. Run Terraform plan on PR
2. Build and deploy on merge
3. Run tests
4. Deploy to App Runner and S3

## Phase 9: Verify Deployment

### 1. Health Checks

```bash
# Frontend
curl https://app.leotardlab.com

# Backend
curl https://api.leotardlab.com/health

# Should return: {"status":"healthy"}
```

### 2. Test Authentication

1. Visit frontend URL
2. Click "Sign In"
3. Create account via Cognito Hosted UI
4. Verify JWT tokens in browser DevTools

### 3. Test Image Generation

1. Upload a leotard image
2. Enter prompt for modification
3. Check generation completes and image is saved to S3

### 4. Test Payments

1. Go to pricing page
2. Click "Upgrade to Pro"
3. Complete Stripe Checkout
4. Verify subscription in Stripe dashboard
5. Check user plan updated in database

### 5. Check Monitoring

In CloudWatch:
- Check logs for errors
- Verify alarms are created
- Check metrics are being collected

## Phase 10: Post-Deployment

### 1. Configure SES for Email

```bash
# Verify domain
aws ses verify-domain-identity --domain leotardlab.com

# Add DNS records from response

# Move out of sandbox (request production access)
aws ses put-account-sending-enabled --enabled true
```

### 2. Set Up Daily Credit Reset

EventBridge rule and Lambda function are created by Terraform.

### 3. Configure Custom Domain for Cognito

1. Request SSL certificate
2. Create CloudFront distribution for Cognito domain
3. Update Cognito User Pool with custom domain

### 4. Enable Monitoring and Alerts

1. Configure SNS topics for alarms
2. Set up email/SMS notifications
3. Create custom dashboards in CloudWatch

### 5. Security Hardening

1. Enable AWS WAF on CloudFront
2. Configure rate limiting on API
3. Enable CloudTrail
4. Configure GuardDuty
5. Review IAM roles and policies
6. Enable MFA for admin access

## Troubleshooting

### App Runner Issues

```bash
# Check service status
aws apprunner describe-service --service-arn <arn>

# View logs
aws logs tail /aws/apprunner/leotardlab-dev/service --follow

# Check build logs
aws logs describe-log-streams \
  --log-group-name /aws/apprunner/leotardlab-dev/service
```

### Database Connection Issues

```bash
# Test connectivity
psql -h <db-endpoint> -U postgres -d leotardlab

# Check security groups
aws ec2 describe-security-groups --filters Name=vpc-id,Values=<vpc-id>
```

### CloudFront Not Updating

```bash
# Force invalidation
aws cloudfront create-invalidation \
  --distribution-id <cf-id> \
  --paths "/*"
```

## Rollback

To rollback deployment:

```bash
# Backend: Deploy previous Docker image tag
docker push $ECR_URI:v1.0.0

# Frontend: Revert S3 to previous version
aws s3 cp s3://bucket/previous/ s3://bucket/ --recursive

# Infrastructure: Terraform rollback
terraform apply -var-file=dev.tfvars -auto-approve
```

## Cost Optimization

1. Stop App Runner during non-business hours (set min instances to 0)
2. Use RDS Reserved Instances for production
3. Enable S3 lifecycle policies for old assets
4. Monitor and delete unused resources
5. Use CloudWatch cost budgets

## Next Steps

1. Set up production environment
2. Configure load testing
3. Implement blue-green deployments
4. Add automated backups
5. Set up disaster recovery plan
6. Implement automated testing
7. Add performance monitoring
8. Set up user analytics
