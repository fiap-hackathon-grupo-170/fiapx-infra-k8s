# ☸️ FIAP X - Kubernetes Manifests

Manifests Kubernetes com Kustomize.

## 📁 Estrutura

```
base/           # Manifests base
overlays/
  dev/          # Ambiente dev
  prod/         # Ambiente prod
```

## 🚀 Deploy

```bash
# Dev
kubectl apply -k overlays/dev

# Prod
kubectl apply -k overlays/prod
```
