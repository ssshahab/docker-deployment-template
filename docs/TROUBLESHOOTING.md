# Troubleshooting Guide

Common issues and solutions for Docker deployments.

## Container Issues

### Container Won't Start

**Symptoms:**
- Container exits immediately after starting
- Status shows "Exited (1)" or similar

**Solutions:**

1. **Check logs:**
   ```bash
   docker logs <container-name>
   ```

2. **Verify environment variables:**
   ```bash
   docker exec <container-name> env | sort
   ```

3. **Test command manually:**
   ```bash
   docker run --rm -it --entrypoint /bin/sh <image-name>
   # Then manually run your start command
   ```

4. **Common causes:**
   - Missing required environment variables
   - Database connection failure
   - Port already in use
   - File permission issues

### Container is Unhealthy

**Check health status:**
```bash
docker inspect <container-name> | grep -A 20 Health
```

**Fix health check:**
- Ensure `/health` endpoint exists
- Check health check timeout settings
- Verify internal port is correct

### High Memory/CPU Usage

**View resource usage:**
```bash
docker stats <container-name>
```

**Solutions:**
- Add resource limits in docker-compose.yml
- Investigate memory leaks in application
- Scale horizontally with multiple containers

## Build Issues

### Build Fails with "Cannot Find Module"

**For Node.js:**
```bash
# Clear docker build cache
docker builder prune -a

# Rebuild without cache
docker build --no-cache -f docker/Dockerfile -t myapp:latest .
```

### Build is Slow

**Solutions:**
- Use `.dockerignore` to exclude unnecessary files
- Leverage Docker layer caching
- Use multi-stage builds
- Order Dockerfile commands from least to most frequently changing

### Permission Denied During Build

**Common on Linux:**
```bash
# Add user to docker group
sudo usermod -aG docker $USER

# Logout and login again, or:
newgrp docker
```

##Deployment Issues

### SSH Connection Refused

**Check SSH access:**
```bash
ssh -v deploy@your-server
```

**Solutions:**
- Verify SSH key is added: `ssh-add -l`
- Check server firewall: `sudo ufw status`
- Verify SSH service: `sudo systemctl status ssh`

### Image Pull Failed

**Authentication issues:**
```bash
# GitLab
docker login registry.gitlab.com

# GitHub
echo $GITHUB_TOKEN | docker login ghcr.io -u USERNAME --password-stdin

# Docker Hub
docker login
```

**Registry access:**
- Verify image exists and is accessible
- Check repository visibility (public/private)
- Ensure correct image name and tag

### Port Already in Use

**Find what's using the port:**
```bash
sudo lsof -i :3000
# or
sudo netstat -tulpn | grep :3000
```

**Solutions:**
```bash
# Stop the process
sudo kill <PID>

# Or change port in .env
PORT=3001
```

## CI/CD Issues

### Pipeline Fails at Build Stage

**Docker-in-Docker issues:**
- Ensure runner has docker executor
- Check DOCKER_DRIVER variable
- Verify services include `docker:dind`

**Registry login fails:**
- Check CI/CD variables are set correctly
- Ensure variables are not protected when running on non-protected branches
- Verify token has necessary permissions

### Pipeline Fails at Deploy Stage

**SSH issues:**
```yaml
# Ensure SSH key is properly formatted in CI/CD variables
# Should be base64 encoded or use multi-line variable
```

**Server deployment fails:**
- Check server has enough disk space: `df -h`
- Verify .env file exists on server
- Check container logs on server

### Manual Jobs Don't Appear

- Ensure you're on the correct branch (main/master for production)
- Check pipeline conditions in `.gitlab-ci.yml`
- Verify you have permissions to run manual jobs

## Network Issues

### Container Can't Connect to Database

**Check network:**
```bash
# List networks
docker network ls

# Inspect network
docker network inspect <network-name>

# containers should be on same network
```

**Database connection string:**
- Use service name as hostname (e.g., `db:5432` not `localhost:5432`)
- Verify DATABASE_URL format
- Check database is actually running

### Cannot Access Application from Browser

**Check port binding:**
```bash
docker port <container-name>
```

**Check firewall:**
```bash
# Ubuntu/Debian
sudo ufw status
sudo ufw allow 3000/tcp

# CentOS/RHEL
sudo firewall-cmd --list-all
sudo firewall-cmd --add-port=3000/tcp --permanent
sudo firewall-cmd --reload
```

**Check nginx:**
```bash
# Test configuration
sudo nginx -t

# Check logs
sudo tail -f /var/log/nginx/error.log

# Reload
sudo systemctl reload nginx
```

## SSL/HTTPS Issues

### Certificate Errors

**Renew Let's Encrypt:**
```bash
sudo certbot renew

# Force renewal
sudo certbot renew --force-renewal
```

**Certificate not found:**
```bash
# Check certificate exists
sudo ls -la /etc/letsencrypt/live/your-domain/

# Nginx configuration points to correct cert
sudo nginx -t
```

### Mixed Content Warnings

Ensure nginx proxy headers are set:
```nginx
proxy_set_header X-Forwarded-Proto $scheme;
```

## Database Issues

### Database Connection Refused

**Check if database container is running:**
```bash
docker ps | grep db
docker logs <db-container>
```

**Connection string:**
- Host should be service name (e.g., `db`, not `localhost`)
- Verify credentials match between .env and database
- Check port is correct (5432 for PostgreSQL, 3306 for MySQL)

### Data Loss After Container Restart

**Volume not configured:**
```yaml
# Add volume in docker-compose.yml
volumes:
  - db_data:/var/lib/postgresql/data
```

**Check volumes:**
```bash
docker volume ls
docker volume inspect <volume-name>
```

## Performance Issues

### Slow Application Response

**Check container resources:**
```bash
docker stats <container-name>
```

**Investigate:**
- Database query performance
- Missing database indexes
- Memory leaks
- Insufficient resources allocated

### Slow Build Times

**Optimize Dockerfile:**
```dockerfile
# Bad: Installs deps every time
COPY . .
RUN npm install

# Good: Caches dependencies
COPY package*.json ./
RUN npm install
COPY . .
```

**Use BuildKit:**
```bash
DOCKER_BUILDKIT=1 docker build -f docker/Dockerfile .
```

## Debugging Commands

### Interactive Shell in Container

```bash
# Running container
docker exec -it <container-name> /bin/sh

# New container from image
docker run --rm -it --entrypoint /bin/sh <image-name>
```

### Check Environment Variables

```bash
docker exec <container-name> env | sort
```

### View Full Container Config

```bash
docker inspect <container-name>
```

### Copy Files from Container

```bash
docker cp <container-name>:/app/logs/error.log ./local-error.log
```

### View Resource Limits

```bash
docker inspect <container-name> | grep -A 10 "HostConfig"
```

## Emergency Procedures

### Complete System Cleanup

**⚠️ WARNING: This removes ALL containers, images, volumes!**

```bash
# Stop all containers
docker stop $(docker ps -aq)

# Remove all containers
docker rm $(docker ps -aq)

# Remove all images
docker rmi $(docker images -q)

# Remove all volumes
docker volume rm $(docker volume ls -q)

# Remove all networks
docker network prune -f

# Total cleanup
docker system prune -a --volumes -f
```

### Restore from Backup

```bash
# If you created backup container during deployment
docker run -d --name myapp-production myapp-production-backup

# Or pull previous image version
docker pull ghcr.io/your-org/myapp:<previous-tag>
```

## Getting Help

### Collect Debugging Information

When asking for help, provide:

1. **Container logs:**
   ```bash
   docker logs <container-name> --tail 100 > logs.txt
   ```

2. **Container inspection:**
   ```bash
   docker inspect <container-name> > inspect.json
   ```

3. **System information:**
   ```bash
   docker version
   docker info
   ```

4. **Resource usage:**
   ```bash
   docker stats --no-stream > stats.txt
   ```

### Useful Resources

- [Docker Documentation](https://docs.docker.com/)
- [Docker Compose Reference](https://docs.docker.com/compose/compose-file/)
- [GitLab CI/CD Documentation](https://docs.gitlab.com/ee/ci/)
- [GitHub Actions Documentation](https://docs.github.com/en/actions)
- [Nginx Documentation](https://nginx.org/en/docs/)

## Prevention Tips

1. **Always test in staging** before production
2. **Monitor logs regularly** with log aggregation tools
3. **Set up health checks** for all services
4. **Implement gradual rollouts** for production
5. **Keep backups** of data and configurations
6. **Document custom configurations** in your project
7. **Use version control** for all configuration files
8. **Regular security updates** for base images
9. **Resource monitoring** and alerting
10. **Incident response plan** documented and tested
