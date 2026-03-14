variable "cluster_name" {
  type = string
}

variable "namespace" {
  type    = string
  default = "gitlab-runner"
}

variable "cache_bucket_arn" {
  type = string
}

variable "runner_iam_policies" {
  description = "Additional IAM policy ARNs to attach to the runner role"
  type        = list(string)
  default     = []
}
