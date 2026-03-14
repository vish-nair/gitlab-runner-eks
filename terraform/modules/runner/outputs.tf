output "helm_release_name" {
  value = helm_release.gitlab_runner.name
}

output "helm_release_status" {
  value = helm_release.gitlab_runner.status
}
