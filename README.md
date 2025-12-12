# GKE 3-Tier Application Deployment

## Overview
Production-ready 3-tier web application deployed to Google Kubernetes Engine (GKE). Demonstrates container orchestration, artifact management, autoscaling, and service mesh patterns on Google Cloud Platform.

## Architecture
```
Internet → LoadBalancer (34.70.159.254)
              ↓
         Frontend (nginx)
              ↓
         API Service (Node.js)
              ↓
    [Cloud SQL - Week 5-6]
```

**Components:**
- **Frontend**: nginx serving static HTML with JavaScript
- **API**: Node.js Express with health endpoints and dummy data
- **Container Registry**: Google Artifact Registry
- **Orchestration**: GKE cluster (zonal, 2 e2-small nodes)
- **Autoscaling**: HorizontalPodAutoscaler (2-5 replicas)
- **Namespace**: Custom `gke-3tier-demo` namespace

## Prerequisites

- Google Cloud account with billing enabled
- gcloud CLI installed and authenticated
- kubectl installed
- Docker installed
- Terraform >= 1.5

## Project Structure
```
.
├── docker/
│   ├── api/
│   │   ├── Dockerfile
│   │   ├── app.js
│   │   └── package.json
│   └── frontend/
│       ├── Dockerfile
│       ├── index.html
│       └── nginx.conf
├── terraform/
│   ├── main.tf
│   ├── variables.tf
│   ├── terraform.tfvars
│   └── outputs.tf
├── k8s/
│   ├── namespace.yaml
│   ├── api/
│   │   ├── deployment.yaml
│   │   ├── service.yaml
│   │   └── hpa.yaml
│   └── frontend/
│       ├── deployment.yaml
│       ├── service.yaml
│       └── hpa.yaml
├── docker-compose.yml
└── README.md
```

## Deployment Steps

### 1. Local Testing (Optional)
```bash
# Build and test locally with docker-compose
docker-compose up --build

# Access at http://localhost:8080
# Verify frontend fetches data from API
```

### 2. Authenticate with GCP
```bash
gcloud auth login
gcloud auth application-default login
gcloud config set project YOUR_PROJECT_ID
```

### 3. Create Infrastructure with Terraform
```bash
cd terraform

# Initialize Terraform
terraform init

# Review plan
terraform plan

# Apply infrastructure
terraform apply
# Creates: Artifact Registry, GKE cluster, enables APIs
# Time: ~5-10 minutes
```

### 4. Configure Docker for Artifact Registry
```bash
gcloud auth configure-docker us-central1-docker.pkg.dev
```

### 5. Build and Push Container Images
```bash
# Tag images with registry path
docker tag api-service:local us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/api-service:v1
docker tag frontend-service:local us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/frontend-service:v1

# Push to Artifact Registry
docker push us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/api-service:v1
docker push us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/frontend-service:v1
```

### 6. Connect to GKE Cluster
```bash
# Get cluster credentials
gcloud container clusters get-credentials gke-cluster --zone=us-central1-a

# Verify connection
kubectl get nodes
```

### 7. Deploy to Kubernetes
```bash
# Create namespace
kubectl apply -f k8s/namespace.yaml

# Deploy API
kubectl apply -f k8s/api/

# Deploy frontend
kubectl apply -f k8s/frontend/

# Verify deployments
kubectl get pods -n gke-3tier-demo
kubectl get svc -n gke-3tier-demo
kubectl get hpa -n gke-3tier-demo
```

### 8. Wait for LoadBalancer IP
```bash
kubectl get svc -n gke-3tier-demo --watch
# Wait for frontend-service to get EXTERNAL-IP
```

## Validation

### Check Pod Status
```bash
kubectl get pods -n gke-3tier-demo
# Should show 4 pods running (2 frontend, 2 API)
```

### Test API Directly
```bash
kubectl exec -n gke-3tier-demo deployment/gke-3tier-api -- wget -qO- http://localhost:3000/health
# Should return: {"status":"healthy","timestamp":"..."}
```

### Test Frontend
```bash
# Get LoadBalancer IP
kubectl get svc frontend-service -n gke-3tier-demo -o jsonpath='{.status.loadBalancer.ingress[0].ip}'

# Open in browser: http://EXTERNAL_IP
# Should display: "Auto-Fetching Data" with JSON data from API
```

### Monitor Autoscaling
```bash
kubectl get hpa -n gke-3tier-demo --watch
# Shows current CPU and replica counts
```

## Cleanup

### Destroy All Resources
```bash
# Delete Kubernetes resources
kubectl delete namespace gke-3tier-demo

# Destroy infrastructure
cd terraform
terraform destroy
# Removes: GKE cluster, Artifact Registry, all GCP resources
```

### Cost Estimate
- **2 e2-small nodes**: ~$0.066/hr
- **GKE cluster fee (zonal)**: ~$0.10/hr
- **Total**: ~$0.166/hr (~$120/month if left running)
- **Recommendation**: Destroy when not actively using

## Key Learnings

### GKE Specifics
- **Zonal vs Regional**: Chose zonal for cost savings (~3x cheaper)
- **Node sizing**: e2-micro too small for K8s overhead, e2-small minimum recommended
- **Cluster creation**: 5-10 minutes vs instant docker-compose

### Kubernetes Discovery
- **Custom namespace DNS**: Services communicate via `service-name.namespace.svc.cluster.local`
- **Short DNS works**: Within same namespace, just use `service-name:port`
- **Selector importance**: Service selectors must exactly match pod labels or endpoints won't populate

### Container Registry
- **Artifact Registry** replaces deprecated Container Registry (gcr.io)
- **Authentication**: `gcloud auth configure-docker` handles credentials automatically
- **Image naming**: `REGION-docker.pkg.dev/PROJECT/REPO/IMAGE:TAG`

### HPA Configuration
- **Metrics server**: Pre-installed on GKE
- **CPU targets**: 70% is balanced (not too aggressive)
- **Scale-up behavior**: Can be aggressive (0s stabilization)
- **Scale-down behavior**: Should be conservative (60s stabilization)

### Common Issues Encountered
1. **502 errors**: Service selector didn't match deployment labels
2. **Browser cache**: Hard refresh or incognito needed after fixes
3. **Wrong images pushed**: docker-compose creates prefixed image names
4. **Namespace typos**: `gcp-` vs `gke-` caused deployment failures

## Technologies Used

**Cloud Platform:**
- Google Cloud Platform (GKE, Artifact Registry, Compute Engine)
- Terraform for IaC

**Container & Orchestration:**
- Docker & Docker Compose
- Kubernetes 1.33
- HorizontalPodAutoscaler

**Application Stack:**
- Node.js 20 (Express)
- nginx:alpine

**Tools:**
- gcloud CLI
- kubectl
- git

## Next Steps (Week 5-6)

- Integrate Cloud SQL for persistent database
- Add Cloud Monitoring & Logging
- Implement Prometheus/Grafana observability stack
- Create SLO/SLI definitions
- Build monitoring dashboards

---

**Built as part of 90-day GCP SRE roadmap**  
**Week 3-4: GKE Migration Complete** ✅

**Last Updated:** December 2025