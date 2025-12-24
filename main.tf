resource "random_string" "bucket_suffix" {
  length  = 16
  special = false
  upper   = false
}

resource "aws_s3_bucket" "bucket" {
  bucket = "${var.name_prefix}-${random_string.bucket_suffix.result}" # Random characters will be added to the end of the bucket name for security

  tags = {
    Purpose = "OpenTofu Backend State Storage"
    Environment = "Production"
    Managed_By  = "OpenTofu"
  }
}

resource "aws_s3_bucket_public_access_block" "bucket_public_access_block" {
  bucket = aws_s3_bucket.bucket.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "bucket_versioning" {
  bucket = aws_s3_bucket.bucket.id
  versioning_configuration {
    status = "Disabled"
  }
}

resource "aws_kms_key" "bucket_key" {
  description             = "This key is used to encrypt the buckets objects"
  deletion_window_in_days = 7

  tags = {
    Name = "Open Tofu Backend S3 Bucket Encryption Key"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "bucket_encryption" {
  bucket = aws_s3_bucket.bucket.id

  rule {
    apply_server_side_encryption_by_default {
      kms_master_key_id = aws_kms_key.bucket_key.arn
      sse_algorithm     = "aws:kms"
    }
  }
}

# Dynamo DB

resource "aws_dynamodb_table" "open_tofu_state_lock" {
  name           = "${var.name_prefix}state-lock"
  read_capacity  = 1
  write_capacity = 1
  hash_key       = "LockID"

  attribute {
    name = "LockID"
    type = "S"
  }
}

# IAM

resource "aws_iam_role" "opentofu_backend_role" {
  name = "${var.name_prefix}-backend-role"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Action = "sts:AssumeRole"
        Effect = "Allow"
        Principal = {
          Service = "ec2.amazonaws.com"
        }
      }
    ]
  })

  tags = {
    Name = "OpenTofu Backend Access Role"
  }
}

resource "aws_iam_policy" "opentofu_backend_policy" {
  name        = "opentofu-backend-policy"
  description = "Policy for OpenTofu backend access to S3 and DynamoDB"

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:PutObject",
          "s3:DeleteObject",
          "s3:ListBucket"
        ]
        Resource = [
          aws_s3_bucket.bucket.arn,
          "${aws_s3_bucket.bucket.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "dynamodb:GetItem",
          "dynamodb:PutItem",
          "dynamodb:DeleteItem"
        ]
        Resource = aws_dynamodb_table.open_tofu_state_lock.arn
      },
      {
        Effect = "Allow"
        Action = [
          "kms:Decrypt",
          "kms:GenerateDataKey"
        ]
        Resource = aws_kms_key.bucket_key.arn
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "opentofu_backend_policy_attachment" {
  policy_arn = aws_iam_policy.opentofu_backend_policy.arn
  role       = aws_iam_role.opentofu_backend_role.name
}

data "aws_caller_identity" "current" {}

data "aws_iam_policy_document" "bucket_policy" {
  statement {
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = [aws_iam_role.opentofu_backend_role.arn]
    }
    actions = [
      "s3:GetObject",
      "s3:PutObject",
      "s3:DeleteObject",
      "s3:ListBucket"
    ]
    resources = [
      aws_s3_bucket.bucket.arn,
      "${aws_s3_bucket.bucket.arn}/*"
    ]
  }

  # Allow the deploying user/role to manage the bucket
  statement {
    effect = "Allow"
    principals {
      type        = "AWS"
      identifiers = [data.aws_caller_identity.current.arn]
    }
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.bucket.arn,
      "${aws_s3_bucket.bucket.arn}/*"
    ]
  }

  statement {
    effect = "Deny"
    principals {
      type        = "*"
      identifiers = ["*"]
    }
    actions = ["s3:*"]
    resources = [
      aws_s3_bucket.bucket.arn,
      "${aws_s3_bucket.bucket.arn}/*"
    ]
    condition {
      test     = "StringNotLike"
      variable = "aws:PrincipalArn"
      values   = [
        aws_iam_role.opentofu_backend_role.arn,
        data.aws_caller_identity.current.arn
      ]
    }
  }
}

resource "aws_s3_bucket_policy" "bucket_policy" {
  bucket = aws_s3_bucket.bucket.id
  policy = data.aws_iam_policy_document.bucket_policy.json
}

# Outputs
output "bucket_name" {
  description = "Name of Open Tofu state S3 bucket"
  value = "${var.name_prefix}-${random_string.bucket_suffix.result}"
}

output "dynamodb_table_name" {
  description = "Name of state lock DynamoDB table"
  value       = aws_dynamodb_table.open_tofu_state_lock.name
}

output "opentofu_backend_role_arn" {
  description = "ARN of IAM role for OpenTofu"
  value       = aws_iam_role.opentofu_backend_role.arn
}
