#!/bin/bash
set -e

echo "Installing ArgoCD..."
helm repo add argo https://argoproj.github.io/argo-helm
helm repo update

# Install ArgoCD in the argocd namespace
helm upgrade --install argocd argo/argo-cd \
  --namespace argocd --create-namespace \
  --set server.extraArgs="{--insecure}"

echo "Installing ArgoCD Image Updater..."
helm upgrade --install argocd-image-updater argo/argocd-image-updater \
  --namespace argocd \
  --set config.argocd.grpcWeb=true \
  --set config.registries[0].name=DockerHub \
  --set config.registries[0].api_url=https://registry.hub.docker.com \
  --set config.registries[0].ping=yes \
  --set authScripts.enabled=true

echo "Applying RBAC Configuration..."
kubectl apply -f rbac-config-cm.yaml -n argocd

echo "Installation complete."
