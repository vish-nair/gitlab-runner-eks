output "runner_role_arn" {
  value = aws_iam_role.runner.arn
}

output "service_account_name" {
  value = kubernetes_service_account.runner.metadata[0].name
}

output "namespace" {
  value = kubernetes_namespace.runner.metadata[0].name
}
