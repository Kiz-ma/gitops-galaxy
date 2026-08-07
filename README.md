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
Because we are running multiple databases, Vault, Prometheus, and three application environments, Minikube needs sufficient resources to prevent timeout errors.

**Windows & Linux:**
```bash
minikube start --cpus=8 --memory=16384
minikube addons enable ingress
```

> [!IMPORTANT]
> Find your Minikube IP by running `minikube ip`. If your IP is NOT `192.168.59.101`, you **must** update the `host` value in `environments/dev/values.yaml`, `environments/staging/values.yaml`, and `environments/prod/values.yaml` to match your IP (e.g., `dev.YOUR_IP.nip.io`).

### 2. Push Code to Git
ArgoCD reads directly from the Git repository, not your local files. Ensure your repository is up to date:

**Windows & Linux:**
```bash
git add .
git commit -m "Initialize GitOps Galaxy"
git push origin main
```

### 3. Initialize ArgoCD
Run the setup script to install ArgoCD and its Image Updater.

**Linux / macOS:**
```bash
./argocd/install.sh
```

**Windows (PowerShell):**
```powershell
.\argocd\install.ps1
```

Next, give ArgoCD the credentials to read your Gitea repository (Replace `YOUR_USERNAME` and `YOUR_TOKEN`):

**Windows & Linux:**
```bash
kubectl create secret generic gitea-repo-creds -n argocd --from-literal=url=https://gitea.kood.tech/kenetjets/gitops-galaxy.git --from-literal=username=YOUR_USERNAME --from-literal=password=YOUR_TOKEN --from-literal=project=gitops-galaxy --from-literal=type=git
kubectl label secret gitea-repo-creds -n argocd argocd.argoproj.io/secret-type=repository
```

### 4. Deploy Vault & External Secrets
Run the setup script to install HashiCorp Vault and the External Secrets Operator. This will also inject the dummy database password into Vault securely.

**Linux / macOS:**
```bash
./vault/setup-vault.sh
```

**Windows (PowerShell):**
```powershell
.\vault\setup-vault.ps1
```

### 5. Install Prometheus (Metrics)
Our application relies on Prometheus to gather live CPU and memory metrics for the dashboard. Install the full stack into the `monitoring` namespace:

**Windows & Linux:**
```bash
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm install prometheus prometheus-community/kube-prometheus-stack -n monitoring --create-namespace
```

### 6. Deploy the Database
Apply the ArgoCD App to deploy PostgreSQL using the Bitnami Helm chart:

**Windows & Linux:**
```bash
kubectl apply -f argocd/apps/database.yaml
```

### 7. Deploy the Application Environments
Apply the ArgoCD AppProject and Applications for Dev, Staging, and Production. ArgoCD will instantly detect them and begin pulling the Helm charts from Git!

**Windows & Linux:**
```bash
kubectl apply -f argocd/project.yaml
kubectl apply -f argocd/apps/galaxy-dev-app.yaml
kubectl apply -f argocd/apps/galaxy-staging-app.yaml
kubectl apply -f argocd/apps/galaxy-prod-app.yaml
```

### 8. Accessing the Services (Port-Forwarding)
To access the internal UI dashboards for the infrastructure tools, use `kubectl port-forward` in a separate terminal window:

**ArgoCD UI:**
```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
# Access at: https://localhost:8080
# Default Username: admin
# Get Password (Linux/macOS): kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}" | base64 -d
# Get Password (PowerShell): [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String((kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath="{.data.password}")))
```

**Jenkins UI:**
```bash
kubectl port-forward svc/jenkins -n cicd 8081:8080
# Access at: http://localhost:8081
# Default Username: admin
# Get Initial Password (Linux/macOS): kubectl exec -n cicd jenkins-0 -- cat /var/jenkins_home/secrets/initialAdminPassword
# Get Initial Password (PowerShell): kubectl exec -n cicd jenkins-0 -- cat /var/jenkins_home/secrets/initialAdminPassword
```

**Grafana Dashboard:**
```bash
kubectl port-forward svc/prometheus-grafana -n monitoring 3000:80
# Access at: http://localhost:3000
# Default Username: admin
# Get Password (Linux/macOS): kubectl get secret --namespace monitoring prometheus-grafana -o jsonpath="{.data.admin-password}" | base64 -d
# Get Password (PowerShell): [System.Text.Encoding]::UTF8.GetString([System.Convert]::FromBase64String((kubectl get secret --namespace monitoring prometheus-grafana -o jsonpath="{.data.admin-password}")))
```

**Vault UI:**
```bash
kubectl port-forward svc/vault -n vault 8200:8200
# Access at: http://localhost:8200
# Login Method: Token
# Get Initial Root Token (Linux/macOS): kubectl exec -n vault vault-0 -- cat /vault/data/init.json | grep root_token | awk -F'"' '{print $4}'
# Get Initial Root Token (PowerShell): (kubectl exec -n vault vault-0 -- cat /vault/data/init.json | Select-String root_token).ToString().Split('"')[3]
```

**Prometheus UI:**
```bash
kubectl port-forward svc/prometheus-kube-prometheus-prometheus -n monitoring 9090:9090
# Access at: http://localhost:9090
```

**HashiCorp Vault UI:**
```bash
kubectl port-forward svc/vault -n vault 8200:8200
# Access at: http://localhost:8200
# Authentication Method: Token
# Token: root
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
