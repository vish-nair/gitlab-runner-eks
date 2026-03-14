data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

################################################################################
# Fetch runner token from Secrets Manager
################################################################################

data "aws_secretsmanager_secret_version" "runner_token" {
  secret_id = var.gitlab_runner_token_secret_arn
}

################################################################################
# Karpenter NodePool — dedicated Spot nodes for CI jobs
################################################################################

resource "kubernetes_manifest" "runner_nodepool" {
  manifest = {
    apiVersion = "karpenter.sh/v1"
    kind       = "NodePool"
    metadata = {
      name = "gitlab-runner"
    }
    spec = {
      template = {
        metadata = {
          labels = {
            "role" = "gitlab-runner"
          }
        }
        spec = {
          nodeClassRef = {
            group = "karpenter.k8s.aws"
            kind  = "EC2NodeClass"
            name  = "gitlab-runner"
          }
          requirements = [
            { key = "karpenter.sh/capacity-type", operator = "In", values = ["spot", "on-demand"] },
            { key = "kubernetes.io/arch", operator = "In", values = ["amd64"] },
            { key = "karpenter.k8s.aws/instance-family", operator = "In", values = ["m5", "m6i", "c5", "c6i"] },
            { key = "karpenter.k8s.aws/instance-size", operator = "In", values = ["large", "xlarge", "2xlarge"] },
          ]
          taints = [
            { key = "gitlab-runner", value = "true", effect = "NoSchedule" }
          ]
        }
      }
      limits = {
        cpu    = "100"
        memory = "400Gi"
      }
      disruption = {
        consolidationPolicy = "WhenEmptyOrUnderutilized"
        consolidateAfter    = "1m" # Aggressively reclaim idle runner nodes
      }
    }
  }
}

resource "kubernetes_manifest" "runner_nodeclass" {
  manifest = {
    apiVersion = "karpenter.k8s.aws/v1"
    kind       = "EC2NodeClass"
    metadata = {
      name = "gitlab-runner"
    }
    spec = {
      amiSelectorTerms = [{ alias = "al2023@latest" }]
      role             = "KarpenterNodeRole-${var.eks_cluster_name}"
      subnetSelectorTerms = [
        { tags = { "karpenter.sh/discovery" = var.eks_cluster_name } }
      ]
      securityGroupSelectorTerms = [
        { tags = { "karpenter.sh/discovery" = var.eks_cluster_name } }
      ]
      blockDeviceMappings = [{
        deviceName = "/dev/xvda"
        ebs = {
          volumeSize          = "50Gi" # Extra space for Docker layers
          volumeType          = "gp3"
          encrypted           = true
          deleteOnTermination = true
        }
      }]
      tags = {
        "karpenter.sh/discovery" = var.eks_cluster_name
        "role"                   = "gitlab-runner"
      }
    }
  }
}

################################################################################
# Helm: GitLab Runner
################################################################################

resource "helm_release" "gitlab_runner" {
  name             = "gitlab-runner"
  repository       = "https://charts.gitlab.io"
  chart            = "gitlab-runner"
  version          = var.chart_version
  namespace        = var.namespace
  create_namespace = false # Namespace created by irsa module
  atomic           = true
  timeout          = 300

  values = [templatefile("${path.module}/../../helm/values.yaml", {
    gitlab_url         = var.gitlab_url
    runner_token       = data.aws_secretsmanager_secret_version.runner_token.secret_string
    runner_role_arn    = var.runner_role_arn
    cache_bucket_name  = var.cache_bucket_name
    aws_region         = var.aws_region
    concurrent_jobs    = var.concurrent_jobs
    replicas           = var.replicas
    job_cpu_request    = var.job_cpu_request
    job_cpu_limit      = var.job_cpu_limit
    job_memory_request = var.job_memory_request
    job_memory_limit   = var.job_memory_limit
  })]

  depends_on = [
    kubernetes_manifest.runner_nodepool,
    kubernetes_manifest.runner_nodeclass,
  ]
}
