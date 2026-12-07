#!/usr/bin/env bash
# Recrée la plateforme locale complète sur kind (1 nœud).
# Rejouable : chaque étape vérifie ou met à jour ce qui existe déjà.
# Aucun secret n'est écrit dans Git : ils sont saisis au clavier.
set -euo pipefail

CLUSTER=platform-local
cd "$(dirname "$0")/.."

step() { printf '\n\033[1;34m==> %s\033[0m\n' "$*"; }
vault_exec() { kubectl -n vault exec -i vault-0 -- "$@"; }

# 1. Cluster ------------------------------------------------------------------
step "Cluster kind ($CLUSTER)"
if ! kind get clusters | grep -qx "$CLUSTER"; then
  kind create cluster --config kind/cluster.yaml
fi
kubectl config use-context "kind-$CLUSTER"
kubectl wait --for=condition=Ready nodes --all --timeout=180s

# 2. Dépôts Helm --------------------------------------------------------------
step "Dépôts Helm"
helm repo add argo https://argoproj.github.io/argo-helm >/dev/null 2>&1 || true
helm repo add hashicorp https://helm.releases.hashicorp.com >/dev/null 2>&1 || true
helm repo add external-secrets https://charts.external-secrets.io >/dev/null 2>&1 || true
helm repo add jetstack https://charts.jetstack.io >/dev/null 2>&1 || true
helm repo update >/dev/null

# 3. Argo CD léger ------------------------------------------------------------
step "Argo CD (sans Dex ni notifications)"
helm upgrade --install argocd argo/argo-cd -n argocd --create-namespace \
  --set dex.enabled=false --set notifications.enabled=false --wait

# 4. Vault (dev) --------------------------------------------------------------
step "Vault en mode dev"
helm upgrade --install vault hashicorp/vault -n vault --create-namespace \
  --set server.dev.enabled=true --set injector.enabled=false --wait
kubectl -n vault wait --for=condition=Ready pod/vault-0 --timeout=180s

# 5. ESO ----------------------------------------------------------------------
step "External Secrets Operator"
helm upgrade --install external-secrets external-secrets/external-secrets \
  -n external-secrets --create-namespace --wait

# 6. Configuration de Vault ---------------------------------------------------
step "Vault : auth Kubernetes, policy eso-read, rôle external-secrets"
vault_exec vault auth list | grep -q '^kubernetes/' || vault_exec vault auth enable kubernetes
vault_exec vault write auth/kubernetes/config kubernetes_host=https://kubernetes.default.svc
vault_exec vault policy write eso-read - < platform/vault/eso-read.hcl
vault_exec vault write auth/kubernetes/role/external-secrets \
  bound_service_account_names=external-secrets \
  bound_service_account_namespaces=external-secrets \
  policies=eso-read ttl=1h

# 7. Secrets (saisis au clavier, jamais affichés) -----------------------------
step "Secrets"
read -rsp "Mot de passe Postgres local (au choix) : " PG_PWD; echo
read -rp  "Utilisateur GitHub : " GH_USER
read -rsp "Jeton GHCR (write:packages) : " GHCR_TOKEN; echo
read -rsp "Jeton GitHub pour Kargo (Contents: read/write) : " KARGO_TOKEN; echo

printf %s "$PG_PWD"      | vault_exec vault kv put secret/orders/local/db   username=orders   password=-
printf %s "$PG_PWD"      | vault_exec vault kv put secret/orders/preprod/db username=orders   password=-
printf %s "$GHCR_TOKEN"  | vault_exec vault kv put secret/ci/ghcr           username="$GH_USER" token=-
printf %s "$KARGO_TOKEN" | vault_exec vault kv put secret/ci/github-kargo   username="$GH_USER" token=-

# 8. Postgres local -----------------------------------------------------------
step "Postgres (namespace data)"
kubectl create namespace data --dry-run=client -o yaml | kubectl apply -f -
kubectl -n data create secret generic postgres-auth \
  --from-literal=username=orders \
  --from-file=password=<(printf %s "$PG_PWD") \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f local/k8s/postgres.yaml
unset PG_PWD GHCR_TOKEN KARGO_TOKEN

# 9. GitOps : Argo CD reprend la main ------------------------------------------
step "App-of-Apps : root"
kubectl apply -f gitops/bootstrap/root.yaml

# 10. cert-manager + Kargo ----------------------------------------------------
step "cert-manager"
helm upgrade --install cert-manager jetstack/cert-manager -n cert-manager --create-namespace \
  --set crds.enabled=true --wait

step "Kargo"
read -rsp "Mot de passe admin Kargo (au choix) : " KARGO_PWD; echo
KARGO_HASH=$(htpasswd -bnBC 10 "" "$KARGO_PWD" | tr -d ':\n')
KARGO_KEY=$(openssl rand -base64 48 | tr -d '=+/' | head -c 32)
unset KARGO_PWD
helm upgrade --install kargo oci://ghcr.io/akuity/kargo-charts/kargo -n kargo --create-namespace \
  --set api.adminAccount.passwordHash="$KARGO_HASH" \
  --set api.adminAccount.tokenSigningKey="$KARGO_KEY" \
  --set externalWebhooksServer.enabled=false \
  --wait

# 11. Bilan -------------------------------------------------------------------
step "Bilan"
kubectl get nodes
kubectl get applications -n argocd
kubectl get pods -A | grep -v -E 'Running|Completed' || echo "Tous les pods sont Running ou Completed."
echo
echo "Argo CD : mot de passe admin initial →"
echo "  kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo"