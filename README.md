# GitLab Runner on EKS

Production-grade self-hosted GitLab CI runners on Amazon EKS — using the Kubernetes executor, Karpenter Spot autoscaling, S3 build cache, and IRSA for zero-credential AWS access in pipelines.

---

## Architecture

```
GitLab CI Job Triggered
        │
        ▼
GitLab Runner Manager Pod (EKS)
  - Helm-deployed, 2 replicas
  - Kubernetes executor
        │
        ▼
CI Job Pod (spawned per job)
  - Runs on dedicated Karpenter Spot nodes
  - Assumes IAM role via IRSA (no static keys)
  - Reads/writes S3 build cache
  - Tolerates gitlab-runner taint
        │
   ┌────┴────┐
   ▼         ▼
ECR Push  EKS Deploy   (using IRSA credentials)
```

---

## Features

| Feature | Detail |
|---|---|
| **Kubernetes executor** | Each CI job runs as an isolated pod — no shared state |
| **Karpenter autoscaling** | Dedicated Spot NodePool, scales to zero when idle, consolidates aggressively |
| **IRSA** | Job pods assume an IAM role — no `AWS_ACCESS_KEY_ID` in CI variables |
| **S3 cache** | Shared across all jobs, auto-expires after 30 days |
| **Runner token in Secrets Manager** | Never committed to source control |
| **2 runner manager replicas** | HA — one pod failure doesn't stop pipelines |
| **Kaniko builds** | Docker image builds without privileged mode |

---

## Project Structure

```
gitlab-runner-eks/
├── terraform/
│   ├── main.tf                     # Root module
│   ├── variables.tf
│   ├── outputs.tf
│   ├── versions.tf
│   └── modules/
│       ├── cache/                  # S3 bucket for build cache
│       ├── irsa/                   # IAM role + K8s namespace + service account
│       └── runner/                 # Helm release + Karpenter NodePool/EC2NodeClass
├── helm/
│   └── values.yaml                 # GitLab Runner Helm values (templatefile)
├── examples/
│   └── .gitlab-ci.yml              # Example pipeline using the runner
└── README.md
```

---

## Prerequisites

- EKS cluster with Karpenter installed
  - Subnet and security group tags: `karpenter.sh/discovery = <cluster-name>`
  - `KarpenterNodeRole-<cluster-name>` IAM role exists
- GitLab runner authentication token (from GitLab → Settings → CI/CD → Runners)
- Terraform ≥ 1.5

---

## Deployment

### 1 — Store the runner token in Secrets Manager

```bash
# Get your runner token from:
# GitLab → Your project → Settings → CI/CD → Runners → New project runner
# Copy the token (starts with glrt-)

aws secretsmanager create-secret \
  --name gitlab-runner/token \
  --secret-string "glrt-xxxxxxxxxxxxxxxxxxxx"
```

### 2 — Configure GitHub Secrets

| Secret | Value |
|---|---|
| `AWS_DEPLOY_ROLE_ARN` | IAM role with OIDC trust for GitHub Actions |
| `TF_STATE_BUCKET` | S3 bucket for Terraform remote state |
| `TF_LOCK_TABLE` | DynamoDB table for state locking |
| `EKS_CLUSTER_NAME` | Your EKS cluster name |
| `GITLAB_RUNNER_TOKEN_SECRET_ARN` | ARN of the Secrets Manager secret |

### 3 — Deploy

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars
# Edit terraform.tfvars

terraform init \
  -backend-config="bucket=YOUR_TFSTATE_BUCKET" \
  -backend-config="key=gitlab-runner-eks/terraform.tfstate" \
  -backend-config="region=us-east-1" \
  -backend-config="dynamodb_table=YOUR_LOCK_TABLE"

terraform plan
terraform apply
```

### 4 — Verify

```bash
kubectl get pods -n gitlab-runner
# NAME                             READY   STATUS    RESTARTS   AGE
# gitlab-runner-7d9f8b6c4-abc12    1/1     Running   0          2m
# gitlab-runner-7d9f8b6c4-def34    1/1     Running   0          2m

# Check runner registered in GitLab:
# GitLab → Settings → CI/CD → Runners
```

---

## Using the Runner in Pipelines

Tag your jobs with `eks` to route them to this runner:

```yaml
job-name:
  tags:
    - eks
  script:
    - echo "Running on self-hosted EKS runner"
```

### AWS Access in Pipelines (via IRSA)

No credentials needed — the job pod automatically has IAM access via IRSA:

```yaml
deploy:
  tags:
    - eks
  image: amazon/aws-cli:2.15.0
  script:
    # Works immediately — IRSA provides credentials
    - aws sts get-caller-identity
    - aws eks update-kubeconfig --region us-east-1 --name my-cluster
    - kubectl rollout status deployment/my-app
```

To grant additional AWS permissions to pipelines, add policy ARNs to `runner_iam_policies` in `terraform.tfvars`:

```hcl
runner_iam_policies = [
  "arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryPowerUser",
]
```

---

## Configuration

| Variable | Default | Description |
|---|---|---|
| `eks_cluster_name` | — | EKS cluster to deploy onto |
| `gitlab_url` | `https://gitlab.com` | GitLab instance URL |
| `gitlab_runner_token_secret_arn` | — | Secrets Manager ARN for runner token |
| `runner_namespace` | `gitlab-runner` | Kubernetes namespace |
| `runner_concurrent_jobs` | `20` | Max concurrent CI jobs |
| `runner_replicas` | `2` | Runner manager pod replicas |
| `job_cpu_request` | `500m` | CPU request per job pod |
| `job_cpu_limit` | `2` | CPU limit per job pod |
| `job_memory_request` | `512Mi` | Memory request per job pod |
| `job_memory_limit` | `4Gi` | Memory limit per job pod |
| `cache_bucket_expiration_days` | `30` | Cache TTL in days |
| `runner_iam_policies` | `[]` | Extra IAM policies for pipeline AWS access |

---

## Tech Stack

| Layer | Technology |
|---|---|
| Runner | GitLab Runner 17.x (Kubernetes executor) |
| Autoscaling | Karpenter v1 (Spot + on-demand, aggressive consolidation) |
| AWS Auth | IRSA (no static credentials in pipelines) |
| Cache | S3 (IAM auth, 30-day TTL) |
| Secret Storage | AWS Secrets Manager |
| IaC | Terraform ≥ 1.5 |
| CI/CD | GitHub Actions + OIDC |
