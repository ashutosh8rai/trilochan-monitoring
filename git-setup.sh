#!/usr/bin/env bash
# ============================================================
# Trilochan Monitoring — Git + GitHub Setup Script
# Run once after cloning or creating the project directory
# ============================================================
set -euo pipefail

REPO_NAME="trilochan-monitoring"
GITHUB_USER="${1:-your-github-username}"   # Pass as first arg: ./git-setup.sh ashurai

echo "═══════════════════════════════════════════════════════"
echo "  🔥 Trilochan Bati Chokha — Git Setup"
echo "═══════════════════════════════════════════════════════"

# ── 1. Init git ──────────────────────────────────────────────
git init
echo "✅ git init done"

# ── 2. .gitignore ────────────────────────────────────────────
cat > .gitignore <<'EOF'
# Secrets — never commit real passwords
k8s/grafana/grafana-secret-real.yaml
*.env
.env.*
secrets/

# OS
.DS_Store
Thumbs.db

# Editor
.vscode/
.idea/
*.swp
*.swo

# Python
__pycache__/
*.pyc

# Prometheus data
prometheus-data/

# KIND kubeconfig
kubeconfig-kind.yaml
EOF
echo "✅ .gitignore created"

# ── 3. Initial commit ────────────────────────────────────────
git add .
git commit -m "feat: initial Trilochan monitoring stack

- Namespace: trilochan-monitoring with project labels
- RBAC: ServiceAccount + ClusterRole + ClusterRoleBinding for Prometheus
- Prometheus: ConfigMap (6 scrape jobs + 13 alert rules in 5 groups)
- Prometheus: Deployment + PVC 5Gi + NodePort 30090
- Alertmanager: ConfigMap (routing + webhook + templates)
- Alertmanager: Deployment + PVC 1Gi + NodePort 30093
- Webhook receiver: Flask app as Deployment + ConfigMap script
- Grafana: Datasource + Dashboard auto-provisioning ConfigMaps
- Grafana: Deployment + PVC 2Gi + Secret + NodePort 30300
- HTML dashboard: Standalone monitoring page with IST clock
- GitHub Actions CI: lint-yaml, validate-prom-rules, validate-html, KIND deploy test

Covers CKA topics: RBAC, ConfigMaps, Secrets, PVCs, Probes,
securityContext, initContainers, resource limits, NodePort services

Project: trilochan-bati-chokha | Lucknow, India"

echo "✅ Initial commit done"

# ── 4. Add remote & push ─────────────────────────────────────
echo ""
echo "─────────────────────────────────────────────────────────"
echo "  Next: Create repo on GitHub, then run:"
echo ""
echo "  git remote add origin https://github.com/${GITHUB_USER}/${REPO_NAME}.git"
echo "  git branch -M main"
echo "  git push -u origin main"
echo ""
echo "  Or use GitHub CLI:"
echo "  gh repo create ${REPO_NAME} --public --source=. --push"
echo "─────────────────────────────────────────────────────────"
