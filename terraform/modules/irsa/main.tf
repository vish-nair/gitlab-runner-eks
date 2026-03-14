data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_eks_cluster" "main" {
  name = var.cluster_name
}

# Extract the OIDC provider ID from the cluster's OIDC issuer URL
locals {
  oidc_issuer     = data.aws_eks_cluster.main.identity[0].oidc[0].issuer
  oidc_issuer_id  = replace(local.oidc_issuer, "https://", "")
  oidc_provider_arn = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/${local.oidc_issuer_id}"
}

################################################################################
# Kubernetes namespace + service account
################################################################################

resource "kubernetes_namespace" "runner" {
  metadata {
    name = var.namespace
    labels = {
      "app.kubernetes.io/managed-by" = "terraform"
    }
  }
}

resource "kubernetes_service_account" "runner" {
  metadata {
    name      = "gitlab-runner"
    namespace = kubernetes_namespace.runner.metadata[0].name
    annotations = {
      "eks.amazonaws.com/role-arn" = aws_iam_role.runner.arn
    }
  }
}

################################################################################
# IAM Role (IRSA)
################################################################################

data "aws_iam_policy_document" "assume_role" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [local.oidc_provider_arn]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_id}:sub"
      values   = ["system:serviceaccount:${var.namespace}:gitlab-runner"]
    }

    condition {
      test     = "StringEquals"
      variable = "${local.oidc_issuer_id}:aud"
      values   = ["sts.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "runner" {
  name               = "gitlab-runner-${var.cluster_name}"
  assume_role_policy = data.aws_iam_policy_document.assume_role.json
  description        = "IRSA role for GitLab runner job pods on ${var.cluster_name}"
}

################################################################################
# S3 cache access (always attached)
################################################################################

data "aws_iam_policy_document" "cache" {
  statement {
    sid    = "RunnerCacheReadWrite"
    effect = "Allow"
    actions = [
      "s3:PutObject",
      "s3:GetObject",
      "s3:DeleteObject",
      "s3:ListBucket",
    ]
    resources = [
      var.cache_bucket_arn,
      "${var.cache_bucket_arn}/*",
    ]
  }
}

resource "aws_iam_policy" "cache" {
  name   = "gitlab-runner-cache-${var.cluster_name}"
  policy = data.aws_iam_policy_document.cache.json
}

resource "aws_iam_role_policy_attachment" "cache" {
  role       = aws_iam_role.runner.name
  policy_arn = aws_iam_policy.cache.arn
}

################################################################################
# Additional pipeline policies (e.g. ECR push, S3 deploy, EKS access)
################################################################################

resource "aws_iam_role_policy_attachment" "extra" {
  for_each = toset(var.runner_iam_policies)

  role       = aws_iam_role.runner.name
  policy_arn = each.value
}
