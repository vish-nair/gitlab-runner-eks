variable "aws_region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "eks_cluster_name" {
  description = "Name of the existing EKS cluster to deploy runners onto"
  type        = string
}

variable "gitlab_url" {
  description = "GitLab instance URL (e.g. https://gitlab.com or self-hosted)"
  type        = string
  default     = "https://gitlab.com"
}

variable "gitlab_runner_token_secret_arn" {
  description = "ARN of the Secrets Manager secret containing the GitLab runner authentication token"
  type        = string
}

variable "runner_namespace" {
  description = "Kubernetes namespace for GitLab runners"
  type        = string
  default     = "gitlab-runner"
}

variable "runner_concurrent_jobs" {
  description = "Maximum number of concurrent CI jobs across all runner pods"
  type        = number
  default     = 20
}

variable "runner_replicas" {
  description = "Number of runner manager pod replicas"
  type        = number
  default     = 2
}

variable "job_cpu_request" {
  description = "CPU request for each CI job pod"
  type        = string
  default     = "500m"
}

variable "job_cpu_limit" {
  description = "CPU limit for each CI job pod"
  type        = string
  default     = "2"
}

variable "job_memory_request" {
  description = "Memory request for each CI job pod"
  type        = string
  default     = "512Mi"
}

variable "job_memory_limit" {
  description = "Memory limit for each CI job pod"
  type        = string
  default     = "4Gi"
}

variable "cache_bucket_expiration_days" {
  description = "Days before runner cache objects are deleted"
  type        = number
  default     = 30
}

variable "runner_iam_policies" {
  description = "List of IAM policy ARNs to attach to the runner IRSA role (for pipeline AWS access)"
  type        = list(string)
  default     = []
}

variable "tags" {
  description = "Additional tags to apply to all resources"
  type        = map(string)
  default     = {}
}
