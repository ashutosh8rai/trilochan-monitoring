# 🔥 Trilochan Bati Chokha — Kubernetes Monitoring Stack

> **Prometheus + Alertmanager + Grafana** deployed in the `trilochan-monitoring` namespace on a KIND 3-node cluster, with a custom HTML dashboard and full GitHub Actions CI/CD pipeline.

---

## 🏗️ Architecture

```
K8s API / Nodes (cAdvisor, kubelet)
        │
        ▼
  [Prometheus :9090]  ──scrapes──▶  trilochan-app pods (Django /metrics)
        │
        │  evaluates 13 alert rules (5 groups)
        ▼
  [Alertmanager :9093]
        │
        ├──▶  [Webhook Receiver Flask :5001]  ──stores──▶  in-memory alert log
        └──▶  (optional) Email / Slack
        
  [Grafana :3000]  ──queries──▶  Prometheus
        └──▶  Auto-provisioned: datasource + "Trilochan Cluster Health" dashboard
```

---

## 📁 Project Structure

```
trilochan-monitoring/
├── .github/
│   └── workflows/
│       └── ci.yaml                    # GitHub Actions — lint, validate, KIND smoke test
├── k8s/
│   ├── namespace/
│   │   └── namespace.yaml             # trilochan-monitoring namespace
│   ├── rbac/
│   │   └── rbac.yaml                  # ServiceAccount + ClusterRole + ClusterRoleBinding
│   ├── prometheus/
│   │   ├── prometheus-configmap.yaml  # Scrape config + 13 alert rules (5 groups)
│   │   └── prometheus-deployment.yaml # Deployment + PVC (5Gi) + ClusterIP + NodePort 30090
│   ├── alertmanager/
│   │   ├── alertmanager-configmap.yaml # Routing + templates + Flask webhook receiver script
│   │   └── alertmanager-deployment.yaml # Alertmanager + Webhook Flask app + Services
│   └── grafana/
│       ├── grafana-configmap.yaml     # Datasource provisioning + dashboard JSON
│       └── grafana-deployment.yaml    # Deployment + PVC (2Gi) + Secret + NodePort 30300
└── dashboard/
    └── index.html                     # Standalone HTML monitoring dashboard
```

---

## ⚡ Quick Start

### Prerequisites

```bash
# Verify KIND cluster is running
kubectl get nodes
# NAME                   STATUS   ROLES           AGE
# kind-control-plane     Ready    control-plane   Xm
# kind-worker            Ready    <none>           Xm
# kind-worker2           Ready    <none>           Xm
```

### Deploy Everything (in order)

```bash
# Clone the repo
git clone https://github.com/<your-username>/trilochan-monitoring.git
cd trilochan-monitoring

# 1. Namespace
kubectl apply -f k8s/namespace/namespace.yaml

# 2. RBAC
kubectl apply -f k8s/rbac/rbac.yaml

# 3. Prometheus (ConfigMap + Deployment)
kubectl apply -f k8s/prometheus/

# 4. Alertmanager + Webhook receiver
kubectl apply -f k8s/alertmanager/

# 5. Grafana
kubectl apply -f k8s/grafana/

# 6. Watch all pods come up
kubectl get pods -n trilochan-monitoring -w
```

### Access UIs

| Service | URL | Credentials |
|---|---|---|
| Prometheus | http://localhost:30090 | — |
| Alertmanager | http://localhost:30093 | — |
| Grafana | http://localhost:30300 | admin / Trilochan@2024! |
| Webhook receiver | `kubectl port-forward svc/alert-webhook-receiver 5001:5001 -n trilochan-monitoring` | — |
| HTML Dashboard | Open `dashboard/index.html` in browser | — |

---

## 🔔 Alert Rules

### Group: `trilochan.pods`
| Alert | Severity | Condition |
|---|---|---|
| PodCrashLooping | Critical | restart rate > 0/min for 2m |
| PodNotReady | Warning | ready=false for 5m |
| PodOOMKilled | Critical | last_terminated_reason=OOMKilled |

### Group: `trilochan.nodes`
| Alert | Severity | Condition |
|---|---|---|
| NodeMemoryPressure | Warning | available memory < 15% for 5m |
| NodeCPUHighUsage | Warning | CPU > 85% for 10m |
| NodeDiskPressure | Warning | disk free < 20% for 5m |

### Group: `trilochan.deployments`
| Alert | Severity | Condition |
|---|---|---|
| DeploymentReplicasMismatch | Warning | spec != available for 5m |
| DeploymentRolloutStuck | Critical | Progressing=false for 10m |

### Group: `trilochan.pvc`
| Alert | Severity | Condition |
|---|---|---|
| PVCUsageHigh | Warning | PVC used > 80% for 5m |

### Group: `trilochan.business`
| Alert | Severity | Condition |
|---|---|---|
| HighErrorRate | Critical | 5xx rate > 5% for 3m |
| SlowResponseTime | Warning | P95 latency > 2s for 5m |

---

## 🔧 Useful Commands

```bash
# Reload Prometheus config without restart
curl -X POST http://localhost:30090/-/reload

# Check Prometheus targets
curl http://localhost:30090/api/v1/targets | python3 -m json.tool

# Silence an alert (30 min)
curl -X POST http://localhost:30093/api/v2/silences \
  -H 'Content-Type: application/json' \
  -d '{
    "matchers": [{"name": "alertname", "value": "NodeCPUHighUsage", "isRegex": false}],
    "startsAt": "'"$(date -u +%Y-%m-%dT%H:%M:%SZ)"'",
    "endsAt": "'"$(date -u -d '+30 minutes' +%Y-%m-%dT%H:%M:%SZ)"'",
    "comment": "Maintenance window", "createdBy": "ashu"
  }'

# View received alerts in webhook receiver
kubectl exec -n trilochan-monitoring \
  $(kubectl get pod -n trilochan-monitoring -l app=alert-webhook-receiver -o name) \
  -- wget -qO- http://localhost:5001/alerts

# Describe Prometheus pod for troubleshooting
kubectl describe pod -n trilochan-monitoring -l app=prometheus

# Force a test alert (delete a pod to trigger PodCrashLooping)
kubectl delete pod -n trilochan-monitoring -l app=prometheus
```

---

## 🧪 Test Alerting

```bash
# Trigger PodNotReady — scale down grafana then back up
kubectl scale deploy/grafana -n trilochan-monitoring --replicas=0
# Wait ~5 minutes → check Alertmanager UI at :30093
kubectl scale deploy/grafana -n trilochan-monitoring --replicas=1

# Trigger DeploymentReplicasMismatch — set wrong replica count
kubectl scale deploy/prometheus -n trilochan-monitoring --replicas=3
# Only 1 can run (ReadWriteOnce PVC) → alert fires in 5 min
kubectl scale deploy/prometheus -n trilochan-monitoring --replicas=1
```

---

## 🚀 GitHub Actions CI/CD

The pipeline has 4 jobs:

1. **lint-yaml** — yamllint + `kubectl apply --dry-run=client` on all manifests
2. **validate-prom-rules** — extracts rules from ConfigMap, runs `promtool check rules`
3. **validate-dashboard** — html5validator on `dashboard/index.html`
4. **kind-deploy-test** — spins up a real KIND cluster, deploys everything, smoke-tests APIs

---

## 📌 CKA Topics Covered

- Namespaces with labels
- ServiceAccount + ClusterRole + ClusterRoleBinding (RBAC)
- ConfigMaps (mounted as files with `subPath`)
- Secrets (Grafana credentials)
- PersistentVolumeClaims (ReadWriteOnce)
- Deployment with `readinessProbe` + `livenessProbe`
- Resource `requests` and `limits`
- `securityContext`: `runAsNonRoot`, `runAsUser`, `fsGroup`
- `initContainers` for permission fixing
- NodePort and ClusterIP Services
- Multi-document YAML (`---` separator)
- `kubectl rollout status` + `kubectl port-forward`

---

## 🧑‍💻 Author

**Ashutosh Rai (Ashu)**  
Linux System Administrator → DevOps Engineer  
RHCSA · RHCE · CKA (in progress)  
HPE · LIC EDMS Project · Lucknow, India
