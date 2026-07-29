# GitOps Galaxy 🌌

Welcome to **GitOps Galaxy**, the modern, industry-leading Kubernetes deployment strategy for our expanding applications. This repository contains the complete infrastructure as code, application source, and CI/CD pipelines needed to run our services robustly, securely, and scalably using GitOps principles.

## Project Overview

GitOps Galaxy leverages standard Cloud-Native tools to simplify Kubernetes operations:
- **Helm**: Used to template our applications (`frontend`, `backend`) into dynamic, reusable charts, as well as deploy our Database.
- **ArgoCD**: Implements GitOps continuous delivery. ArgoCD monitors this repository and automatically synchronizes the live Kubernetes state with our declarative definitions.
- **Multi-Environment Promotion**: We use namespace segregation (`dev`, `staging`, `prod`) driven by environment-specific Helm `values.yaml` files.
- **External Secrets (Vault)**: Securely stores database passwords in HashiCorp Vault, syncing them into Kubernetes using the External Secrets Operator.

## Setup Instructions

### Prerequisites
- A running Kubernetes cluster (e.g., Minikube)
- `kubectl`, `helm`, and `git` installed locally
- Docker (for building local images)

### 1. Initialize ArgoCD
Run the setup script to install ArgoCD and the Image Updater:
```bash
./argocd/install.sh
```

### 2. Deploy Vault & External Secrets
Run the setup script to install HashiCorp Vault and the External Secrets Operator. This will also inject the dummy database password into Vault:
```bash
./vault/setup-vault.sh
```

### 3. Deploy the Database
Apply the ArgoCD App to deploy PostgreSQL using the Bitnami Helm chart:
```bash
kubectl apply -f argocd/apps/database.yaml
```

### 4. Deploy the Application Environments
Apply the ArgoCD AppProject and Applications for Dev, Staging, and Production:
```bash
kubectl apply -f argocd/project.yaml
kubectl apply -f argocd/apps/galaxy-dev-app.yaml
kubectl apply -f argocd/apps/galaxy-staging-app.yaml
kubectl apply -f argocd/apps/galaxy-prod-app.yaml
```

## Usage Guide

### Continuous Deployment
Any changes committed to the `helm/gitops-galaxy` directory or the `environments/*/values.yaml` files will be automatically detected by ArgoCD. ArgoCD continuously reconciles the state, auto-healing any configuration drift in the cluster.

### CI/CD Pipeline & Promotion
Our `Jenkinsfile` orchestrates the complete lifecycle:
1. **Build & Scan**: Builds new Docker images and scans them with Trivy.
2. **Deploy to Dev**: Updates `environments/dev/values.yaml` with the new image tag and commits it to Git. Syncs the Dev ArgoCD app.
3. **Integration Tests**: Tests the new version in the Dev namespace.
4. **Promote**: Successive promotions update the Staging and Production `values.yaml` and trigger ArgoCD syncs.
5. **Rollback**: If the pipeline fails at any stage, a `git revert` is performed and ArgoCD apps are synced to restore the previous state.

### Image Updater
If you prefer not to have Jenkins commit the image tags directly, you can push a semver image tag to the registry. The **ArgoCD Image Updater** (configured via annotations on the ArgoCD Apps) will automatically detect the new image and perform a Git write-back to update the repository.
