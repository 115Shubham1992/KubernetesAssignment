#!/bin/bash
# Verification script: makes sure the locally-built container image can serve
# /getEmployee/{id} against a fresh postgres container with the seeded data.
set -e
exec > /tmp/verify.out 2>&1

echo "=== docker ps ==="
docker ps -a --format 'table {{.Names}}\t{{.Status}}'

echo "=== cleanup ==="
docker rm -f pg-test app-test 2>/dev/null || true
docker network rm nagp-net 2>/dev/null || true

echo "=== create network ==="
docker network create nagp-net

echo "=== start postgres ==="
docker run -d --name pg-test --network nagp-net \
  -e POSTGRES_USER=employeeuser \
  -e POSTGRES_PASSWORD=EmployeePass123 \
  -e POSTGRES_DB=employeedb \
  -v "$PWD/db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro" \
  postgres:16-alpine

echo "=== wait for postgres ==="
for i in 1 2 3 4 5 6 7 8 9 10; do
  if docker exec pg-test pg_isready -U employeeuser -d employeedb >/dev/null 2>&1; then
    echo "postgres ready after $i tries"; break
  fi
  sleep 2
done

echo "=== row count ==="
docker exec pg-test psql -U employeeuser -d employeedb -c "SELECT count(*) FROM employee;"

echo "=== start app ==="
docker run -d --name app-test --network nagp-net -p 18080:8080 \
  -e DB_HOST=pg-test -e DB_PORT=5432 -e DB_NAME=employeedb \
  -e DB_USERNAME=employeeuser -e DB_PASSWORD=EmployeePass123 \
  nagp-employee-api:v1

echo "=== wait for app ==="
for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do
  code=$(curl -s -o /dev/null -w '%{http_code}' http://localhost:18080/actuator/health 2>/dev/null || echo "000")
  echo "  attempt $i -> $code"
  if [ "$code" = "200" ]; then break; fi
  sleep 3
done

echo "=== / ==="
curl -s http://localhost:18080/

echo
echo "=== /getEmployee/5 ==="
curl -s http://localhost:18080/getEmployee/5

echo
echo "=== /getEmployee/15 ==="
curl -s http://localhost:18080/getEmployee/15

echo
echo "=== /getEmployee/999 (expect 404) ==="
curl -s -o - -w "\nHTTP %{http_code}\n" http://localhost:18080/getEmployee/999

echo
echo "=== /actuator/health/liveness ==="
curl -s http://localhost:18080/actuator/health/liveness

echo
echo "=== /actuator/health/readiness ==="
curl -s http://localhost:18080/actuator/health/readiness

echo
echo "=== cleanup ==="
docker rm -f pg-test app-test
docker network rm nagp-net

echo "=== DONE ==="
