#!/bin/bash
set -e

echo "Installing HashiCorp Vault..."
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update

helm upgrade --install vault hashicorp/vault \
  --namespace vault --create-namespace \
  --set server.dev.enabled=true \
  --set server.dev.devRootTokenId="root"

echo "Waiting for Vault to start..."
sleep 15

# Forward port in background if needed to interact via vault CLI
# kubectl port-forward -n vault svc/vault 8200:8200 &

echo "Configuring Vault..."
# Exec into the vault pod to put the secret
kubectl exec -n vault vault-0 -- vault kv put secret/database \
  postgres-password="supersecurepassword123"

echo "Installing External Secrets Operator..."
helm repo add external-secrets https://charts.external-secrets.io
helm repo update

helm upgrade --install external-secrets external-secrets/external-secrets \
  --namespace external-secrets --create-namespace \
  --set installCRDs=true

echo "Applying ClusterSecretStore for Vault..."
cat <<EOF | kubectl apply -f -
apiVersion: external-secrets.io/v1beta1
kind: ClusterSecretStore
metadata:
  name: vault-backend
spec:
  provider:
    vault:
      server: "http://vault.vault:8200"
      path: "secret"
      version: "v2"
      auth:
        tokenSecretRef:
          name: vault-token
          key: token
          namespace: external-secrets
EOF

# Create the Vault token secret for External Secrets Operator
kubectl create secret generic vault-token \
  --from-literal=token=root \
  -n external-secrets \
  --dry-run=client -o yaml | kubectl apply -f -

echo "Vault and External Secrets Setup Complete."
