#!/bin/bash

##############################################
# Container Cleanup and Removal Script
# Usage: ./cleanup.sh [container_name]
# Example: ./cleanup.sh myapp-staging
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
CONTAINER_NAME=${1:-${CONTAINER_NAME}}

if [ -z "$CONTAINER_NAME" ]; then
    print_error "Container name not provided!"
    echo "Usage: $0 <container_name>"
    exit 1
fi

print_warn "This will remove the container: ${CONTAINER_NAME}"
read -p "Are you sure? (yes/no): " -n 3 -r
echo
if [[ ! $REPLY =~ ^yes$ ]]; then
    print_warn "Cleanup cancelled"
    exit 0
fi

# Step 1: Stop container
print_info "Stopping container..."
if docker stop ${CONTAINER_NAME} 2>/dev/null; then
    print_info "Container stopped successfully"
else
    print_warn "Container not running or doesn't exist"
fi

# Step 2: Remove container
print_info "Removing container..."
if docker rm ${CONTAINER_NAME} 2>/dev/null; then
    print_info "Container removed successfully"
else
    print_warn "Container already removed or doesn't exist"
fi

# Step 3: Remove images (optional)
read -p "Remove associated images? (yes/no): " -n 3 -r
echo
if [[ $REPLY =~ ^yes$ ]]; then
    print_info "Removing images..."
    
    # Get image name from container
    IMAGE_NAME=$(docker ps -a --filter "name=${CONTAINER_NAME}" --format "{{.Image}}" | head -1)
    
    if [ ! -z "$IMAGE_NAME" ]; then
        docker rmi ${IMAGE_NAME} 2>/dev/null || print_warn "Image not found or still in use"
    fi
    
    # Prune dangling images
    docker image prune -f
    print_info "Images cleaned up"
fi

# Step 4: Remove volumes (optional)
read -p "Remove associated volumes? (THIS WILL DELETE DATA) (yes/no): " -n 3 -r
echo
if [[ $REPLY =~ ^yes$ ]]; then
    print_warn "Removing volumes..."
    
    # List volumes associated with the container
    VOLUMES=$(docker volume ls -q --filter "name=${CONTAINER_NAME}")
    
    if [ ! -z "$VOLUMES" ]; then
        echo "$VOLUMES" | xargs docker volume rm
        print_info "Volumes removed"
    else
        print_info "No volumes found for this container"
    fi
fi

# Step 5: Clean up networks (if empty)
print_info "Cleaning up unused networks..."
docker network prune -f

print_info "✅ Cleanup completed successfully!"

# Summary
print_info "Summary:"
docker ps -a | grep "${CONTAINER_NAME}" || print_info "  - Container removed"
docker images | grep "${APP_NAME}" || print_info "  - Images cleaned"
