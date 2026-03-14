data "aws_caller_identity" "current" {}

################################################################################
# S3 Cache
################################################################################

module "cache" {
  source = "./modules/cache"

  cluster_name    = var.eks_cluster_name
  expiration_days = var.cache_bucket_expiration_days
}

################################################################################
# IRSA — IAM role for runner job pods
################################################################################

module "irsa" {
  source = "./modules/irsa"

  cluster_name       = var.eks_cluster_name
  namespace          = var.runner_namespace
  runner_iam_policies = var.runner_iam_policies

  # Cache bucket write access is always included
  cache_bucket_arn = module.cache.bucket_arn
}

################################################################################
# GitLab Runner Helm Release
################################################################################

module "runner" {
  source = "./modules/runner"

  eks_cluster_name               = var.eks_cluster_name
  namespace                      = var.runner_namespace
  gitlab_url                     = var.gitlab_url
  gitlab_runner_token_secret_arn = var.gitlab_runner_token_secret_arn
  runner_role_arn                = module.irsa.runner_role_arn
  cache_bucket_name              = module.cache.bucket_name
  aws_region                     = var.aws_region
  concurrent_jobs                = var.runner_concurrent_jobs
  replicas                       = var.runner_replicas
  job_cpu_request                = var.job_cpu_request
  job_cpu_limit                  = var.job_cpu_limit
  job_memory_request             = var.job_memory_request
  job_memory_limit               = var.job_memory_limit
}
