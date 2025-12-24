# OpenTofu Backend Deployment on AWS

Use Open Tofu to deploy a backend for Open Tofu so it can keep its state safely in the cloud.

## Table of Contents

- [Features](#features)
- [Architecture](#architecture)
- [Prerequisites](#prerequisites)
- [Quick Start](#quick-start)
- [Configuration](#configuration)
- [Outputs](#outputs)
- [Using the Backend](#using-the-backend)
- [Security](#security)
- [Cost Considerations](#cost-considerations)
- [Troubleshooting](#troubleshooting)
- [Clean Up](#clean-up)
- [Contributing](#contributing)

## Features

- **Secure S3 Storage**: Encrypted state file storage with AWS KMS
- **State Locking**: DynamoDB table for preventing concurrent state modifications
- **Public Access Blocked**: S3 bucket configured with all public access protections
- **IAM Security**: Dedicated IAM role and policies with least-privilege access
- **Randomized Naming**: Bucket names include random suffixes for uniqueness and security
- **Production Ready**: Includes encryption, versioning controls, and access policies

## Architecture

This project deploys the following AWS resources:

### S3 Bucket
- Stores OpenTofu/Terraform state files
- Server-side encryption using AWS KMS
- Public access completely blocked
- Versioning disabled by default (can be enabled)
- Random suffix added to bucket name for security

### DynamoDB Table
- Handles state file locking to prevent concurrent modifications
- Uses `LockID` as the partition key
- Minimal capacity units (1 read, 1 write) - suitable for small teams

### IAM Resources
- **IAM Role**: For OpenTofu to assume when accessing the backend
- **IAM Policy**: Grants necessary permissions for S3, DynamoDB, and KMS operations
- **Bucket Policy**: Restricts access to only authorized principals

### KMS Key
- Encrypts S3 bucket objects
- 7-day deletion window for recovery
- Dedicated key for backend encryption

## Prerequisites

Before you begin, ensure you have:

1. **OpenTofu or Terraform installed**
   - OpenTofu 1.6+ or Terraform 1.0+
   - [Install OpenTofu](https://opentofu.org/docs/intro/install/)
   - [Install Terraform](https://www.terraform.io/downloads)

2. **AWS CLI configured** with credentials that have permissions to create:
   - S3 buckets
   - DynamoDB tables
   - IAM roles, policies, and policy attachments
   - KMS keys
   - [Configure AWS CLI](https://docs.aws.amazon.com/cli/latest/userguide/cli-chap-configure.html)

3. **AWS Account Access**
   - Valid AWS account
   - Appropriate IAM permissions

## Quick Start

### 1. Clone the Repository

```bash
git clone <repository-url>
cd open-tofu-backend-deploy
```

### 2. Initialize OpenTofu

```bash
tofu init
```

Or if using Terraform:

```bash
terraform init
```

### 3. Review the Plan

```bash
tofu plan
```

### 4. Deploy the Backend Infrastructure

```bash
tofu apply
```

Review the planned changes and type `yes` to confirm.

### 5. Note the Outputs

After successful deployment, you'll see important outputs:

```
bucket_name = "tofu-abc123xyz456"
dynamodb_table_name = "tofustate-lock"
opentofu_backend_role_arn = "arn:aws:iam::123456789012:role/tofu-backend-role"
```

**Save these values** - you'll need them to configure your backend.

## Configuration

### Variables

You can customize the deployment using these variables:

| Variable | Description | Type | Default | Required |
|----------|-------------|------|---------|----------|
| `aws_region` | AWS region to deploy resources | string | `us-east-1` | No |
| `name_prefix` | Prefix for resource names | string | `tofu` | No |

### Setting Variables

**Option 1: Create a `terraform.tfvars` file**

```hcl
aws_region  = "ap-southeast-2"
name_prefix = "myproject"
```

**Option 2: Use command-line flags**

```bash
tofu apply -var="aws_region=ap-southeast-2" -var="name_prefix=myproject"
```

**Option 3: Use environment variables**

```bash
export TF_VAR_aws_region="ap-southeast-2"
export TF_VAR_name_prefix="myproject"
tofu apply
```

## Outputs

After deployment, the following outputs are available:

- **bucket_name**: The name of the S3 bucket for state storage
- **dynamodb_table_name**: The name of the DynamoDB table for state locking
- **opentofu_backend_role_arn**: The ARN of the IAM role for backend access

Access outputs anytime with:

```bash
tofu output
```

Or get a specific output:

```bash
tofu output bucket_name
```

## Using the Backend

Once deployed, configure your OpenTofu/Terraform projects to use this backend:

### 1. Create `backend.tf` in Your Project

Copy the `backend.tf.example` file and update it with your actual values:

```hcl
terraform {
  backend "s3" {
    bucket         = "tofu-abc123xyz456"  # Use the bucket_name output
    key            = "terraform.tfstate"
    region         = "us-east-1"  # Match your deployment region
    encrypt        = true
    kms_key_id     = "arn:aws:kms:us-east-1:123456789012:key/your-key-id"
    dynamodb_table = "tofustate-lock"  # Use the dynamodb_table_name output
  }
}
```

### 2. Get KMS Key ARN

The KMS key ARN is not output by default. Retrieve it with:

```bash
aws kms list-keys
aws kms describe-key --key-id <key-id>
```

Or add it as an output in `main.tf` if needed.

### 3. Initialize Backend

In your project directory:

```bash
tofu init
```

When prompted, confirm the backend configuration.

### 4. Verify Backend Configuration

```bash
tofu state list
```

Your state should now be stored in the S3 bucket.

## Security

This project implements several security best practices:

- **Encryption at Rest**: All state files encrypted with AWS KMS
- **Encryption in Transit**: HTTPS enforced for all S3 operations
- **Public Access Blocked**: Four-layer public access block on S3 bucket
- **Least Privilege IAM**: Minimal permissions granted to backend role
- **Access Restrictions**: Bucket policy denies access except to authorized principals
- **State Locking**: Prevents concurrent modifications and corruption

## Cost Considerations

This infrastructure is designed to be cost-effective, however you should always do your own homework when deploying to cloud to make sure your costs don't turn into a runaway train.

- **S3 Storage**: ~$0.023 per GB/month (us-east-1)
- **DynamoDB**: ~$0.58/month with minimal capacity (1 RCU, 1 WCU)
- **KMS**: $1/month per key + $0.03 per 10,000 requests
- **Data Transfer**: First 100GB out to internet per month is free

**Estimated Monthly Cost**: ~$2-5 for small teams

Scale DynamoDB capacity units if you experience throttling during concurrent operations.

## Troubleshooting

### Issue: "AccessDenied" when accessing S3 bucket

Ensure your AWS credentials have permissions to access the bucket or are assuming the correct IAM role.

### Issue: "ConditionalCheckFailedException" in DynamoDB

Check if the state is locked by another process. Wait for the lock to release or manually remove the lock item if it's stuck.

### Issue: KMS key permissions error

Ensure your IAM principal has permissions to use the KMS key for encryption/decryption.

## Clean Up

To destroy all resources created by this project:

```bash
tofu destroy
```

**Warning**: This will delete the S3 bucket and DynamoDB table. Ensure you have backups of any important state files before destroying.

### Manual Cleanup Steps

If `tofu destroy` fails:

1. Empty the S3 bucket manually:
   ```bash
   aws s3 rm s3://your-bucket-name --recursive
   ```

2. Run destroy again:
   ```bash
   tofu destroy
   ```

---

**Note**: This is a bootstrap project. After deploying this backend, you can configure this project itself to use the backend it creates for managing its own state. This is known as "bootstrapping" the backend.
