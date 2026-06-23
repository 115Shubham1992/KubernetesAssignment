<<<<<<< HEAD
# NagpAssignment1 — Multi-Tier Kubernetes Deployment

A two-tier system deployed on Kubernetes:

| Tier             | Technology                              | Exposure              |
| ---------------- | --------------------------------------- | --------------------- |
| Service API tier | Java 17 + Spring Boot 4.1.0 + HikariCP  | External (NodePort)   |
| Database tier    | PostgreSQL 16                           | Internal only (ClusterIP) |

The API exposes `GET /getEmployee/{id}` which fetches a row from the `employee`
table (20 seeded records) on the database tier.

---

## Architecture

```
                                  +-------------------------------+
   client ──► NodePort :30080 ──► |  Service: employee-api (NP)   |
                                  +---------------+---------------+
                                                  │
                                                  ▼
                                  +-------------------------------+
                                  |  Deployment: employee-api     |
                                  |  replicas: 2 (HPA: 2..6)      |
                                  |  RollingUpdate, probes,       |
                                  |  resources req/limit          |
                                  +---------------+---------------+
                                                  │ JDBC (HikariCP pool)
                                                  ▼
                                  +-------------------------------+
                                  |  Service: postgres (ClusterIP)|
                                  +---------------+---------------+
                                                  │
                                                  ▼
                                  +-------------------------------+
                                  |  StatefulSet: postgres        |
                                  |  PVC -> PV (1Gi, hostPath)    |
                                  |  initdb mounts ConfigMap      |
                                  +-------------------------------+
```

---

## Repository layout

```
.
├── build.gradle                    # web, jpa, actuator, validation, postgres
├── Dockerfile                      # multi-stage build (jdk -> jre)
├── .dockerignore
├── verify.sh                       # local end-to-end smoke test (docker only)
├── db/init.sql                     # schema + 20 employee rows (reference copy)
├── k8s/
│   ├── 01-postgres-secret.yaml
│   ├── 02-postgres-configmap.yaml  # contains init.sql for first-time seeding
│   ├── 03-postgres-pv-pvc.yaml     # 1Gi hostPath PV (Minikube/kind friendly)
│   ├── 04-postgres-service.yaml    # ClusterIP, internal only
│   ├── 05-postgres-statefulset.yaml
│   ├── 06-app-configmap.yaml       # DB_HOST/DB_PORT/DB_NAME for Spring
│   ├── 07-app-deployment.yaml      # RollingUpdate + probes + resources
│   ├── 08-app-service.yaml         # NodePort 30080 (external)
│   └── 09-app-hpa.yaml             # HPA 2..6 @ 50% CPU
└── src/main/java/com/nagap/nagpassignment1/
    ├── NagpAssignment1Application.java
    └── employee/
        ├── Employee.java                 # @Entity, @Pattern(name)
        ├── EmployeeRepository.java       # JpaRepository
        ├── EmployeeService.java          # @Transactional
        ├── EmployeeController.java       # /getEmployee/{id}
        ├── EmployeeNotFoundException.java
        └── GlobalExceptionHandler.java   # @RestControllerAdvice
```

---

## Prerequisites

| Tool          | Tested version | Purpose                                  |
| ------------- | -------------- | ---------------------------------------- |
| JDK           | 17             | Build the Spring Boot jar                |
| Docker        | 24+            | Build & push the container image         |
| kubectl       | 1.28+          | Apply manifests                          |
| Minikube/kind | latest         | Local Kubernetes cluster                 |
| metrics-server| latest         | Required by HPA                          |

> **JetBrains IDEA:** after pulling the project the first time, click the
> elephant **"Reload Gradle Project"** icon in the Gradle tool window so the
> IDE downloads `spring-boot-starter-web`, `…-data-jpa`, etc. Otherwise the
> editor will show stale "cannot resolve symbol" errors even though the
> command-line `./gradlew` build succeeds.

---

## 1 — Build & test the Spring Boot app

```bash
./gradlew clean test bootJar
ls build/libs/                        # NagpAssignment1-0.0.1-SNAPSHOT.jar (~53 MB)
```

Tests use H2 (see [`src/test/resources/application.properties`](src/test/resources/application.properties))
so they do not need a running PostgreSQL.

---

## 2 — Build & push the Docker image

Replace `<dockerhub-user>` everywhere with your Docker Hub username (e.g. `shubhamvijay`):

```bash
# Login once
docker login

# Build (multi-stage, produces a small JRE-based runtime image)
docker build -t <dockerhub-user>/nagp-employee-api:v1 .

# (Optional) smoke-test locally against a throwaway Postgres
docker run --rm -d --name pg-test \
  -e POSTGRES_USER=employeeuser \
  -e POSTGRES_PASSWORD=EmployeePass123 \
  -e POSTGRES_DB=employeedb \
  -v "$PWD/db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro" \
  -p 5432:5432 postgres:16-alpine

docker run --rm --network host \
  -e DB_HOST=localhost -e DB_PORT=5432 -e DB_NAME=employeedb \
  -e DB_USERNAME=employeeuser -e DB_PASSWORD=EmployeePass123 \
  <dockerhub-user>/nagp-employee-api:v1
# In another shell:  curl http://localhost:8080/getEmployee/5
docker stop pg-test

# Push
docker push <dockerhub-user>/nagp-employee-api:v1
```

Then update the image reference in `k8s/07-app-deployment.yaml`:

```yaml
image: <dockerhub-user>/nagp-employee-api:v1
```

### 2.1 Quick smoke test (no Kubernetes required)

A helper script [`verify.sh`](verify.sh) spins up a throwaway PostgreSQL on a
private Docker network, starts the freshly-built image against it, hits every
public endpoint (`/`, `/getEmployee/{id}`, both Actuator probes, the 404 path)
and tears everything down. It writes the full transcript to `/tmp/verify.out`.

```bash
docker build -t nagp-employee-api:v1 .   # if not already built
bash verify.sh
cat /tmp/verify.out                       # full transcript
```

Expected lines in the transcript:

```
=== row count ===            count = 20
=== /getEmployee/5 ===       {"name":"Vikram Singh", ...}
=== /getEmployee/999 ===     HTTP 404
=== /actuator/health/liveness  ===   {"status":"UP"}
=== /actuator/health/readiness ===   {"status":"UP"}
```

---

## 3 — Deploy to Kubernetes

### 3.1 Start the cluster + enable metrics-server (Minikube example)

```bash
minikube start --cpus=4 --memory=4096
minikube addons enable metrics-server
kubectl get apiservice v1beta1.metrics.k8s.io   # should show True
```

### 3.2 Apply manifests in order

The files are numbered so a single command works:

```bash
kubectl apply -f k8s/
```

Or step-by-step (clearer for grading):

```bash
kubectl apply -f k8s/01-postgres-secret.yaml
kubectl apply -f k8s/02-postgres-configmap.yaml
kubectl apply -f k8s/03-postgres-pv-pvc.yaml
kubectl apply -f k8s/04-postgres-service.yaml
kubectl apply -f k8s/05-postgres-statefulset.yaml

# Wait for the DB to be Ready before the app starts hitting it
kubectl rollout status statefulset/postgres --timeout=180s

kubectl apply -f k8s/06-app-configmap.yaml
kubectl apply -f k8s/07-app-deployment.yaml
kubectl apply -f k8s/08-app-service.yaml
kubectl apply -f k8s/09-app-hpa.yaml

kubectl rollout status deployment/employee-api --timeout=180s
```

### 3.3 Verify

```bash
kubectl get pods,svc,statefulset,deploy,hpa,pvc
# NAME                                READY   STATUS    RESTARTS   AGE
# pod/employee-api-xxxxxxxxxx-aaaaa   1/1     Running   0          1m
# pod/employee-api-xxxxxxxxxx-bbbbb   1/1     Running   0          1m
# pod/postgres-0                      1/1     Running   0          2m
```

---

## 4 — Hit the API

```bash
# Minikube convenience helper:
minikube service employee-api --url
#  -> http://192.168.49.2:30080

curl http://$(minikube ip):30080/                        # service banner + total count
curl http://$(minikube ip):30080/getEmployee/1
curl http://$(minikube ip):30080/getEmployee/15
curl -i http://$(minikube ip):30080/getEmployee/999      # 404 from GlobalExceptionHandler
```

Sample response:

```json
{
  "employeeId": 1,
  "name": "Aarav Sharma",
  "email": "aarav.sharma@nagp.com",
  "gender": "Male",
  "designation": "Software Engineer"
}
```

---

## 5 — Demonstrate the required Kubernetes capabilities

### 5.1 Rolling update (zero downtime)

Bump the image tag (after pushing `:v2`) **or** force a rollout to prove the
strategy works without a new image:

```bash
# Option A: real new image
kubectl set image deployment/employee-api employee-api=<dockerhub-user>/nagp-employee-api:v2

# Option B: force restart with the same image
kubectl rollout restart deployment/employee-api

kubectl rollout status deployment/employee-api
kubectl rollout history deployment/employee-api
```

While the rollout runs, in another terminal:

```bash
watch -n1 kubectl get pods -l app=employee-api
# you will see new pods come up (Ready) before old ones are killed
# because maxSurge=1 / maxUnavailable=0

# And the API never returns errors:
while true; do curl -s -o /dev/null -w "%{http_code}\n" http://$(minikube ip):30080/getEmployee/1; sleep 0.2; done
```

Roll back if needed:

```bash
kubectl rollout undo deployment/employee-api
```

### 5.2 Self-healing

```bash
# Kill an app pod -- ReplicaSet recreates it within seconds
kubectl get pods -l app=employee-api
kubectl delete pod <one-of-the-employee-api-pods>
kubectl get pods -l app=employee-api -w

# Kill the database pod -- StatefulSet recreates it; data survives via PVC
kubectl delete pod postgres-0
kubectl get pods -l app=postgres -w

# Verify probes are wired up
kubectl describe pod -l app=employee-api | grep -E "Liveness|Readiness|Startup"
# Liveness:  http-get http://:http/actuator/health/liveness ...
# Readiness: http-get http://:http/actuator/health/readiness ...
# Startup:   http-get http://:http/actuator/health ...
```

### 5.3 Horizontal Pod Autoscaler

Make sure metrics are flowing first:

```bash
kubectl top pods             # should print CPU/Memory; if "metrics not available", wait 30s
kubectl get hpa employee-api-hpa
```

Generate load from inside the cluster:

```bash
kubectl run -it --rm load-gen --image=busybox:1.36 --restart=Never -- /bin/sh -c \
  'while true; do wget -q -O- http://employee-api/getEmployee/1 >/dev/null; done'
```

In another terminal watch it scale:

```bash
kubectl get hpa employee-api-hpa -w
# NAME              REFERENCE                 TARGETS         MINPODS  MAXPODS  REPLICAS
# employee-api-hpa  Deployment/employee-api   65%/50%, ...    2        6        2  -> 4 -> 6
kubectl get pods -l app=employee-api
```

Stop the load-generator (Ctrl-C); after the 120 s stabilization window the HPA
scales back down to 2.

### 5.4 Database persistence (data survives pod deletion)

```bash
# Insert a sentinel row
kubectl exec -it postgres-0 -- psql -U employeeuser -d employeedb -c \
  "INSERT INTO employee(name,email,gender,designation) VALUES('Test User','test@nagp.com','Male','QA');"

kubectl exec -it postgres-0 -- psql -U employeeuser -d employeedb -c \
  "SELECT count(*) FROM employee;"  # 21

# Delete the pod
kubectl delete pod postgres-0
kubectl rollout status statefulset/postgres

# Re-check -- the sentinel row is still there because PVC was reattached
kubectl exec -it postgres-0 -- psql -U employeeuser -d employeedb -c \
  "SELECT count(*) FROM employee;"  # still 21
```

### 5.5 Database is internal only

```bash
kubectl get svc postgres                # TYPE=ClusterIP, no NodePort/LoadBalancer
kubectl run -it --rm netcheck --image=busybox:1.36 --restart=Never -- \
  sh -c 'wget -qO- --timeout=2 postgres:5432; echo $?'
# Resolves inside the cluster ✅

# From outside the cluster, port 5432 is not reachable ✅
```

---

## 6 — Cleanup

```bash
kubectl delete -f k8s/
# The PV is `Retain`, so to wipe the data dir on Minikube:
minikube ssh -- sudo rm -rf /mnt/data/postgres
```

---

## Best-practice notes baked in

| Concern                | Where it's handled                                                 |
| ---------------------- | ------------------------------------------------------------------ |
| Connection pooling     | `spring.datasource.hikari.*` in `application.properties` (HikariCP) |
| Config separation      | DB host/port/db in `06-app-configmap.yaml`; credentials in `01-postgres-secret.yaml`; consumed via `envFrom` + `secretKeyRef` |
| Rolling updates        | `strategy.rollingUpdate` (`maxSurge:1`, `maxUnavailable:0`) in `07-app-deployment.yaml` |
| External access (API)  | `Service type: NodePort` on port 30080 in `08-app-service.yaml`     |
| Self-healing           | startup/readiness/liveness probes hitting Actuator endpoints; ReplicaSet + StatefulSet controllers |
| HPA                    | `09-app-hpa.yaml` (CPU 50%, mem 80%, 2..6 replicas)                |
| DB persistence         | `PersistentVolume` + `PersistentVolumeClaim` mounted at `/var/lib/postgresql/data` |
| DB cluster-internal    | `Service type: ClusterIP` (no NodePort/LoadBalancer)               |
| DB auto-recover        | `StatefulSet` with `replicas: 1` + PVC reattach on pod recreation  |
| Validation             | `@Pattern("^[A-Za-z ]+$")` on `name`, DB CHECK constraint mirrors it |
| Schema management      | `ddl-auto=validate` + DB-side `init.sql` (no surprise schema rewrites) |
| Container security     | Non-root `spring` user inside the image                            |
| Container JVM tuning   | `-XX:+UseContainerSupport -XX:MaxRAMPercentage=75.0`               |

---

## API summary

| Method | Path                    | Description                              | Status |
| ------ | ----------------------- | ---------------------------------------- | ------ |
| GET    | `/`                     | Service banner + total employee count    | 200    |
| GET    | `/getEmployee/{id}`     | Single employee by id                    | 200 / 404 / 400 |
| GET    | `/getEmployee/count`    | Total employee count                     | 200    |
| GET    | `/actuator/health`      | Aggregate health (used by `startupProbe`) | 200 / 503 |
| GET    | `/actuator/health/liveness`  | Liveness probe target                | 200 / 503 |
| GET    | `/actuator/health/readiness` | Readiness probe target               | 200 / 503 |
| GET    | `/actuator/metrics`     | Spring Boot metrics                      | 200    |
=======
# KubernetesAssignment
>>>>>>> 008c3adb1afe8d3606d85cc45b7fc097a3a0e839
