#!/bin/bash

##############################################
# Health Check Script
# Usage: ./health-check.sh [container_name]
##############################################

set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Get container name from argument or environment
CONTAINER_NAME=${1:-${CONTAINER_NAME:-myapp}}
HEALTH_URL=${HEALTH_URL:-http://localhost:3000/health}

print_info "=== Health Check for ${CONTAINER_NAME} ==="

# Check 1: Container exists
print_info "Checking if container exists..."
if docker ps -a --filter "name=${CONTAINER_NAME}" | grep -q ${CONTAINER_NAME}; then
    print_info "✅ Container exists"
else
    print_error "❌ Container does not exist"
    exit 1
fi

# Check 2: Container is running
print_info "Checking if container is running..."
if docker ps --filter "name=${CONTAINER_NAME}" | grep -q ${CONTAINER_NAME}; then
    print_info "✅ Container is running"
else
    print_error "❌ Container is not running"
    print_info "Container status:"
    docker ps -a --filter "name=${CONTAINER_NAME}"
    exit 1
fi

# Check 3: Container uptime
print_info "Checking container uptime..."
UPTIME=$(docker ps --filter "name=${CONTAINER_NAME}" --format "{{.Status}}")
print_info "  Uptime: ${UPTIME}"

# Check 4: Container health status (if health check is defined)
print_info "Checking container health status..."
HEALTH_STATUS=$(docker inspect --format='{{.State.Health.Status}}' ${CONTAINER_NAME} 2>/dev/null || echo "no healthcheck")

if [ "$HEALTH_STATUS" = "healthy" ]; then
    print_info "✅ Container is healthy"
elif [ "$HEALTH_STATUS" = "unhealthy" ]; then
    print_error "❌ Container is unhealthy"
    print_info "Recent health check logs:"
    docker inspect --format='{{range .State.Health.Log}}{{.Output}}{{end}}' ${CONTAINER_NAME} | tail -n 10
    exit 1
elif [ "$HEALTH_STATUS" = "starting" ]; then
    print_warn "⏳ Container health check is starting..."
else
    print_warn "⚠️  No health check defined for this container"
fi

# Check 5: Container logs for errors
print_info "Checking recent logs for errors..."
ERROR_COUNT=$(docker logs ${CONTAINER_NAME} --since 5m 2>&1 | grep -i "error" | wc -l)

if [ "$ERROR_COUNT" -gt 0 ]; then
    print_warn "⚠️  Found ${ERROR_COUNT} errors in last 5 minutes"
    print_info "Recent errors:"
    docker logs ${CONTAINER_NAME} --since 5m 2>&1 | grep -i "error" | tail -n 5
else
    print_info "✅ No errors in recent logs"
fi

# Check 6: HTTP endpoint (if accessible)
print_info "Checking HTTP health endpoint..."
if command -v curl &> /dev/null; then
    if curl -f -s -o /dev/null -w "%{http_code}" ${HEALTH_URL} | grep -q "200"; then
        print_info "✅ Health endpoint responding (200 OK)"
    else
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" ${HEALTH_URL})
        print_warn "⚠️  Health endpoint returned: ${HTTP_CODE}"
    fi
else
    print_warn "⚠️  curl not installed, skipping HTTP check"
fi

# Check 7: Resource usage
print_info "Checking resource usage..."
STATS=$(docker stats ${CONTAINER_NAME} --no-stream --format "CPU: {{.CPUPerc}}, Memory: {{.MemPerc}}")
print_info "  ${STATS}"

# Check 8: Port bindings
print_info "Checking port bindings..."
PORTS=$(docker port ${CONTAINER_NAME} 2>/dev/null || echo "none")
if [ "$PORTS" != "none" ]; then
    print_info "  Ports: ${PORTS}"
else
    print_warn "  No port bindings found"
fi

# Summary
echo ""
print_info "=== Health Check Summary ==="
print_info "Container: ${CONTAINER_NAME}"
print_info "Status: Running"
print_info "Health: ${HEALTH_STATUS}"
print_info "Errors (5m): ${ERROR_COUNT}"
print_info "${STATS}"

echo ""
print_info "✅ Health check completed!"
