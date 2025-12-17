# GKE 3-Tier Application Deployment

## Overview
Production-ready 3-tier web application deployed to Google Kubernetes Engine (GKE). Demonstrates container orchestration, artifact management, database integration, autoscaling, and service mesh patterns on Google Cloud Platform.

## Architecture
```
Internet → LoadBalancer (35.239.252.62)
              ↓
         Frontend (nginx)
              ↓
         API Service (Node.js/Express)
              ↓
         Cloud SQL (PostgreSQL)
```

**Components:**
- **Frontend**: nginx serving static HTML, proxies `/api/*` to backend
- **API**: Node.js Express with PostgreSQL connection pool
- **Database**: Cloud SQL PostgreSQL with auto-initialized schema
- **Container Registry**: Google Artifact Registry
- **Orchestration**: GKE cluster (zonal, 2 e2-small nodes)
- **Autoscaling**: HorizontalPodAutoscaler (2-5 replicas)
- **Namespace**: Custom `gke-3tier-demo` namespace
- **Configuration**: ConfigMap for database connection parameters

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
│   │   ├── app.js           # Express API with PostgreSQL
│   │   └── package.json
│   └── frontend/
│       ├── Dockerfile
│       ├── index.html        # Static frontend with API calls
│       └── nginx.conf        # Proxy config for /api/ routes
├── terraform/
│   ├── main.tf              # GKE cluster, Artifact Registry, Cloud SQL
│   ├── variables.tf
│   ├── terraform.tfvars
│   └── outputs.tf
├── k8s/
│   ├── namespace.yaml
│   ├── api/
│   │   ├── deployment.yaml  # Backend with DB env vars
│   │   ├── service.yaml     # ClusterIP (internal only)
│   │   ├── hpa.yaml
│   │   └── configmap.yaml   # Database connection config
│   └── frontend/
│       ├── deployment.yaml
│       ├── service.yaml     # LoadBalancer (public)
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
# Creates: Artifact Registry, GKE cluster, Cloud SQL PostgreSQL, enables APIs
# Time: ~5-10 minutes
```

### 4. Configure Docker for Artifact Registry
```bash
gcloud auth configure-docker us-central1-docker.pkg.dev
```

### 5. Build and Push Container Images
```bash
# Build images
cd docker/api
docker build -t us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/api-service:v2 .

cd ../frontend
docker build -t us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/frontend-service:v2 .

# Push to Artifact Registry
docker push us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/api-service:v2
docker push us-central1-docker.pkg.dev/YOUR_PROJECT_ID/docker-repo/frontend-service:v2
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

# Deploy API (includes ConfigMap with DB connection)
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

### Test API Health & Database Connection
```bash
kubectl port-forward svc/api-service 8080:3000 -n gke-3tier-demo

# In another terminal:
curl http://localhost:8080/health
# Should return: {"status":"healthy","database":"connected"}
```

### Test API Data Endpoint
```bash
curl http://localhost:8080/api/items
# Should return: {"success":true,"data":[]}
# Empty array is correct - no items inserted yet
```

### Test Frontend
```bash
# Get LoadBalancer IP
kubectl get svc frontend-service -n gke-3tier-demo -o jsonpath='{.status.loadBalancer.ingress[0].ip}'

# Open in browser: http://EXTERNAL_IP
# Should display: "Auto-Fetching Data" with JSON response from API
# Data shown: {"success":true,"data":[]}
```

### Monitor Autoscaling
```bash
kubectl get hpa -n gke-3tier-demo --watch
# Shows current CPU and replica counts
```

### Verify Database Connection
```bash
# Check API logs for database initialization
kubectl logs -n gke-3tier-demo deployment/gke-3tier-api

# Should see:
# "Connecting to database..."
# "Database initialized"
# "API server running on port 3000"
```

## Configuration

### Database Connection (ConfigMap)
The API connects to Cloud SQL using environment variables:
```yaml
DB_HOST: <cloud-sql-private-ip>
DB_PORT: 5432
DB_NAME: postgres
DB_USER: postgres
DB_PASSWORD: <from-secret>
DB_SSL: true
```

### Service Communication
- **Frontend → API**: Internal DNS `http://api-service:3000`
- **API → Database**: Private IP connection via Cloud SQL
- **Internet → Frontend**: Public LoadBalancer IP

### API Endpoints
- `GET /health` - Health check with database connectivity test
- `GET /api/items` - Retrieve all items from database (auto-creates table)

## Cleanup

### Destroy All Resources
```bash
# Delete Kubernetes resources
kubectl delete namespace gke-3tier-demo

# Destroy infrastructure
cd terraform
terraform destroy
# Removes: GKE cluster, Cloud SQL, Artifact Registry, all GCP resources
```

### Cost Estimate
- **2 e2-small nodes**: ~$0.066/hr
- **GKE cluster fee (zonal)**: ~$0.10/hr
- **Cloud SQL db-f1-micro**: ~$0.015/hr
- **Total**: ~$0.18/hr (~$130/month if left running)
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
- **Service types**: ClusterIP for internal services, LoadBalancer for external access

### Container Registry
- **Artifact Registry** replaces deprecated Container Registry (gcr.io)
- **Authentication**: `gcloud auth configure-docker` handles credentials automatically
- **Image naming**: `REGION-docker.pkg.dev/PROJECT/REPO/IMAGE:TAG`
- **Tag management**: Use versioned tags (v1, v2) not just `latest`

### Database Integration
- **Connection pooling**: Use `pg.Pool` for efficient connection management
- **Auto-initialization**: API creates tables on startup if they don't exist
- **Health checks**: Verify database connectivity in `/health` endpoint
- **SSL connections**: Enable for Cloud SQL private IP connections

### nginx Proxy Configuration
- **API proxying**: Configure nginx to forward `/api/*` to backend service
- **CORS headers**: Set proper proxy headers for service mesh communication
- **Static file serving**: nginx efficiently serves frontend assets

### HPA Configuration
- **Metrics server**: Pre-installed on GKE
- **CPU targets**: 70% is balanced (not too aggressive)
- **Scale-up behavior**: Can be aggressive (0s stabilization)
- **Scale-down behavior**: Should be conservative (60s stabilization)

### Common Issues Encountered
1. **ImagePullBackOff**: Images not pushed to Artifact Registry before deployment
2. **502 errors**: Service selector didn't match deployment labels
3. **Browser cache**: Hard refresh (Ctrl+Shift+R) or incognito needed after fixes
4. **API endpoint mismatch**: Frontend called `/api/data` but backend had `/api/items`
5. **Database connection fails**: Missing ConfigMap or incorrect environment variables
6. **Namespace typos**: `gcp-` vs `gke-` caused deployment failures

## Technologies Used

**Cloud Platform:**
- Google Cloud Platform (GKE, Artifact Registry, Cloud SQL, Compute Engine)
- Terraform for Infrastructure as Code

**Container & Orchestration:**
- Docker & Docker Compose
- Kubernetes 1.33
- HorizontalPodAutoscaler

**Application Stack:**
- Node.js 20 (Express)
- PostgreSQL (Cloud SQL)
- nginx:alpine

**Tools:**
- gcloud CLI
- kubectl
- git

## Next Steps (Week 5-6)

- ✅ Cloud SQL integration complete
- Add Prometheus/Grafana observability stack
- Implement custom metrics and ServiceMonitors
- Create operational dashboards (RED metrics)
- Configure AlertManager for incident notifications
- Define SLO/SLI metrics
- Set up Cloud Monitoring integration

---

**Built as part of 90-day GCP SRE roadmap**  
**Week 3-4: GKE Migration & Database Integration Complete** ✅

**Last Updated:** December 2025