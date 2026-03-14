output "cache_bucket_name" {
  description = "S3 bucket used for GitLab runner cache"
  value       = module.cache.bucket_name
}

output "runner_role_arn" {
  description = "IAM role ARN assumed by runner job pods via IRSA"
  value       = module.irsa.runner_role_arn
}

output "runner_namespace" {
  description = "Kubernetes namespace where runners are deployed"
  value       = var.runner_namespace
}

output "runner_service_account" {
  description = "Kubernetes service account name used by runner job pods"
  value       = module.irsa.service_account_name
}
