# DevOps Challenge — React Code Editor

A production-ready DevOps pipeline for a React-based code editor application,
demonstrating end-to-end infrastructure automation, containerisation, CI/CD,
and monitoring on AWS.

**Author:** Felix Omachonu

---

## Table of Contents

- [Project Overview](#project-overview)
- [Architecture](#architecture)
- [Technology Stack](#technology-stack)
- [Project Structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Deployment Guide](#deployment-guide)
- [CI/CD Pipeline](#cicd-pipeline)
- [Monitoring](#monitoring)
- [Multi-Environment Support](#multi-environment-support)
- [Design Decisions](#design-decisions)
- [Assumptions and Limitations](#assumptions-and-limitations)

---

## Project Overview

This project deploys a React-based code editor application using a fully automated
DevOps pipeline on AWS. The entire infrastructure is provisioned and configured
automatically from a single `terraform apply` command. No manual intervention is
required after deployment.

The application is containerised with Docker, deployed to a lightweight Kubernetes
cluster (k3s) running on a single AWS EC2 instance, with a Jenkins CI/CD pipeline
that automatically builds, tests, and deploys on every code change detected in the
GitHub repository.

---

## Architecture
GitHub Repository
|
| SCM Polling (every 2 minutes)
|
Jenkins CI/CD Pipeline
|
|-- Stage 1: Checkout
|-- Stage 2: Build Docker Image
|-- Stage 3: Run Tests
|-- Stage 4: Push to DockerHub
|-- Stage 5: Deploy to k3s (kubectl set image)
|-- Stage 6: Verify Deployment
|
|
k3s Kubernetes Cluster (on EC2)
|
|-- default namespace
|     |-- sample-app Deployment (2 replicas)
|     |-- sample-app Service (NodePort 30080)
|
|-- monitoring namespace
|-- Prometheus (NodePort 30090)
|-- Grafana (NodePort 30030)
AWS Infrastructure (Terraform managed)
|
|-- VPC (10.0.0.0/16)
|     |-- Public Subnet (10.0.1.0/24)
|     |-- Internet Gateway
|     |-- Route Table
|
|-- EC2 Instance (m7i-flex.large)
|     |-- Docker
|     |-- k3s
|     |-- Jenkins
|     |-- CloudWatch Agent
|
|-- Elastic IP
|-- Security Group
|-- IAM Role (CloudWatch permissions)
|-- S3 Bucket (Terraform remote state)
|-- DynamoDB Table (Terraform state locking)

---

## Technology Stack

| Category | Technology |
|---|---|
| Cloud Provider | AWS |
| Infrastructure as Code | Terraform >= 1.5.0 |
| Containerisation | Docker |
| Container Registry | DockerHub (felixanxy/sample-app) |
| Kubernetes | k3s (lightweight Kubernetes) |
| CI/CD | Jenkins (Configuration as Code) |
| Monitoring | Prometheus + Grafana |
| Infra Logging | AWS CloudWatch Agent |
| Application | React (Create React App) |
| Web Server | nginx (serves React build) |
| OS | Ubuntu 22.04 LTS |
| Instance Type | m7i-flex.large (2 vCPU, 4GB RAM) (Free Tier allowed) |

---

## Project Structure
devops-challenge/
├── app/
│   ├── src/                        # React application source code
│   ├── public/                     # Static assets
│   ├── Dockerfile                  # Multi-stage Docker build
│   ├── nginx.conf                  # nginx configuration for serving React app
│   ├── .dockerignore               # Files excluded from Docker build context
│   └── package.json
│
├── jenkins/
│   └── Jenkinsfile                 # Declarative pipeline definition
│
├── k8s/
│   ├── deployment.yaml             # Application Kubernetes deployment
│   ├── service.yaml                # Application NodePort service
│   └── monitoring/
│       ├── namespace.yaml          # Monitoring namespace
│       ├── prometheus.yaml         # Prometheus deployment and service
│       └── grafana.yaml            # Grafana deployment and service
│
└── terraform/
├── bootstrap-backend.sh        # One-time S3 and DynamoDB setup script
├── modules/
│   ├── networking/             # VPC, subnet, IGW, route table, security group
│   ├── iam/                    # IAM role, policies, instance profile
│   └── ec2/                    # EC2 instance, Elastic IP, userdata bootstrap
│       └── userdata.sh         # Full server bootstrap script
└── environments/
├── dev/                    # Development environment (deployed)
│   ├── main.tf
│   ├── variables.tf
│   ├── outputs.tf
│   └── terraform.tfvars.example
├── staging/                # Staging environment (structure ready)
└── prod/                   # Production environment (structure ready)

---

## Prerequisites

The following must be in place before deployment:

1. **Terraform** >= 1.5.0 installed locally
2. **AWS CLI** v2 installed and configured (`aws configure`)
3. **AWS IAM user** with the following policies:
   - AmazonEC2FullAccess
   - AmazonVPCFullAccess
   - IAMFullAccess
   - AmazonS3FullAccess
   - AmazonDynamoDBFullAccess
   - CloudWatchFullAccess
4. **EC2 Key Pair** named `devops-challenge-key` created in `us-east-1`
5. **DockerHub account** with an access token generated
6. **GitHub personal access token** with `repo` scope

---

## Deployment Guide

### Step 1 — Bootstrap the Terraform Backend

This step creates the S3 bucket and DynamoDB table used for remote state management.
Run this once before the first deployment.

For Linux/Mac:
```bash
chmod +x terraform/bootstrap-backend.sh
./terraform/bootstrap-backend.sh
```

For Windows (AWS CLI):
```powershell
aws s3api create-bucket --bucket felix-devops-challenge-tfstate --region us-east-1
aws s3api put-bucket-versioning --bucket felix-devops-challenge-tfstate --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket felix-devops-challenge-tfstate --server-side-encryption-configuration '{\"Rules\":[{\"ApplyServerSideEncryptionByDefault\":{\"SSEAlgorithm\":\"AES256\"}}]}'
aws dynamodb create-table --table-name felix-devops-challenge-terraform-locks --attribute-definitions AttributeName=LockID,AttributeType=S --key-schema AttributeName=LockID,KeyType=HASH --billing-mode PAY_PER_REQUEST --region us-east-1
```

### Step 2 — Configure Variables

Copy the example tfvars file and fill in your values:

```bash
cp terraform/environments/dev/terraform.tfvars.example terraform/environments/dev/terraform.tfvars
```

Edit `terraform.tfvars` and set the following:

| Variable | Description |
|---|---|
| key_name | Name of your EC2 key pair |
| jenkins_admin_password | Password for Jenkins admin user |
| dockerhub_username | Your DockerHub username |
| dockerhub_token | Your DockerHub access token |
| github_repo_url | HTTPS URL of this repository |
| github_token | GitHub personal access token |

Note: `terraform.tfvars` is listed in `.gitignore` and will never be committed.

### Step 3 — Deploy

```bash
cd terraform/environments/dev
terraform init
terraform apply
```

Type `yes` when prompted. Terraform will provision all AWS resources in approximately
2-3 minutes. The EC2 instance will then run the userdata bootstrap script which
installs and configures all services. Allow 10-15 minutes for the full bootstrap
to complete.

### Step 4 — Access Services

After the bootstrap completes, the following services are available:

| Service | URL | Default Credentials |
|---|---|---|
| Application | http://\<EC2_PUBLIC_IP\>:30080 | N/A |
| Jenkins | http://\<EC2_PUBLIC_IP\>:8080 | admin / (set in tfvars) |
| Prometheus | http://\<EC2_PUBLIC_IP\>:30090 | N/A |
| Grafana | http://\<EC2_PUBLIC_IP\>:30030 | admin / admin |

The EC2 public IP is printed as a Terraform output after `terraform apply`.

### Step 5 — Teardown

To destroy all AWS resources and stop incurring costs:

```bash
cd terraform/environments/dev
terraform destroy
```

Note: The S3 bucket and DynamoDB table created in Step 1 are not destroyed
by `terraform destroy`. Delete them manually from the AWS console if no longer needed.

---

## CI/CD Pipeline

The Jenkins pipeline is defined in `jenkins/Jenkinsfile` and consists of six stages:

| Stage | Description |
|---|---|
| Checkout | Pulls the latest code from the GitHub repository |
| Build | Builds the Docker image tagged with build number and git commit hash |
| Test | Runs the application test suite inside the container |
| Push | Pushes the versioned image and latest tag to DockerHub |
| Deploy | Runs `kubectl set image` to trigger a rolling update on k3s |
| Verify | Prints pod, deployment and service status to the build log |

### Trigger Mechanism

Jenkins polls the GitHub repository every 2 minutes for changes (SCM polling).
When a change is detected on the `main` branch, the pipeline runs automatically.

### Why SCM Polling Instead of Webhooks

GitHub webhooks require a publicly accessible URL with a valid DNS name to deliver
push events. Since this deployment does not configure a custom domain or DNS, webhooks
cannot be used. SCM polling achieves the same result with a maximum delay of 2 minutes
between a code push and pipeline execution. In a production environment with DNS
configured, webhooks would be used instead for immediate triggering.

### Rollback

If the Deploy stage fails, the pipeline automatically runs `kubectl rollout undo`
to restore the previous working version of the application.

### Image Tagging Strategy

Each build produces two Docker image tags:
- `felixanxy/sample-app:<buildNumber>-<gitShortHash>` — immutable, traceable tag
- `felixanxy/sample-app:latest` — always points to the most recent successful build

---

## Monitoring

### Application Metrics — Prometheus

Prometheus is deployed as a Kubernetes workload in the `monitoring` namespace.
It is configured to scrape metrics from the application, Prometheus itself,
and all pods with prometheus scrape annotations.

Access Prometheus at: `http://<EC2_PUBLIC_IP>:30090`

### Visualisation — Grafana

Grafana is deployed alongside Prometheus in the `monitoring` namespace.
Prometheus is pre-configured as the default datasource.

Access Grafana at: `http://<EC2_PUBLIC_IP>:30030`
Default credentials: `admin / admin` (change after first login)

### Infrastructure Metrics — AWS CloudWatch

The CloudWatch Agent runs on the EC2 instance and ships the following to CloudWatch:

**Metrics:**
- CPU usage (idle, user, system)
- Memory usage (used percent, available, total)
- Disk usage (used percent)

**Log Groups:**
- `/devops-challenge/dev/syslog` — system logs
- `/devops-challenge/dev/userdata` — bootstrap script logs
- `/devops-challenge/dev/jenkins` — Jenkins application logs

---

## Multi-Environment Support

The Terraform configuration supports three environments — dev, staging, and prod —
using the same reusable modules with different variable values per environment.

| Environment | Instance Type | Volume | VPC CIDR | SSH Access |
|---|---|---|---|---|
| dev | m7i-flex.large | 30GB | 10.0.0.0/16 | Open (0.0.0.0/0) |
| staging | t3.medium | 40GB | 10.1.0.0/16 | Restricted |
| prod | t3.large | 60GB | 10.2.0.0/16 | Bastion only |

Each environment maintains its own isolated:
- VPC and networking resources
- EC2 instance and Elastic IP
- Terraform state file in S3 (`dev/terraform.tfstate`, `staging/terraform.tfstate`, etc.)

To deploy a different environment:
```bash
cd terraform/environments/staging
terraform init
terraform apply
```

Only the `dev` environment is deployed for this assessment. The `staging` and `prod`
environments demonstrate the capability to deploy to multiple environments using the
same infrastructure code with different configurations.

---

## Design Decisions

### k3s Instead of EKS

k3s is a lightweight, fully compliant Kubernetes distribution that runs on a single
EC2 instance. It was chosen over AWS EKS for the following reasons:

- EKS incurs significant additional cost (cluster fee plus node group instances)
- k3s provides the same Kubernetes API and kubectl compatibility
- k3s is appropriate for a single-node development deployment
- It demonstrates Kubernetes knowledge without the overhead of a managed service

In a production environment, EKS would be the appropriate choice for its managed
control plane, auto-scaling, and high availability.

### Single EC2 Instance for Jenkins and k3s

Jenkins and k3s are co-located on the same EC2 instance to minimise cost. In a
production environment these would run on separate instances or Jenkins would be
replaced by a managed CI/CD service to avoid resource contention and provide
better isolation.

### DockerHub Instead of Amazon ECR

DockerHub was chosen as the container registry to simplify the pipeline configuration.
Using ECR would require additional IAM permissions for the Jenkins pipeline and
more complex authentication setup. In a production AWS-native environment, ECR
would be preferred for tighter IAM integration and reduced data transfer costs.

### SCM Polling Instead of Webhooks

GitHub webhooks require a publicly accessible URL with DNS configured. Since no
domain or DNS is configured for this deployment, Jenkins polls the GitHub repository
every 2 minutes instead. In a production environment with DNS and SSL configured,
webhooks would replace polling for immediate pipeline triggering.

### No Custom Domain or DNS

Configuring a custom domain would require purchasing a domain name and setting up
Route 53 or an external DNS provider. All services are accessed directly via the
EC2 public IP and their respective ports. This is documented as a known limitation.

### Elastic IP

An Elastic IP is attached to the EC2 instance to ensure the public IP address
remains consistent across instance reboots. Without this, AWS would assign a new
public IP each time the instance stops and starts.

### Jenkins Configuration as Code (JCasC)

Jenkins is fully configured via the Configuration as Code plugin. This means the
admin user, credentials (DockerHub, GitHub), and the pipeline job are all created
automatically when Jenkins starts. No manual configuration through the UI is required.

---

**Limitations:**
- No custom domain or SSL/TLS — all services are accessed over HTTP via the EC2 public IP
- No auto-scaling — a single EC2 instance hosts all workloads
- No high availability — if the EC2 instance goes down, all services are unavailable
- No persistent storage for Prometheus or Grafana — data is lost if pods restart
- Jenkins and k3s share the same instance resources which may cause contention under load
- No security scanning implemented in the pipeline — Trivy image scanning and static
  code analysis would be added in a production pipeline
- Grafana default credentials (admin/admin) should be changed after first login
- SSH access is open to 0.0.0.0/0 in dev — this should be restricted in staging and prod