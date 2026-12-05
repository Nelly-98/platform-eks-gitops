# Lecture seule sur les secrets de l'application orders
path "secret/data/orders/*" {
  capabilities = ["read"]
}

path "secret/metadata/orders/*" {
  capabilities = ["read", "list"]
}

# Secrets de la CI (token du registre d'images)
path "secret/data/ci/*" {
  capabilities = ["read"]
}