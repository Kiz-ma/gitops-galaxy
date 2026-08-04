Write-Host "Installing HashiCorp Vault..."
helm repo add hashicorp https://helm.releases.hashicorp.com
helm repo update
helm upgrade --install vault hashicorp/vault --namespace vault --create-namespace --set server.dev.enabled=true

Write-Host "Installing External Secrets Operator..."
helm repo add external-secrets https://charts.external-secrets.io
helm repo update
helm upgrade --install external-secrets external-secrets/external-secrets --namespace external-secrets --create-namespace --set installCRDs=true

Write-Host "Waiting for Vault to be ready..."
Start-Sleep -Seconds 10
kubectl wait --for=condition=ready pod -l app.kubernetes.io/name=vault -n vault --timeout=120s

Write-Host "Configuring Vault with dummy database password..."
kubectl exec -n vault vault-0 -- vault kv put secret/database password="supersecurepassword123"
kubectl apply -f vault/vault-secret-store.yaml
kubectl apply -f vault/database-external-secret.yaml

Write-Host "Vault setup complete!"
