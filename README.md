# NagpAssignment1 — Multi-Tier Kubernetes Deployment

A two-tier microservice system deployed on Google Kubernetes Engine (GKE) with comprehensive CRUD operations:

| Tier             | Technology                              | Exposure              |
| ---------------- | --------------------------------------- | --------------------- |
| Service API tier | Java 17 + Spring Boot 4.1.0 + HikariCP | Internal (ClusterIP)  |
| Database tier    | PostgreSQL 16 (Alpine)                  | Internal (Headless Service) |

The API provides complete CRUD operations for employee management, with automatic database initialization containing 10 pre-seeded employee records.

---

## Architecture

```
                                  +-------------------------------+
   kubectl Ingress ─────────►     |  Service: employee-api (CIP)  |
                                  +---------------+---------------+
                                                  │
                                                  ▼
                                  +-------------------------------+
                                  |  Deployment: employee-api     |
                                  |  replicas: 4 (HPA: 4..10)     |
                                  |  RollingUpdate, probes,       |
                                  |  resources: 200m/500m CPU     |
                                  |             256Mi/512Mi RAM   |
                                  +---------------+---------------+
                                                  │ JDBC (HikariCP pool)
                                                  ▼
                                  +-------------------------------+
                                  |  Service: postgres (Headless) |
                                  +---------------+---------------+
                                                  │
                                                  ▼
                                  +-------------------------------+
                                  |  StatefulSet: postgres        |
                                  |  Resources: 250m/500m CPU     |
                                  |             256Mi/512Mi RAM   |
                                  |  PVC: 1Gi (standard-rwo)      |
                                  |  Schema: employeedb           |
                                  |  Auto-init via ConfigMap      |
                                  +-------------------------------+
```

---

## Repository Layout

```
.
├── build.gradle                    # Dependencies: web, jpa, actuator, validation, postgres
├── Dockerfile                      # Multi-stage build (JDK 17 → JRE)
├── .dockerignore
├── docker-compose.yml              # Local development setup
├── db/init.sql                     # Schema + 10 employee records (auto-loaded)
├── plan-finopsImplementation.prompt.md  # FinOps optimization plan
├── k8s/
│   ├── app/
│   │   ├── 01-app-configmap.yaml       # DB connection config (DB_HOST, DB_PORT, DB_NAME)
│   │   ├── 02-app-deployment.yaml      # 4 replicas, RollingUpdate, probes, resources
│   │   ├── 03-app-service.yaml         # ClusterIP (internal access)
│   │   └── 04-app-hpa.yaml             # HPA: 4-10 replicas @ 50% CPU, 80% memory
│   ├── db/
│   │   ├── 01-postgres-secret.yaml     # Credentials (base64 encoded)
│   │   ├── 02-postgres-configmap.yaml  # init.sql embedded + POSTGRES_DB
│   │   ├── 03-postgres-statefulset.yaml # With resource limits + init.sql mount
│   │   └── 04-postgres-service.yaml    # Headless service (clusterIP: None)
│   └── ingress/                        # (Optional) Ingress configurations
└── src/main/java/com/nagap/nagpassignment1/
    ├── NagpAssignment1Application.java
    └── employee/
        ├── Employee.java                 # @Entity with employeedb schema
        ├── EmployeeRepository.java       # JpaRepository<Employee, Long>
        ├── EmployeeService.java          # Business logic with @Transactional
        ├── EmployeeController.java       # REST controller with CRUD endpoints
        ├── EmployeeNotFoundException.java # Custom exception
        └── GlobalExceptionHandler.java   # @RestControllerAdvice for error handling
```

---

## Prerequisites

| Tool          | Version | Purpose                                  |
| ------------- | ------- | ---------------------------------------- |
| JDK           | 17+     | Build the Spring Boot application       |
| Gradle        | 8.10+   | Dependency management & build tool       |
| Docker        | 24+     | Build & push container images            |
| kubectl       | 1.28+   | Apply Kubernetes manifests               |
| GKE           | latest  | Google Kubernetes Engine cluster         |
| gcloud CLI    | latest  | Google Cloud SDK for cluster management  |

---

## Quick Start

### 1️⃣ Build the Application

Github Url: https://github.com/115Shubham1992/KubernetesAssignment 

---

### 2️⃣ Docker Image Url

Docker Image Url: https://hub.docker.com/repository/docker/shubham115/myapp/general

---

### 3️⃣ Deploy to Google Kubernetes Engine (GKE)

```bash
# Create GKE cluster
gcloud container clusters create employee-cluster \
  --zone=asia-south1-a \
  --num-nodes=2 \
  --machine-type=e2-standard-2 \
  --logging=NONE \
  --monitoring=NONE \
  --addons=HttpLoadBalancing

# Verify connection
kubectl cluster-info
kubectl get nodes
```

---

### 4️⃣ Apply Kubernetes Manifests

```bash
kubectl apply -f k8s/db/
kubectl get statefulset
kubectl apply -f k8s/app/
kubectl get deployment 
kubectl apply -f k8s/ingress/
kubectl get ingress
```

---

### 5️⃣ Verify Deployment

```bash
# Check all resources
kubectl get pods,svc,statefulset,deploy,hpa,pvc,configmap,secret

# Expected output:
# NAME                                READY   STATUS    RESTARTS   AGE
# pod/employee-api-xxx-yyy            1/1     Running   0          2m
# pod/employee-api-xxx-zzz            1/1     Running   0          2m
# pod/employee-api-xxx-aaa            1/1     Running   0          2m
# pod/employee-api-xxx-bbb            1/1     Running   0          2m
# pod/postgres-0                      1/1     Running   0          3m

# Check database has data
kubectl exec -it postgres-0 -- psql -U employeeuser -d employeedb \
  -c "SELECT COUNT(*) FROM employeedb.employee;"
# Expected: count = 10

# Check application logs
kubectl logs -l app=employee-api --tail=50
```

---

## 6️⃣ Access the API

### **Using Ingress External IP:**

```bash
# The employee-api service uses ClusterIP (internal-only access)
# Use Ingress external ip to access teh applicaton from local machine
kubectl port-forward svc/employee-api 8080:8080

# In another terminal, export API URL
export API_URL=http:/<Ingress-External-IP>/

# Verify API is accessible
curl $API_URL/
```

### **Test Endpoints:**

```bash
# Service info
curl $API_URL/

# Get all employees
curl $API_URL/employees

# Get specific employee
curl $API_URL/getEmployee/1

# Count employees
curl $API_URL/getEmployee/count

# Test 404 error handling
curl -i $API_URL/getEmployee/999
```

---

## Complete API Reference

### **CRUD Operations**

#### **1. CREATE - Add New Employee**

```bash
curl -X POST $API_URL/employee \
  -H "Content-Type: application/json" \
  -d '{
    "name": "John Doe",
    "email": "john.doe@nagp.com",
    "gender": "Male",
    "designation": "Cloud Architect"
  }'
```

**Response (201 Created):**
```json
{
  "employeeId": 11,
  "name": "John Doe",
  "email": "john.doe@nagp.com",
  "gender": "Male",
  "designation": "Cloud Architect"
}
```

**Validation Rules:**
- `name`: Required, only letters and spaces (no special characters or numbers)
- `email`: Must be valid email format
- `gender`: Optional, max 10 characters
- `designation`: Optional, max 100 characters

---

#### **2. READ - Get Employee(s)**

**Get Single Employee:**
```bash
curl $API_URL/getEmployee/1
```

**Response (200 OK):**
```json
{
  "employeeId": 1,
  "name": "Aarav Sharma",
  "email": "aarav.sharma@nagp.com",
  "gender": "Male",
  "designation": "Software Engineer"
}
```

**Get All Employees:**
```bash
curl $API_URL/employees
```

**Response (200 OK):**
```json
[
  {
    "employeeId": 1,
    "name": "Aarav Sharma",
    "email": "aarav.sharma@nagp.com",
    "gender": "Male",
    "designation": "Software Engineer"
  },
  ...
]
```

**Get Employee Count:**
```bash
curl $API_URL/getEmployee/count
```

**Response:**
```json
{
  "totalEmployees": 10
}
```

---

#### **3. UPDATE - Modify Employee**

```bash
curl -X PUT $API_URL/employee/1 \
  -H "Content-Type: application/json" \
  -d '{
    "name": "Aarav Sharma Updated",
    "email": "aarav.updated@nagp.com",
    "gender": "Male",
    "designation": "Senior Software Engineer"
  }'
```

**Response (200 OK):**
```json
{
  "employeeId": 1,
  "name": "Aarav Sharma Updated",
  "email": "aarav.updated@nagp.com",
  "gender": "Male",
  "designation": "Senior Software Engineer"
}
```

---

#### **4. DELETE - Remove Employee**

```bash
curl -X DELETE $API_URL/employee/1
```

**Response (200 OK):**
```json
{
  "message": "Employee deleted successfully",
  "id": "1"
}
```

---

### **Health & Monitoring Endpoints**

```bash
# Service banner
curl $API_URL/

# Startup probe (used during pod initialization)
curl $API_URL/actuator/health

# Liveness probe (Kubernetes restarts if fails)
curl $API_URL/actuator/health/liveness

# Readiness probe (Kubernetes removes from service if fails)
curl $API_URL/actuator/health/readiness

# Metrics
curl $API_URL/actuator/metrics
```

---

### **Error Handling Examples**

**404 Not Found:**
```bash
curl -i $API_URL/getEmployee/999
```
```json
{
  "status": 404,
  "error": "Not Found",
  "message": "Employee with id 999 not found"
}
```

---

## FinOps: Resource Optimization

See attached `FinOpsPlan.docx` with the assignment for detailed cost analysis and optimization strategies.

---

## Cleanup

```bash
# Delete all Kubernetes resources
kubectl delete -f k8s/app/
kubectl delete -f k8s/db/

# Delete GKE cluster (to avoid charges)
gcloud container clusters delete employee-cluster --zone=us-central1-a
```

---

## Best Practices Implemented

| Practice | Implementation | File/Location |
|----------|----------------|---------------|
| **Connection Pooling** | HikariCP (max 10 connections) | `application.properties` |
| **Config Separation** | ConfigMap + Secret | `k8s/app/01-app-configmap.yaml`, `k8s/db/01-postgres-secret.yaml` |
| **Rolling Updates** | maxSurge:1, maxUnavailable:0 | `k8s/app/02-app-deployment.yaml` |
| **Health Checks** | Startup/Liveness/Readiness probes | Spring Boot Actuator endpoints |
| **Auto-Scaling** | HPA on CPU/Memory | `k8s/app/04-app-hpa.yaml` |
| **Data Persistence** | StatefulSet + PVC | `k8s/db/03-postgres-statefulset.yaml` |
| **Security** | ClusterIP services, secrets, internal-only access | Service manifests, Dockerfile |
| **Resource Limits** | Requests/Limits on all containers | All deployment/statefulset files |
| **Schema Management** | ddl-auto=validate + init.sql | `application.properties`, `k8s/db/02-postgres-configmap.yaml` |
| **Error Handling** | GlobalExceptionHandler with clean JSON errors | `GlobalExceptionHandler.java` |
| **Validation** | @Valid, @Pattern, @Email annotations | `Employee.java`, `EmployeeController.java` |
| **Observability** | Actuator metrics + health endpoints | Spring Boot Actuator |
| **Network Isolation** | ClusterIP services for internal communication | `k8s/app/03-app-service.yaml`, `k8s/db/04-postgres-service.yaml` |

---

## Technology Stack

**Backend:**
- Java 17
- Spring Boot 4.1.0
- Spring Data JPA (Hibernate 7.4.1)
- Spring Boot Actuator
- Jakarta Validation
- HikariCP Connection Pool

**Database:**
- PostgreSQL 16 (Alpine)
- Custom schema: `employeedb`

**Infrastructure:**
- Kubernetes (GKE)
- Docker (multi-stage builds)
- Google Cloud Platform (production)

**Build & Deploy:**
- Gradle 8.10+
- Docker Hub (image registry)
- kubectl (Kubernetes CLI)

---

## API Endpoint Summary

| Method | Endpoint | Description | Status Codes |
|--------|----------|-------------|--------------|
| GET | `/` | Service info + employee count | 200 |
| GET | `/employees` | List all employees | 200 |
| GET | `/getEmployee/{id}` | Get employee by ID | 200, 404, 400 |
| GET | `/getEmployee/count` | Total employee count | 200 |
| POST | `/employee` | Create new employee | 201, 400 |
| PUT | `/employee/{id}` | Update employee | 200, 404, 400 |
| DELETE | `/employee/{id}` | Delete employee | 200, 404 |
| GET | `/actuator/health` | Overall health (startup probe) | 200, 503 |
| GET | `/actuator/health/liveness` | Liveness check | 200, 503 |
| GET | `/actuator/health/readiness` | Readiness check | 200, 503 |
| GET | `/actuator/metrics` | Application metrics | 200 |

---

## Contributors

**Developer:** Shubham Vijay  
**Docker Hub:** `shubham115/myapp`  

---

## License

This project is part of NAGP assignment coursework.

---
