# platform-eks-gitops

Plateforme Cloud Native sur AWS, construite étape par étape pour pratiquer
en conditions réelles : EKS, Terraform, Jenkins, Helm, Argo CD, Kargo,
HashiCorp Vault et Kafka.

Projet personnel mené en parallèle de ma mission d'ingénieure DevOps,
pour garder la main sur AWS et Terraform (certifiée AWS Solutions Architect
Associate et Terraform Associate). Chaque étape est documentée sur
[LinkedIn](https://www.linkedin.com/in/nelly-guepnang).

## Architecture cible

```mermaid
flowchart LR
  dev[git push] --> jenkins[Jenkins]
  jenkins --> ecr[(Amazon ECR)]
  ecr --> kargo[Kargo]
  kargo --> git[(Git)]
  git --> argo[Argo CD]
  argo --> eks[Amazon EKS]
  eks --> aurora[(Aurora PostgreSQL)]
  eks --> msk[(Amazon MSK)]
  eks --> vault[Vault + External Secrets]
```

**Principe :** la CI construit, le GitOps déploie. L'infrastructure est
100 % Terraform, et aucun secret n'est stocké dans Git.

## Progression

- [x] 0. Sécurisation du compte AWS (MFA, budget, IAM Identity Center)
- [x] 1. Poste de travail et CLI AWS en SSO
- [x] 2. API Python conteneurisée (Dockerfile multi-stage, non-root)
- [x] 3. Kubernetes local (kind) et chart Helm
- [x] 4. PostgreSQL et Kafka sur Kubernetes
- [x] 5. Gestion des secrets : Vault et External Secrets Operator
- [x] 6. GitOps avec Argo CD
- [x] 7. CI avec Jenkins (Shared Library, agents Kubernetes)
- [x] 8. Terraform + EKS : VPC 3 AZ, état S3 avec verrou natif, EKS Graviton ARM64, Argo CD
- [x] 9. Services AWS : Aurora + Secrets Manager + ESO (Pod Identity), ECR, MSK, OpenSearch (VPC)
- [x] 10. Kargo : Warehouse GHCR, local (auto) → preprod (manuel), PromotionTask réutilisable, jeton Git via Vault
- [ ] 11. Troubleshooting en conditions réelles

## Structure du dépôt

| Dossier | Contenu |
|---|---|
| `app/orders/` | API FastAPI et son Dockerfile |
| `helm/orders/` | Chart Helm de l'application |
| `local/` | Cluster kind et valeurs pour l'environnement local |
| `terraform/` | Infrastructure AWS (à venir) |
| `gitops/` | Applications Argo CD (à venir) |
| `jenkins/` | Pipelines et Shared Library (à venir) |

## Lancer le projet en local

Prérequis : Docker, kind, kubectl, Helm.

```bash
# 1. Construire l'image
docker build -t orders-api:0.1.0 app/orders

# 2. Créer le cluster et y charger l'image
kind create cluster --config local/kind-config.yaml
kind load docker-image orders-api:0.1.0 --name platform-local

# 3. Déployer avec Helm
helm install orders helm/orders -n orders-local --create-namespace -f local/values-local.yaml

# 4. Tester
kubectl -n orders-local port-forward svc/orders-api 8080:80
curl localhost:8080/health/live
```

## Ce que j'ai appris

- **Lire les messages d'erreur jusqu'au bout** : `sts.json.amazonaws.com`
  révélait une région mal configurée.
- **Helm ignore les clés inconnues** : un `--set replicat=2` passe sans
  erreur. La parade est un `values.schema.json`.
- **`STATUS: deployed` ne prouve pas que l'application fonctionne** :
  en CI/CD, il faut ajouter `--wait` et le rollback automatique en cas d'échec.
- **Un message invalide peut bloquer tout un consumer** (poison pill) : il plante,
  redémarre, relit le même message, et ainsi de suite. Parade : ignorer ou isoler
  les messages illisibles (Dead Letter Queue) au lieu de planter.
## Auteure

Nelly Guepnang, ingénieure DevOps / Platform Engineering.