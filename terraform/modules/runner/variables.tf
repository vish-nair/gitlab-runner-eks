variable "eks_cluster_name" {
  type = string
}

variable "namespace" {
  type = string
}

variable "gitlab_url" {
  type = string
}

variable "gitlab_runner_token_secret_arn" {
  type = string
}

variable "runner_role_arn" {
  type = string
}

variable "cache_bucket_name" {
  type = string
}

variable "aws_region" {
  type = string
}

variable "concurrent_jobs" {
  type    = number
  default = 20
}

variable "replicas" {
  type    = number
  default = 2
}

variable "job_cpu_request" {
  type    = string
  default = "500m"
}

variable "job_cpu_limit" {
  type    = string
  default = "2"
}

variable "job_memory_request" {
  type    = string
  default = "512Mi"
}

variable "job_memory_limit" {
  type    = string
  default = "4Gi"
}

variable "chart_version" {
  description = "GitLab Runner Helm chart version"
  type        = string
  default     = "0.72.0" # Corresponds to GitLab Runner 17.x
}
