# platform-eks-gitops

Plateforme Cloud Native sur AWS, construite étape par étape pour pratiquer
en conditions réelles : EKS, Terraform, Jenkins, Helm, Argo CD, Kargo,
HashiCorp Vault, Kafka et les services managés AWS.

Projet personnel mené en parallèle de ma mission d'ingénieure DevOps,
pour garder la main sur AWS et Terraform (certifiée AWS Solutions Architect
Associate et Terraform Associate). Chaque étape est documentée sur
[LinkedIn](https://www.linkedin.com/in/nelly-guepnang).

## Architecture

```mermaid
flowchart LR
  dev[git push] --> jenkins[Jenkins]
  jenkins --> reg[(GHCR / ECR)]
  reg --> kargo[Kargo]
  kargo -->|commit du tag| git[(Git)]
  git --> argo[Argo CD]
  argo --> k8s[kind / Amazon EKS]
  k8s --> db[(PostgreSQL / Aurora)]
  k8s --> kafka[(Kafka Strimzi / MSK)]
  k8s --> os[(OpenSearch)]
  secrets[Vault / Secrets Manager] --> eso[External Secrets] --> k8s
```

**Principes :**

- **La CI construit, le GitOps déploie.** Jenkins n'a aucun accès au cluster
  de l'application.
- **Personne ne modifie un tag à la main.** Kargo détecte chaque nouvelle image,
  la promeut automatiquement en local, et la promotion vers preprod reste une
  décision humaine tracée.
- **L'infrastructure est 100 % Terraform**, recréable puis détruite à chaque session.
- **Aucun secret dans Git** : Vault en local, AWS Secrets Manager sur AWS,
  toujours injectés par External Secrets Operator.

## Progression

- [x] 0. Sécurisation du compte AWS (MFA, budget, IAM Identity Center)
- [x] 1. Poste de travail et CLI AWS en SSO
- [x] 2. API Python conteneurisée (Dockerfile multi-stage, non-root)
- [x] 3. Kubernetes local (kind) et chart Helm
- [x] 4. PostgreSQL et Kafka sur Kubernetes
- [x] 5. Gestion des secrets : Vault et External Secrets Operator
- [x] 6. GitOps avec Argo CD (App-of-Apps, ApplicationSet)
- [x] 7. CI avec Jenkins (JCasC, Job DSL, Shared Library, agents Kubernetes, Kaniko)
- [x] 8. Terraform + EKS : VPC 3 AZ, état S3 avec verrou natif, EKS Graviton ARM64, Argo CD
- [x] 9. Services AWS : Aurora + Secrets Manager + ESO (Pod Identity), ECR, MSK, OpenSearch (VPC)
- [x] 10. Kargo : Warehouse GHCR, local (auto) → preprod (manuel), PromotionTask réutilisable, jeton Git via Vault
- [ ] 11. Troubleshooting en conditions réelles (exercices : `scripts/chaos.sh`)

## Structure du dépôt

| Dossier | Contenu |
|---|---|
| `app/orders/` | API FastAPI, consumer Kafka et Dockerfile |
| `helm/orders/` | Chart Helm de l'application, avec `values.schema.json` |
| `local/` | Valeurs par environnement (`local`, `preprod`, `eks`) et manifests Postgres / Kafka |
| `kind/` | Configuration du cluster kind (1 nœud) |
| `platform/` | ClusterSecretStore Vault (`vault/`) et AWS Secrets Manager (`eks/`) |
| `gitops/` | App-of-Apps (`bootstrap/`), Applications locales (`apps/`) et EKS (`eks/`) |
| `jenkins/` | Valeurs du chart (JCasC), Shared Library, secret de push |
| `kargo/` | Projet, Warehouse, Stages et PromotionTask |
| `terraform/` | `bootstrap/` (état S3 + budget) et `platform/` (VPC, EKS, ECR, Aurora, MSK, OpenSearch) |
| `scripts/` | `bootstrap-kind.sh` (recrée la plateforme locale) et `chaos.sh` (exercices de diagnostic) |

## Relancer le projet

Tout est décrit dans ce dépôt, sauf les secrets, qui sont saisis au clavier
au lancement et ne sont jamais écrits dans Git.

### Prérequis

| Outil | Rôle |
|---|---|
| Docker Desktop (6 Go de RAM minimum) | moteur des conteneurs pour kind |
| kind, kubectl, helm | cluster local et déploiements |
| terraform ≥ 1.10, AWS CLI v2 | partie AWS |
| `htpasswd`, `openssl` | hash du mot de passe admin de Kargo |

Deux jetons GitHub sont nécessaires :

- **GHCR** : jeton classique avec `write:packages`, pour publier l'image.
- **Kargo** : jeton *fine-grained* limité à ce dépôt, avec *Contents* en
  lecture et écriture. Il expire au bout de 30 jours : le recréer s'il a expiré.

### En local (environ 10 minutes)

```bash
git pull
./scripts/bootstrap-kind.sh
```

Le script :

1. crée un cluster kind à un seul nœud (`kind/cluster.yaml`) ;
2. installe Argo CD (sans Dex ni notifications), Vault en mode dev,
   External Secrets Operator, Postgres, cert-manager et Kargo ;
3. configure Vault : authentification Kubernetes, policy `eso-read`,
   rôle `external-secrets` ;
4. demande les secrets au clavier et les range dans Vault ;
5. applique l'App-of-Apps `root` : Argo CD recrée ensuite tout le reste
   depuis Git (`orders-local`, `orders-preprod`, `platform-config`,
   le projet Kargo `orders`).

Le script est rejouable : en cas d'erreur, on corrige puis on le relance.

**Accès aux interfaces**

```bash
kubectl -n argocd port-forward svc/argocd-server 8080:443   # https://localhost:8080 (admin)
kubectl -n kargo port-forward svc/kargo-api 8444:443        # https://localhost:8444 (admin)
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
```

**Composants éteints par défaut**, pour économiser la mémoire :

- **Kafka** : le notifier est à `notifierReplicas: 0`. Pour le rallumer,
  réinstaller l'opérateur Strimzi, lancer `kubectl apply -f local/k8s/kafka.yaml`,
  puis passer `notifierReplicas` à 1.
- **Jenkins** : `git mv gitops/disabled-jenkins.yaml gitops/apps/jenkins.yaml`,
  puis commit et push.

**Arrêt** : `kind delete cluster --name platform-local`

### Sur AWS (environ 30 minutes, à détruire ensuite)

Le socle `terraform/bootstrap` (bucket d'état S3 et alerte budget) reste en
place en permanence. Pour le reste :

```bash
aws sso login --profile nelly-admin && export AWS_PROFILE=nelly-admin
cd terraform/platform
terraform init
terraform plan -out=tfplan && terraform apply tfplan
```

Puis :

1. `aws eks update-kubeconfig --name platform-eks --region eu-west-3 --alias eks` ;
2. installer Argo CD et ESO avec Helm, puis
   `kubectl apply -f platform/eks/cluster-secret-store.yaml` ;
3. pousser l'image dans ECR (`terraform output -raw ecr_url`) ;
4. mettre à jour `local/values-eks.yaml` : le **nom du secret Aurora**
   (`rds!cluster-…`) et l'**adresse MSK** changent à chaque recréation ;
5. `kubectl apply -f gitops/eks/orders-eks.yaml`.

**À la fin, toujours :**

```bash
kubectl delete -f gitops/eks/orders-eks.yaml
kubectl get svc -A | grep LoadBalancer      # doit être vide
terraform destroy
```

Coût indicatif : environ 0,25 $/h pour EKS seul, environ 0,60 $/h avec
Aurora, MSK et OpenSearch.

### Pièges connus

| Symptôme | Cause | Solution |
|---|---|---|
| `! [rejected] non-fast-forward` | Kargo commite sur `main` | `git pull --rebase` avant chaque push |
| `Token has expired` (AWS) | session SSO expirée | `aws sso login` |
| Promotion Kargo en échec sur `git-push` | jeton Kargo expiré | nouveau jeton, puis le mettre à jour dans Vault (`secret/ci/github-kargo`) |
| `TLS handshake timeout`, plan de contrôle en `CrashLoopBackOff` | Mac saturé en CPU | garder kind sur 1 nœud et éteindre Kafka et Jenkins |
| `got number, want string` sur `image.tag` | tag d'image uniquement numérique | le schéma Helm bloque la valeur ; Kargo écrit le tag avec `quote()` |
| `DependencyViolation` au `terraform destroy` | un Service `LoadBalancer` a créé un ELB hors de Terraform | supprimer d'abord les objets Kubernetes |

### S'entraîner au diagnostic

`./scripts/chaos.sh <1-4>` injecte une panne dans le cluster local (base
arrêtée, secret invalide, pod non planifiable, jeton Git révoqué). Le but est
de la diagnostiquer avec `kubectl`, sans lire le script.

## Ce que j'ai appris

**Fondations**

- **Lire les messages d'erreur jusqu'au bout** : `sts.json.amazonaws.com`
  révélait une région mal configurée.
- **Helm ignore les clés inconnues** : un `--set replicat=2` passe sans
  erreur. La parade est un `values.schema.json`.
- **`STATUS: deployed` ne prouve pas que l'application fonctionne** :
  en CI/CD, il faut ajouter `--wait` et le rollback automatique en cas d'échec.
- **Un message invalide peut bloquer tout un consumer** (poison pill) : il plante,
  redémarre, relit le même message, et ainsi de suite. Parade : ignorer ou isoler
  les messages illisibles (Dead Letter Queue) au lieu de planter.

**GitOps et CI**

- **Ce qui n'est pas dans Git n'existe pas** pour Argo CD : un fichier non
  poussé, c'est une Application qui ne se crée jamais.
- **Jamais de secret généré par un chart avec Argo CD** : il fait un
  `helm template`, donc le mot de passe aléatoire change à chaque synchro.
  La parade est un `existingSecret` alimenté par Vault.
- **Une erreur de syntaxe dans JCasC empêche Jenkins de démarrer** (Exit Code 5) :
  la configuration as code se teste comme du code.

**AWS**

- **Une image construite sur Mac est en ARM64** : sur EKS, il faut des nœuds
  Graviton ou un build multi-architecture.
- **Le moindre privilège, concrètement** : le rôle IAM d'ESO (via Pod Identity)
  ne lit qu'un seul ARN de secret, et Aurora n'accepte que le security group
  des nœuds.
- **Un texte d'exemple oublié (`<ecr_url>`) est une chaîne valide pour Helm** :
  seul un `pattern` dans le schéma l'aurait bloqué.
- **Pour le filtre `default` de Helm, `0` compte comme vide** : il faut `hasKey`.

**Kargo**

- **Un hash de commit peut ne contenir que des chiffres** (près de 4 % des
  hashs courts) : YAML le lit comme un nombre, et `7684005` devient
  `7.684005e+06`. Les stages ont contenu l'erreur, le rolling update a gardé
  l'ancien pod en vie, et le schéma Helm bloque désormais ce cas.
- **Un environnement local saturé se recrée, il ne se soigne pas** : un script
  de bootstrap et Argo CD reconstruisent tout depuis Git en 10 minutes.

## Auteure

Nelly Guepnang, ingénieure DevOps / Platform Engineering.