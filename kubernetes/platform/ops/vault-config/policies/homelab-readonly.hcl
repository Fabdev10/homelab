# Consente di leggere i segreti KV v2 del progetto homelab.
path "secret/data/homelab/*" {
  capabilities = ["read"]
}

# Consente di leggere i metadati dei segreti.
path "secret/metadata/homelab/*" {
  capabilities = ["read", "list"]
}
