# AdTech Lakehouse (homelab K8s)
Layout: gitops/ (Kustomize + Helm values per app), src/, airflow/, dbt/, cube/, scripts/validate/.
Target: current kubectl context (kubeadm homelab, amd64, 6 nodes). Use `make` targets per phase.
