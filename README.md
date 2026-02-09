# Docker Deployment Template

A comprehensive, production-ready template for deploying applications using Docker, CI/CD pipelines, and reverse proxies.

## 📁 Template Structure

```
your-project/
├── .github/
│   └── workflows/
│       └── deploy.yml          # GitHub Actions CI/CD
├── .gitlab-ci.yml              # GitLab CI/CD
├── docker/
│   ├── Dockerfile              # Production Dockerfile
│   ├── Dockerfile.dev          # Development Dockerfile
│   └── nginx/
│       └── app.conf            # Nginx reverse proxy config
├── scripts/
│   ├── deploy.sh               # Deployment script
│   ├── cleanup.sh              # Cleanup/removal script
│   └── health-check.sh         # Health check script
├── .env.example                # Environment variables template
├── .dockerignore               # Docker ignore file
├── docker-compose.yml          # Production compose
└── docker-compose.dev.yml      # Development compose
```

## 🚀 Quick Start

### 1. Initial Setup

```bash
# Clone this template
cp -r docker-deployment-template/ my-new-project/
cd my-new-project/

# Copy environment variables
cp .env.example .env
# Edit .env with your actual values
```

### 2. Local Development

```bash
# Start development environment
docker-compose -f docker-compose.dev.yml up

# Or use the development Dockerfile
docker build -f docker/Dockerfile.dev -t myapp:dev .
docker run -p 3000:3000 --env-file .env myapp:dev
```

### 3. Production Deployment

#### Option A: Using GitLab CI/CD

1. Push code to GitLab
2. Configure CI/CD variables in GitLab Settings → CI/CD → Variables:
   - `SSH_PRIVATE_KEY`
   - `SERVER_HOST`
   - `SERVER_USER`
   - Environment-specific variables
3. Pipeline will auto-deploy on push to main/staging branches

#### Option B: Manual Deployment

```bash
# Build and deploy
./scripts/deploy.sh production

# Or manually:
docker build -f docker/Dockerfile -t myapp:latest .
docker-compose up -d
```

## 📋 Configuration Checklist

### Before First Deployment

- [ ] Update `.env.example` with your application's required variables
- [ ] Modify `Dockerfile` for your technology stack
- [ ] Configure `nginx/app.conf` with your domain
- [ ] Set up CI/CD variables in your repository
- [ ] Configure server SSH access
- [ ] Set up reverse proxy (Nginx/Traefik) on server
- [ ] Configure SSL certificates (Let's Encrypt recommended)

### For Each New Environment

- [ ] Create environment-specific `.env` file
- [ ] Update CI/CD pipeline with environment-specific variables
- [ ] Configure DNS records for your domain
- [ ] Set up monitoring/health checks
- [ ] Test deployment with `./scripts/health-check.sh`

## 🔧 Customization Guide

### For Different Tech Stacks

**Node.js / React / Next.js**
- Update Dockerfile `FROM` to `node:20-alpine`
- Adjust build commands in Dockerfile
- Set appropriate `PORT` in environment

**Python / Django / FastAPI**
- Use `FROM python:3.11-slim`
- Install dependencies with `pip`
- Use gunicorn or uvicorn as server

**Go Applications**
- Multi-stage build: `FROM golang:1.21 AS builder`
- Compile to binary in build stage
- Final stage: `FROM alpine:latest`

### Database Integration

Add to `docker-compose.yml`:

```yaml
services:
  db:
    image: postgres:15
    environment:
      POSTGRES_PASSWORD: ${DB_PASSWORD}
    volumes:
      - db_data:/var/lib/postgresql/data
    networks:
      - app_network

volumes:
  db_data:
```

## 📚 Documentation

- [Deployment Guide](./docs/DEPLOYMENT.md) - Detailed deployment instructions
- [Troubleshooting](./docs/TROUBLESHOOTING.md) - Common issues and solutions
- [CI/CD Setup](./docs/CICD_SETUP.md) - Pipeline configuration guide

## 🛠️ Scripts Reference

### deploy.sh
Handles complete deployment process including:
- Building Docker images
- Pushing to registry (if configured)
- SSH deployment to server
- Container restart with zero-downtime

### cleanup.sh
Safely removes deployment:
- Stops and removes containers
- Removes images (optional)
- Cleans up volumes (with confirmation)

### health-check.sh
Verifies deployment health:
- Container status checks
- HTTP endpoint verification
- Log inspection

## 🔐 Security Best Practices

1. **Never commit `.env` files** - Use `.env.example` as template
2. **Use secrets management** - GitLab CI/CD Variables, GitHub Secrets
3. **Limit SSH access** - Use dedicated deployment user
4. **Enable SSL/TLS** - Always use HTTPS in production
5. **Regular updates** - Keep base images and dependencies updated
6. **Scan images** - Use `docker scan` or Trivy for vulnerability scanning

## 📊 Monitoring

### Docker Health Checks

Add to your Dockerfile:
```dockerfile
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD curl -f http://localhost:3000/health || exit 1
```

### Log Management

```bash
# View logs
docker logs -f container-name

# Limit log size in docker-compose.yml
logging:
  driver: "json-file"
  options:
    max-size: "10m"
    max-file: "3"
```

## 🆘 Common Issues

### Port Already in Use
```bash
# Find process using port
sudo lsof -i :3000
# Kill process or change port in .env
```

### Permission Denied on Deploy
```bash
# Add deploy user to docker group
sudo usermod -aG docker $USER
```

### Image Pull Failed
```bash
# Login to container registry
docker login ghcr.io
# Or use registry credentials in CI/CD
```

## 📝 License

This template is free to use for any purpose. No attribution required.

---

**Need Help?** Check the [Troubleshooting Guide](./docs/TROUBLESHOOTING.md) or open an issue in your project repository.
# docker-deployment-template
# docker-deployment-template
# docker-deployment-template
# docker-deployment-template
