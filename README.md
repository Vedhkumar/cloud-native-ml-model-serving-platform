<h1 align="center">
  ☁️ Cloud-Native ML Model Serving Platform
</h1>

<p align="center">
  <strong>Production-grade containerised machine learning inference on AWS EKS</strong>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Terraform-7B42BC?style=for-the-badge&logo=terraform&logoColor=white" alt="Terraform" />
  <img src="https://img.shields.io/badge/Kubernetes-326CE5?style=for-the-badge&logo=kubernetes&logoColor=white" alt="Kubernetes" />
  <img src="https://img.shields.io/badge/Docker-2496ED?style=for-the-badge&logo=docker&logoColor=white" alt="Docker" />
  <img src="https://img.shields.io/badge/AWS_EKS-FF9900?style=for-the-badge&logo=amazoneks&logoColor=white" alt="AWS EKS" />
  <img src="https://img.shields.io/badge/Python-3776AB?style=for-the-badge&logo=python&logoColor=white" alt="Python" />
  <img src="https://img.shields.io/badge/FastAPI-009688?style=for-the-badge&logo=fastapi&logoColor=white" alt="FastAPI" />
</p>

<p align="center">
  <img src="https://img.shields.io/badge/IaC_Coverage-100%25-brightgreen?style=flat-square" alt="IaC Coverage" />
  <img src="https://img.shields.io/badge/Zero_Downtime-Deployments-blue?style=flat-square" alt="Zero Downtime" />
  <img src="https://img.shields.io/badge/Auto_Scaling-HPA-orange?style=flat-square" alt="Auto Scaling" />
  <img src="https://img.shields.io/badge/Model_Versioning-Enabled-purple?style=flat-square" alt="Model Versioning" />
</p>

---

## 📋 Overview

A **production-grade, cloud-native ML inference platform** deployed on AWS EKS with 100% infrastructure-as-code coverage via Terraform. The platform containerises ML models using Docker, manages images through Amazon ECR, and orchestrates elastic inference capacity using Kubernetes Horizontal Pod Autoscaling (HPA).

### Key Capabilities

| Feature                      | Description                                                        |
| ---------------------------- | ------------------------------------------------------------------ |
| **🏗️ Full IaC**              | VPC, networking, IAM, EKS cluster — all provisioned via Terraform  |
| **📦 Container Registry**    | ECR with image scanning, immutable tags, and lifecycle policies    |
| **⚡ Auto-Scaling**          | HPA with CPU/memory metrics for elastic inference capacity         |
| **🔄 Zero-Downtime Deploys** | Rolling updates with maxSurge=1, maxUnavailable=0                  |
| **🔀 Model Versioning**      | Rapid model swap-out with automatic rollback on failure            |
| **🔒 Security**              | Non-root containers, IRSA, network policies, read-only filesystems |
| **📊 Observability**         | Prometheus metrics, structured JSON logging, health probes         |
| **🛡️ High Availability**     | Pod anti-affinity, PDBs, multi-AZ node placement                   |

---

## 🏛️ Architecture

```
                          ┌─────────────────────────────────────────────────┐
                          │                   AWS Cloud                     │
                          │                                                 │
                          │  ┌─────────────────────────────────────────┐    │
                          │  │             VPC (10.0.0.0/16)           │    │
                          │  │                                         │    │
                          │  │  ┌──────────────┐  ┌──────────────┐    │    │
                          │  │  │Public Subnet  │  │Public Subnet │    │    │
   Users ──── Internet ───┤  │  │  10.0.101/24  │  │ 10.0.102/24  │    │    │
          Gateway         │  │  │  ┌─────────┐  │  │              │    │    │
                          │  │  │  │   NAT   │  │  │              │    │    │
                          │  │  │  │ Gateway │  │  │              │    │    │
                          │  │  │  └────┬────┘  │  │              │    │    │
                          │  │  └───────┼───────┘  └──────────────┘    │    │
                          │  │          │                               │    │
                          │  │  ┌───────┴───────┐  ┌──────────────┐    │    │
                          │  │  │Private Subnet │  │Private Subnet│    │    │
                          │  │  │  10.0.1.0/24  │  │ 10.0.2.0/24  │    │    │
                          │  │  │               │  │              │    │    │
                          │  │  │  ┌─────────────────────────┐    │    │    │
                          │  │  │  │      EKS Cluster        │    │    │    │
                          │  │  │  │                         │    │    │    │
                          │  │  │  │  ┌───┐ ┌───┐ ┌───┐     │    │    │    │
                          │  │  │  │  │Pod│ │Pod│ │Pod│ ←HPA │    │    │    │
                          │  │  │  │  └───┘ └───┘ └───┘     │    │    │    │
                          │  │  │  │     Model Serving       │    │    │    │
                          │  │  │  └─────────────────────────┘    │    │    │
                          │  │  └───────────────┘  └──────────────┘    │    │
                          │  └─────────────────────────────────────────┘    │
                          │                                                 │
                          │  ┌──────────┐  ┌──────────┐  ┌──────────┐      │
                          │  │   ECR    │  │   IAM    │  │CloudWatch│      │
                          │  │ Registry │  │  Roles   │  │  Logs    │      │
                          │  └──────────┘  └──────────┘  └──────────┘      │
                          └─────────────────────────────────────────────────┘
```

---

## 📁 Project Structure

```
cloud-native-ml-model-serving-platform/
│
├── terraform/                     # Infrastructure as Code
│   ├── providers.tf               # AWS, K8s, Helm provider configuration
│   ├── variables.tf               # Input variable definitions
│   ├── terraform.tfvars           # Default variable values
│   ├── vpc.tf                     # VPC, subnets, NAT gateway
│   ├── eks.tf                     # EKS cluster & managed node groups
│   ├── ecr.tf                     # ECR repositories & lifecycle policies
│   ├── iam.tf                     # IAM roles (IRSA, CI/CD)
│   └── outputs.tf                 # Resource identifiers & endpoints
│
├── app/                           # ML Model Serving Application
│   ├── main.py                    # FastAPI inference server
│   ├── train_model.py             # Model training & serialisation
│   └── requirements.txt           # Python dependencies
│
├── kubernetes/                    # Kubernetes Manifests
│   ├── namespace.yaml             # ml-serving namespace
│   ├── configmap.yaml             # Model & server configuration
│   ├── serviceaccount.yaml        # IRSA service account
│   ├── deployment.yaml            # Model serving deployment
│   ├── service.yaml               # LoadBalancer + ClusterIP services
│   ├── hpa.yaml                   # Horizontal Pod Autoscaler
│   ├── ingress.yaml               # AWS ALB Ingress
│   ├── pdb.yaml                   # Pod Disruption Budget
│   └── networkpolicy.yaml         # Network access control
│
├── scripts/                       # Operational Scripts
│   ├── deploy.sh                  # Build → Push → Deploy pipeline
│   ├── rollback.sh                # Deployment rollback
│   ├── model-swap.sh              # Zero-downtime model version swap
│   ├── setup-cluster.sh           # Post-Terraform cluster setup
│   └── destroy.sh                 # Full infrastructure teardown
│
├── Dockerfile                     # Multi-stage build (builder → runtime)
├── .dockerignore                  # Docker build context exclusions
├── .gitignore                     # Git exclusions
├── README.md                      # This file
└── EXPLANATION.md                 # Detailed architectural explanation
```

---

## 🚀 Getting Started

### Prerequisites

| Tool          | Version | Purpose                                    |
| ------------- | ------- | ------------------------------------------ |
| **AWS CLI**   | v2+     | AWS authentication and resource management |
| **Terraform** | v1.5+   | Infrastructure provisioning                |
| **Docker**    | v24+    | Container image building                   |
| **kubectl**   | v1.28+  | Kubernetes cluster management              |
| **Python**    | v3.11+  | ML model training (local dev only)         |

### Step 1: Clone the Repository

```bash
git clone https://github.com/Vedhkumar/cloud-native-ml-model-serving-platform.git
cd cloud-native-ml-model-serving-platform
```

### Step 2: Configure AWS Credentials

```bash
aws configure
# Or export credentials directly:
export AWS_ACCESS_KEY_ID="your-access-key"
export AWS_SECRET_ACCESS_KEY="your-secret-key"
export AWS_DEFAULT_REGION="us-east-1"
```

### Step 3: Provision Infrastructure

```bash
cd terraform

# Initialise Terraform providers and modules
terraform init

# Preview changes
terraform plan -out=tfplan

# Apply infrastructure
terraform apply tfplan

# Note the outputs — you'll need them for the next steps
terraform output
```

### Step 4: Set Up the Cluster

```bash
cd ..

# Configure kubectl and deploy all K8s resources
./scripts/setup-cluster.sh
```

### Step 5: Build and Deploy the Model

```bash
# Build, push to ECR, and deploy to EKS
./scripts/deploy.sh v1
```

### Step 6: Verify

```bash
# Check deployment status
kubectl get all -n ml-serving

# Get the service endpoint
kubectl get svc model-serving -n ml-serving

# Test the inference endpoint
curl -X POST http://<ENDPOINT>/predict \
  -H "Content-Type: application/json" \
  -d '{"features": [[5.1, 3.5, 1.4, 0.2]]}'
```

---

## 🔄 Model Versioning & Swap

### Deploy a New Model Version

```bash
# Build and deploy a new version
./scripts/deploy.sh v2

# Or swap versions with zero downtime
./scripts/model-swap.sh v2
```

### Rollback

```bash
# Rollback to the previous version
./scripts/rollback.sh

# Rollback to a specific revision
./scripts/rollback.sh 3
```

---

## 📊 API Endpoints

| Method | Endpoint      | Description                             |
| ------ | ------------- | --------------------------------------- |
| `GET`  | `/`           | Service identity and metadata           |
| `GET`  | `/health`     | Liveness probe (is the server running?) |
| `GET`  | `/ready`      | Readiness probe (is the model loaded?)  |
| `POST` | `/predict`    | Run inference on input features         |
| `GET`  | `/model/info` | Current model metadata                  |
| `GET`  | `/metrics`    | Prometheus metrics                      |
| `GET`  | `/docs`       | Interactive Swagger UI                  |

### Example Prediction Request

```bash
curl -X POST http://<ENDPOINT>/predict \
  -H "Content-Type: application/json" \
  -d '{
    "features": [
      [5.1, 3.5, 1.4, 0.2],
      [6.7, 3.1, 4.7, 1.5],
      [5.9, 3.0, 5.1, 1.8]
    ]
  }'
```

### Example Response

```json
{
  "predictions": [0, 1, 2],
  "probabilities": [
    [0.97, 0.02, 0.01],
    [0.01, 0.94, 0.05],
    [0.0, 0.08, 0.92]
  ],
  "model_name": "iris-classifier",
  "model_version": "v1",
  "latency_ms": 1.23
}
```

---

## ⚙️ Configuration

### Environment Variables

| Variable        | Default                 | Description                                 |
| --------------- | ----------------------- | ------------------------------------------- |
| `MODEL_PATH`    | `/app/models/model.pkl` | Path to the serialised model file           |
| `MODEL_VERSION` | `v1`                    | Current model version identifier            |
| `MODEL_NAME`    | `iris-classifier`       | Human-readable model name                   |
| `SERVER_PORT`   | `8080`                  | Server listen port                          |
| `LOG_LEVEL`     | `INFO`                  | Logging level (DEBUG, INFO, WARNING, ERROR) |

### Terraform Variables

See [`terraform/variables.tf`](terraform/variables.tf) for the full list of configurable parameters. Key variables:

| Variable              | Default         | Description                    |
| --------------------- | --------------- | ------------------------------ |
| `cluster_version`     | `1.29`          | EKS Kubernetes version         |
| `node_instance_types` | `["t3.medium"]` | Worker node instance types     |
| `node_min_size`       | `1`             | Minimum worker nodes           |
| `node_max_size`       | `5`             | Maximum worker nodes           |
| `hpa_cpu_target`      | `60`            | CPU utilisation target for HPA |

---

## 🧹 Teardown

```bash
# Destroy everything (prompts for confirmation)
./scripts/destroy.sh
```

---

## 📖 Documentation

For a detailed explanation of every component, architecture decision, and how each piece fits together, see **[EXPLANATION.md](EXPLANATION.md)**.

---

## 🛠️ Tech Stack

| Layer             | Technology               | Purpose                                 |
| ----------------- | ------------------------ | --------------------------------------- |
| **Cloud**         | AWS (EKS, ECR, VPC, IAM) | Managed Kubernetes + container registry |
| **IaC**           | Terraform                | Infrastructure provisioning             |
| **Container**     | Docker                   | Application containerisation            |
| **Orchestration** | Kubernetes               | Workload scheduling and scaling         |
| **Runtime**       | FastAPI + Uvicorn        | High-performance async inference server |
| **ML**            | scikit-learn             | Model training and inference            |
| **Monitoring**    | Prometheus               | Metrics collection                      |

---

<p align="center">
  <sub>Built with ❤️ for production ML inference at scale</sub>
</p>
