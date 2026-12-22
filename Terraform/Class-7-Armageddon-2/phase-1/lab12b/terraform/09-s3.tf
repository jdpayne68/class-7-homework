locals {
  report_bucket_name = var.report_bucket_name != "" ? var.report_bucket_name : "${var.project_name}-${data.aws_caller_identity.current.account_id}-${var.aws_region}-reports"
}

resource "aws_s3_bucket" "reports" {
  bucket = local.report_bucket_name
}

resource "aws_s3_bucket_public_access_block" "reports" {
  bucket = aws_s3_bucket.reports.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_versioning" "reports" {
  bucket = aws_s3_bucket.reports.id

  versioning_configuration {
    status = "Enabled"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "reports" {
  bucket = aws_s3_bucket.reports.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "reports" {
  bucket = aws_s3_bucket.reports.id

  rule {
    id     = "expire-old-reports"
    status = "Enabled"

    filter {
      prefix = "executive-reports/"
    }

    expiration {
      days = var.report_retention_days
    }
  }

  depends_on = [aws_s3_bucket_versioning.reports]
}
