#!/bin/bash

##############################################
# Docker Container Deployment Script
# Usage: ./deploy.sh [environment]
# Example: ./deploy.sh production
##############################################

set -e  # Exit on error

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# Function to print colored output
print_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

print_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# Get environment from argument (default: production)
ENVIRONMENT=${1:-production}

# Load environment variables
if [ -f ".env.${ENVIRONMENT}" ]; then
    print_info "Loading environment variables from .env.${ENVIRONMENT}"
    export $(cat .env.${ENVIRONMENT} | grep -v '^#' | xargs)
elif [ -f ".env" ]; then
    print_info "Loading environment variables from .env"
    export $(cat .env | grep -v '^#' | xargs)
else
    print_error "No .env file found!"
    exit 1
fi

# Set defaults
CONTAINER_NAME=${CONTAINER_NAME:-myapp-${ENVIRONMENT}}
IMAGE_NAME=${DOCKER_REGISTRY}/${APP_NAME}:${DOCKER_IMAGE_TAG:-latest}
COMPOSE_FILE=${COMPOSE_FILE:-docker-compose.yml}

print_info "Deployment Configuration:"
print_info "  Environment: ${ENVIRONMENT}"
print_info "  Container: ${CONTAINER_NAME}"
print_info "  Image: ${IMAGE_NAME}"

# Confirm deployment
if [ "$ENVIRONMENT" = "production" ]; then
    read -p "Deploy to PRODUCTION? (yes/no): " -n 3 -r
    echo
    if [[ ! $REPLY =~ ^yes$ ]]; then
        print_warn "Deployment cancelled"
        exit 0
    fi
fi

# Step 1: Build Docker image
print_info "Building Docker image..."
docker build -f docker/Dockerfile -t ${IMAGE_NAME} .

# Step 2: Push to registry (if configured)
if [ ! -z "$DOCKER_REGISTRY" ] && [ ! -z "$DOCKER_USERNAME" ]; then
    print_info "Logging in to Docker registry..."
    echo "$DOCKER_PASSWORD" | docker login -u "$DOCKER_USERNAME" --password-stdin "$DOCKER_REGISTRY"
    
    print_info "Pushing image to registry..."
    docker push ${IMAGE_NAME}
fi

# Step 3: Deploy (local or remote)
if [ ! -z "$SERVER_HOST" ]; then
    # Remote deployment via SSH
    print_info "Deploying to remote server: ${SERVER_HOST}"
    
    ssh ${SERVER_USER}@${SERVER_HOST} << EOF
        set -e
        
        # Pull latest image
        echo "$DOCKER_PASSWORD" | docker login -u "$DOCKER_USERNAME" --password-stdin "$DOCKER_REGISTRY"
        docker pull ${IMAGE_NAME}
        
        # Create backup of current container
        docker commit ${CONTAINER_NAME} ${CONTAINER_NAME}-backup 2>/dev/null || true
        
        # Stop and remove old container
        docker stop ${CONTAINER_NAME} 2>/dev/null || true
        docker rm ${CONTAINER_NAME} 2>/dev/null || true
        
        # Run new container
        docker run -d \
          --name ${CONTAINER_NAME} \
          --restart unless-stopped \
          -p ${PORT}:${PORT} \
          --env-file ~/.env.${ENVIRONMENT} \
          ${IMAGE_NAME}
        
        # Wait for container to be healthy
        echo "Waiting for container to be healthy..."
        for i in {1..30}; do
            if docker ps --filter "name=${CONTAINER_NAME}" --filter "health=healthy" | grep -q ${CONTAINER_NAME}; then
                echo "Container is healthy!"
                break
            fi
            if [ \$i -eq 30 ]; then
                echo "Health check timeout! Rolling back..."
                docker stop ${CONTAINER_NAME}
                docker rm ${CONTAINER_NAME}
                docker run -d --name ${CONTAINER_NAME} --restart unless-stopped -p ${PORT}:${PORT} --env-file ~/.env.${ENVIRONMENT} ${CONTAINER_NAME}-backup
                exit 1
            fi
            echo "Attempt \$i/30: Waiting..."
            sleep 2
        done
        
        # Clean up
        docker image prune -f
        
        echo "Deployment successful!"
EOF
else
    # Local deployment
    print_info "Deploying locally with docker-compose..."
    
    # Stop existing containers
    docker-compose -f ${COMPOSE_FILE} down || true
    
    # Start new containers
    docker-compose -f ${COMPOSE_FILE} up -d
    
    # Wait for health check
    print_info "Waiting for services to be healthy..."
    sleep 5
    docker-compose -f ${COMPOSE_FILE} ps
fi

print_info "✅ Deployment completed successfully!"

# Run health check
if [ -f "./scripts/health-check.sh" ]; then
    print_info "Running health check..."
    ./scripts/health-check.sh
fi
