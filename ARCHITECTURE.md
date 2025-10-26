# LeotardLab Architecture

## Overview

LeotardLab is a production-ready MVP for an AI-powered leotard design platform. This document outlines the system architecture, technology choices, and design decisions.

## Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│                         CloudFront CDN                          │
│                   (S3 Static Website Hosting)                    │
└───────────────────────────┬─────────────────────────────────────┘
                            │ HTTPS
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                    Frontend (React + Vite)                       │
│  ├─ Landing Page                                               │
│  ├─ Studio (Canvas Editor)                                     │
│  ├─ Marketplace                                                │
│  └─ Pricing/Account                                            │
└───────────────────────────┬─────────────────────────────────────┘
                            │ API Calls
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                      AWS Cognito (Auth)                          │
│                    JWT Token Verification                        │
└───────────────────────────┬─────────────────────────────────────┘
                            │
                            ▼
┌─────────────────────────────────────────────────────────────────┐
│                   App Runner (FastAPI)                           │
│  ├─ /api/generate     (Image Generation)                        │
│  ├─ /api/designs      (Design CRUD)                             │
│  ├─ /api/suppliers    (Supplier Management)                     │
│  ├─ /api/stripe/*     (Payment Webhooks)                        │
│  └─ /health           (Health Check)                            │
└────────┬─────────┬──────────────┬──────────────┬──────────────┘
         │         │              │              │
    ┌────▼────┐    │    ┌─────────▼──────┐     ┌─▼─────────────┐
    │   S3    │    │    │       RDS      │     │   EventBridge │
    │ Assets  │    │    │  PostgreSQL    │     │   Scheduler   │
    └────┬────┘    │    └────────┬───────┘     └───────────────┘
         │         │             │                       │
         │    ┌────▼────┐        │                       │
         │    │  BFL    │        │                       │
         │    │   API   │        │                       │
         │    └─────────┘        │                       │
         │                       │                       │
    ┌────▼───────────────────────▼───────────────────────┘
    │              Secrets Manager                        │
    │        (API Keys, DB Creds, JWT Config)            │
    └────────────────────────────────────────────────────┘
```

## Component Details

### Frontend (React + Vite + TypeScript)

**Location**: `app/frontend/`

**Technology Stack**:
- React 18+ with TypeScript
- Vite for build tooling
- TailwindCSS for styling
- Fabric.js for canvas manipulation
- AWS Amplify for Cognito integration
- Stripe.js for payment processing

**Key Features**:
- Responsive design (mobile-first)
- Canvas-based design editor
- Real-time image generation
- Layer-based editing
- Export with watermarks (Free tier)

**Deployment**: S3 + CloudFront

### Backend (FastAPI)

**Location**: `app/backend/`

**Technology Stack**:
- FastAPI (Python 3.11+)
- SQLAlchemy ORM
- Alembic for migrations
- Pydantic for validation
- AWS SDK (Boto3) for S3, Cognito, Secrets Manager
- Stripe SDK for payments
- httpx for external API calls

**Key Features**:
- RESTful API with OpenAPI docs
- JWT token verification
- Rate limiting per user
- Async image generation
- S3 presigned URLs
- Stripe webhook handling

**Deployment**: AWS App Runner (Docker)

### Database (PostgreSQL)

**Schema Highlights**:
- Users (Cognito integration)
- Designs (Fabric.js JSON storage)
- Generations (track API costs)
- Suppliers (marketplace data)
- Subscriptions (Stripe integration)

**Configuration**:
- db.t4g.micro (MVP)
- Multi-AZ option for production
- Automated backups enabled
- Private subnet deployment

### Infrastructure (Terraform)

**Modules**:
1. VPC: VPC, subnets, NAT Gateway, Internet Gateway
2. Database: RDS PostgreSQL with security groups
3. App Runner: Container service with VPC connector
4. Frontend: S3 bucket + CloudFront distribution
5. Auth: Cognito User Pool + App Client
6. Assets: S3 bucket for user uploads
7. Monitoring: CloudWatch alarms and dashboards

**Security**:
- Private subnets for RDS
- Security groups with least privilege
- IAM roles with minimal permissions
- Secrets Manager for sensitive data
- WAF on CloudFront (optional)

### Authentication (Amazon Cognito)

**Features**:
- Hosted UI for sign-up/sign-in
- OAuth Code Flow with PKCE
- JWT token generation
- Role-based access (USER, ADMIN)
- Social login support (Google, Facebook)

**Integration**:
- Frontend: Amplify SDK
- Backend: JWKS endpoint verification

### Payments (Stripe)

**Features**:
- Stripe Checkout for upgrades
- Webhook handler for subscription events
- Customer portal integration
- Test mode for development

**Flow**:
1. User clicks "Upgrade to Pro"
2. Frontend calls `/api/stripe/checkout`
3. Backend creates Stripe Checkout session
4. User completes payment
5. Stripe webhook updates user plan

### Image Generation (Black Forest Labs FLUX)

**Process**:
1. User uploads base image
2. User provides modification prompt
3. Backend calls BFL FLUX API with image + prompt
4. Poll for completion (with timeout)
5. Download generated image
6. Upload to S3
7. Return presigned URL to frontend

**Rate Limiting**:
- Free: 3 generations/day
- Pro: 100 generations/day (soft cap)

### Object Storage (Amazon S3)

**Buckets**:
1. Frontend: Static website hosting
2. Assets: User uploads, generated images

**Features**:
- Private buckets with signed URLs
- SSE-S3 encryption
- Lifecycle policies (archive old assets)
- CloudFront integration

### Monitoring (CloudWatch)

**Alarms**:
- RDS CPU > 80% for 15 minutes
- RDS free storage < 10%
- App Runner 5xx rate > 1%
- API latency p95 > 2s
- Stripe webhook failures

**Logs**:
- App Runner service logs
- CloudFront access logs
- Lambda execution logs

### CI/CD (GitHub Actions)

**Workflows**:

1. **Infrastructure** (`.github/workflows/infra.yml`)
   - Terraform fmt/validate on PR
   - Terraform plan (comment on PR)
   - Manual approval required
   - Terraform apply on merge

2. **Backend** (`.github/workflows/backend.yml`)
   - Build Docker image
   - Push to ECR
   - Deploy to App Runner
   - Run database migrations

3. **Frontend** (`.github/workflows/frontend.yml`)
   - Install dependencies
   - Build production bundle
   - Deploy to S3
   - Invalidate CloudFront

## Data Flow

### Image Generation Flow

```
User → Frontend → Backend → BFL API
                           ↓
                     Wait for generation
                           ↓
                     Download image
                           ↓
                     Upload to S3
                           ↓
                     Return URL → Frontend → User
```

### Authentication Flow

```
User → Cognito Hosted UI → Sign In → JWT Token
                                          ↓
                                 Frontend stores token
                                          ↓
                          Backend verifies token (JWKS)
                                          ↓
                                      Protected API
```

### Payment Flow

```
User → Pricing Page → Stripe Checkout → Payment
                                          ↓
                                    Webhook → Backend
                                          ↓
                                    Update user plan
                                          ↓
                                    Return to app
```

## Security Considerations

### Network Security
- VPC with isolated subnets
- Security groups restrict traffic
- NAT Gateway for outbound only
- No direct internet access to RDS

### Application Security
- JWT token verification on all protected routes
- CORS restricted to CloudFront domain
- Input validation with Pydantic
- Rate limiting per user
- SQL injection prevention (SQLAlchemy ORM)

### Data Security
- Secrets in AWS Secrets Manager
- S3 buckets private by default
- SSL/TLS everywhere (CloudFront, App Runner)
- Encrypted RDS storage

### Access Control
- IAM roles with minimal permissions
- Cognito for user authentication
- Role-based access control (USER, ADMIN)

## Scalability

### Horizontal Scaling
- App Runner auto-scaling (1-10 instances)
- CloudFront edge caching
- RDS read replicas (future)

### Vertical Scaling
- Upgrade App Runner CPU/memory
- Upgrade RDS instance class
- Increase S3 storage

### Cost Optimization
- Auto-stop App Runner during off-hours
- S3 lifecycle policies
- CloudFront compression
- RDS Reserved Instances (production)

## Disaster Recovery

### Backup Strategy
- RDS automated daily backups
- S3 versioning enabled
- Terraform state in S3
- Manual snapshots before major deployments

### Recovery Procedures
1. Restore RDS from snapshot
2. Rebuild App Runner service
3. Redeploy frontend from Git
4. Restore secrets from backups

## Testing Strategy

### Unit Tests
- Backend: pytest
- Frontend: Jest + React Testing Library

### Integration Tests
- API endpoint tests
- Database integration tests
- Stripe webhook tests

### E2E Tests
- Playwright for critical user flows
- CI/CD pipeline integration

## Monitoring & Observability

### Metrics
- Application performance (latency, error rates)
- Infrastructure metrics (CPU, memory, disk)
- Business metrics (signups, generations, payments)

### Logging
- Structured logging with context
- CloudWatch Logs Insights
- Error tracking (Sentry - optional)

### Alerting
- CloudWatch Alarms → SNS
- Email notifications for critical issues
- Slack integration (optional)

## Future Enhancements

1. **Caching Layer**: Redis for session management
2. **Message Queue**: SQS for async processing
3. **Real-time Updates**: WebSocket support
4. **Advanced Analytics**: Custom dashboard
5. **Mobile App**: React Native
6. **Multi-region**: Global deployment
7. **AI Improvements**: Fine-tuned models
8. **Collaboration**: Real-time co-editing

## Costs (Monthly Estimate)

| Service | Cost |
|---------|------|
| RDS db.t4g.micro | $15 |
| App Runner (1 instance) | $10-30 |
| S3 Storage & Requests | $5 |
| CloudFront | $5 |
| NAT Gateway | $32 |
| Secrets Manager | $1 |
| Cognito | Free |
| **Total** | **$68-88** |

## Compliance

### Data Privacy
- GDPR compliant data handling
- User data deletion on request
- Privacy policy and terms of service

### Security Standards
- SOC 2 Type II (future)
- PCI DSS for payment processing (Stripe)
- Regular security audits

## Documentation

- API Documentation: OpenAPI/Swagger
- Architecture: This document
- Deployment: DEPLOYMENT.md
- Development: README.md
- Runbooks: Troubleshooting guides

## Support

- GitHub Issues for bug reports
- Internal documentation for operations
- CloudWatch for monitoring
- AWS Support for infrastructure issues
