# GitOps Galaxy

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
- `kubectl`, `helm`, `git`, and the **ArgoCD CLI** (`argocd`) installed locally
- Docker (for building local images)

*Note: On Windows, you can install the ArgoCD CLI via `winget install -e --id argoproj.argocd`*

### 1. Start Minikube & Enable Addons
Because we are running multiple databases, Vault, and three application environments, Minikube needs sufficient resources to prevent timeout errors
```bash
minikube start --cpus=8 --memory=16384
minikube addons enable ingress
```

### 2. Push Code to Git
ArgoCD reads directly from the Git repository, not your local files. Ensure your repository is up to date:
```bash
git add .
git commit -m "Initialize GitOps Galaxy"
git push origin main
```

### 3. Initialize ArgoCD & Provide Git Access
Run the setup script to install ArgoCD:
```bash
./argocd/install.sh
```
Next, give ArgoCD the credentials to read your Gitea repository (Replace `YOUR_USERNAME` and `YOUR_TOKEN`):
```bash
kubectl create secret generic gitea-repo-creds -n argocd --from-literal=url=https://gitea.kood.tech/kenetjets/gitops-galaxy.git --from-literal=username=YOUR_USERNAME --from-literal=password=YOUR_TOKEN --from-literal=project=gitops-galaxy --from-literal=type=git
kubectl label secret gitea-repo-creds -n argocd argocd.argoproj.io/secret-type=repository
```

### 4. Deploy Vault & External Secrets
Run the setup script to install HashiCorp Vault and the External Secrets Operator. This will also inject the dummy database password into Vault:
```bash
./vault/setup-vault.sh
```

### 5. Deploy the Database
Apply the ArgoCD App to deploy PostgreSQL using the Bitnami Helm chart:
```bash
kubectl apply -f argocd/apps/database.yaml
```

### 6. Deploy the Application Environments
Apply the ArgoCD AppProject and Applications for Dev, Staging, and Production. ArgoCD will instantly detect them and begin pulling the Helm charts from Git!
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
If you prefer not to have Jenkins commit the image tags directly, you can push a semver image tag to the registry. The **ArgoCD Image Updater** (configured via annotations on the ArgoCD Apps) will automatically detect the new image and perform a Git write-back to update the repository
