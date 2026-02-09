# Deployment Guide

Complete guide for deploying your application using Docker containers and CI/CD pipelines.

## Table of Contents

1. [Prerequisites](#prerequisites)
2. [Initial Server Setup](#initial-server-setup)
3. [Local Deployment](#local-deployment)
4. [CI/CD Deployment](#cicd-deployment)
5. [Environment Management](#environment-management)
6. [Zero-Downtime Deployment](#zero-downtime-deployment)
7. [Rollback Procedures](#rollback-procedures)

## Prerequisites

### Required Software

- **Docker** (v24+): Container runtime
- **Docker Compose** (v2+): Multi-container orchestration
- **Git**: Version control
- **SSH**: Remote server access (for production deployments)

### Required Credentials

- Container registry access (GitHub Container Registry, GitLab Container Registry, Docker Hub)
- Server SSH access
- Domain name and DNS configuration
- SSL certificates (Let's Encrypt recommended)

## Initial Server Setup

### 1. Install Docker on Server

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# Add user to docker group
sudo usermod -aG docker $USER

# Install Docker Compose
sudo apt install docker-compose-plugin

# Verify installation
docker --version
docker compose version
```

### 2. Create Deployment User

```bash
# Create dedicated deployment user
sudo adduser deploy
sudo usermod -aG docker deploy
sudo usermod -aG sudo deploy

# Setup SSH access
sudo su - deploy
mkdir -p ~/.ssh
chmod 700 ~/.ssh

# Add your public key to authorized_keys
echo "your-public-key-here" >> ~/.ssh/authorized_keys
chmod 600 ~/.ssh/authorized_keys
```

### 3. Install and Configure Nginx

```bash
# Install Nginx
sudo apt install nginx

# Copy your nginx configuration
sudo cp docker/nginx/app.conf /etc/nginx/sites-available/myapp
sudo ln -s /etc/nginx/sites-available/myapp /etc/nginx/sites-enabled/

# Test configuration
sudo nginx -t

# Restart Nginx
sudo systemctl restart nginx
sudo systemctl enable nginx
```

### 4. Setup SSL with Let's Encrypt

```bash
# Install Certbot
sudo apt install certbot python3-certbot-nginx

# Obtain certificate
sudo certbot --nginx -d example.com -d www.example.com

# Auto-renewal is enabled by default
# Test renewal
sudo certbot renew --dry-run
```

## Local Deployment

### Development Environment

```bash
# 1. Clone repository
git clone https://github.com/your-org/your-app.git
cd your-app

# 2. Copy environment variables
cp .env.example .env

# 3. Edit .env with your values
nano .env

# 4. Start development environment
docker-compose -f docker-compose.dev.yml up

# Or build and run
docker build -f docker/Dockerfile.dev -t myapp:dev .
docker run -p 3000:3000 --env-file .env myapp:dev
```

### Production-like Local Testing

```bash
# Build production image
docker build -f docker/Dockerfile -t myapp:latest .

# Run with docker-compose
docker-compose up -d

# Check status
docker-compose ps

# View logs
docker-compose logs -f

# Stop services
docker-compose down
```

## CI/CD Deployment

### GitLab CI/CD Setup

#### 1. Configure Variables

Go to **Settings → CI/CD → Variables** and add:

| Variable | Description | Protected | Masked |
|----------|-------------|-----------|--------|
| `DOCKER_REGISTRY` | e.g., `ghcr.io` | ✓ | ✗ |
| `DOCKER_USERNAME` | Registry username | ✓ | ✗ |
| `DOCKER_PASSWORD` | Registry password/token | ✓ | ✓ |
| `SSH_PRIVATE_KEY` | Server SSH private key | ✓ | ✓ |
| `SERVER_HOST` | Server hostname/IP | ✓ | ✗ |
| `SERVER_USER` | SSH username (e.g., `deploy`) | ✓ | ✗ |

#### 2. Environment-Specific Variables

For staging:
- `STAGING_SERVER_HOST`
- `STAGING_DOMAIN`

For production:
- `PRODUCTION_SERVER_HOST`
- `PRODUCTION_DOMAIN`

#### 3. Setup Server Environment Files

On your server, create environment files:

```bash
# As deploy user
cd ~
nano .env.staging
nano .env.production
```

Fill in all required variables from `.env.example`.

#### 4. Trigger Deployment

```bash
# Staging: Push to staging branch
git checkout staging
git push origin staging

# Production: Push to main (requires manual approval in pipeline)
git checkout main
git push origin main
```

### GitHub Actions Setup

#### 1. Configure Secrets

Go to **Settings → Secrets and variables → Actions** and add:

| Secret | Description |
|--------|-------------|
| `SERVER_HOST` | Server hostname/IP |
| `SERVER_USER` | SSH username |
| `SSH_PRIVATE_KEY` | SSH private key |
| `GITHUB_TOKEN` | Auto-provided by GitHub |

#### 2. Enable GitHub Container Registry

```bash
# Create Personal Access Token with packages:write permissions
# Settings → Developer settings → Personal access tokens

# Login to GHCR locally
echo $GITHUB_TOKEN | docker login ghcr.io -u USERNAME --password-stdin
```

#### 3. Trigger Deployment

```bash
# Auto-deploy on push to main
git push origin main

# Or manually trigger
# Go to Actions → Deploy to Production → Run workflow
```

## Environment Management

### Environment File Structure

```
.env.development    # Local development
.env.staging        # Staging server
.env.production     # Production server
```

### Managing Secrets

**Do NOT commit .env files to version control!**

Options for secrets management:

1. **Environment Files on Server**
   ```bash
   # Store on server as deploy user
   ~/. env.production
   ```

2. **CI/CD Variables**
   - GitLab CI/CD Variables
   - GitHub Secrets

3. **Secrets Management Services** (Advanced)
   - HashiCorp Vault
   - AWS Secrets Manager
   - Azure Key Vault

### Updating Environment Variables

```bash
# On server
ssh deploy@your-server
nano ~/.env.production

# Restart container to apply changes
docker restart myapp-production

# Or redeploy
./scripts/deploy.sh production
```

## Zero-Downtime Deployment

### Using Health Checks

Ensure your Dockerfile includes:

```dockerfile
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD curl -f http://localhost:3000/health || exit 1
```

### Blue-Green Deployment

```bash
# 1. Start new container on different port
docker run -d --name myapp-green -p 3001:3000 --env-file .env.production myapp:latest

# 2. Wait for health check
sleep 10
docker ps | grep myapp-green

# 3. Update nginx to point to new container
# Edit nginx config to proxy to port 3001
sudo nginx -s reload

# 4. Stop old container
docker stop myapp-blue
docker rm myapp-blue

# 5. Rename green to blue for next deployment
docker rename myapp-green myapp-blue
```

### Using Docker Compose

With proper health checks, Docker Compose can handle rolling updates:

```bash
docker-compose up -d --no-deps --build app
```

## Rollback Procedures

### Quick Rollback (Using Backup)

```bash
# The deploy script creates automatic backups
docker stop myapp-production
docker rm myapp-production

# Restore from backup (created during deployment)
docker run -d \
  --name myapp-production \
  --restart unless-stopped \
  -p 3000:3000 \
  --env-file ~/.env.production \
  myapp-production-backup
```

### Rollback to Specific Version

```bash
# List available image tags
docker images | grep myapp

# Run specific version
docker run -d \
  --name myapp-production \
  --restart unless-stopped \
  -p 3000:3000 \
  --env-file ~/.env.production \
  ghcr.io/your-org/myapp:previous-commit-sha
```

### GitLab CI/CD Rollback

Use the manual rollback job in your pipeline:

1. Go to CI/CD → Pipelines
2. Find your deployment pipeline
3. Click "Rollback" manual job

## Troubleshooting Deployment

### Check Container Status

```bash
# Is container running?
docker ps -a | grep myapp

# Check logs
docker logs myapp-production --tail 100 -f

# Check health
docker inspect myapp-production | grep -A 10 Health
```

### Common Issues

**Container exits immediately:**
```bash
# Check logs for errors
docker logs myapp-production

# Verify environment variables
docker exec myapp-production env
```

**Port already in use:**
```bash
# Find what's using the port
sudo lsof -i :3000

# Kill the process or change port
```

**Permission denied:**
```bash
# Ensure deploy user is in docker group
sudo usermod -aG docker deploy

# Logout and login again
```

### Health Check Script

Run the provided health check:

```bash
./scripts/health-check.sh myapp-production
```

## Best Practices

1. **Always test in staging first** before production deployments
2. **Use semantic versioning** for Docker image tags
3. **Monitor logs** during and after deployment
4. **Set up alerts** for container crashes
5. **Regular backups** of database and volumes
6. **Keep images small** - use multi-stage builds
7. **Security scan images** - use `docker scan` or Trivy
8. **Resource limits** - always set memory and CPU limits
9. **Health checks** - implement in Dockerfile and application
10. **Documentation** - keep deployment docs up to date

## Next Steps

- [Troubleshooting Guide](./TROUBLESHOOTING.md)
- [CI/CD Setup Details](./CICD_SETUP.md)
- [Monitoring and Logging](./MONITORING.md)
