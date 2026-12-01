locals {
  observability_buckets = {
    chunks = "${local.name}-loki-chunks-${data.aws_caller_identity.current.account_id}"
    ruler  = "${local.name}-loki-ruler-${data.aws_caller_identity.current.account_id}"
    admin  = "${local.name}-loki-admin-${data.aws_caller_identity.current.account_id}"
  }
}

data "aws_caller_identity" "current" {}

resource "aws_s3_bucket" "loki" {
  for_each = local.observability_buckets
  bucket   = each.value
  lifecycle { prevent_destroy = true }
}
resource "aws_s3_bucket_versioning" "loki" {
  for_each = aws_s3_bucket.loki
  bucket   = each.value.id
  versioning_configuration { status = "Enabled" }
}
resource "aws_s3_bucket_server_side_encryption_configuration" "loki" {
  for_each = aws_s3_bucket.loki
  bucket   = each.value.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}
resource "aws_s3_bucket_public_access_block" "loki" {
  for_each                = aws_s3_bucket.loki
  bucket                  = each.value.id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

data "aws_iam_policy_document" "loki_assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]
    principals {
      type        = "Federated"
      identifiers = [module.eks.oidc_provider_arn]
    }
    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:aud"
      values   = ["sts.amazonaws.com"]
    }
    condition {
      test     = "StringEquals"
      variable = "${replace(module.eks.cluster_oidc_issuer_url, "https://", "")}:sub"
      values   = ["system:serviceaccount:monitoring:loki"]
    }
  }
}
resource "aws_iam_role" "loki" {
  name               = "${local.name}-loki"
  assume_role_policy = data.aws_iam_policy_document.loki_assume_role.json
}
data "aws_iam_policy_document" "loki" {
  statement {
    effect    = "Allow"
    actions   = ["s3:ListBucket"]
    resources = [for bucket in aws_s3_bucket.loki : bucket.arn]
  }
  statement {
    effect    = "Allow"
    actions   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject"]
    resources = [for bucket in aws_s3_bucket.loki : "${bucket.arn}/*"]
  }
}
resource "aws_iam_role_policy" "loki" {
  role   = aws_iam_role.loki.id
  policy = data.aws_iam_policy_document.loki.json
}
