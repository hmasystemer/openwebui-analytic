# Linux Server Deployment Guide

This guide provides robust deployment instructions for Linux servers with built-in error prevention and recovery mechanisms.

## Prerequisites

### System Requirements
- **Linux Distribution**: Ubuntu 18.04+, CentOS 7+, or compatible
- **Docker**: 20.10 or newer
- **Docker Compose**: 1.29 or newer
- **Memory**: 2GB RAM minimum
- **Storage**: 10GB available space

### Install Docker & Docker Compose (Ubuntu/Debian)
```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh
sudo usermod -aG docker $USER

# Install Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# Logout and login again for group changes to take effect
newgrp docker
```

## Quick Deployment

### 1. Clone Repository
```bash
git clone https://github.com/hmasystemer/openwebui-analytic.git
cd openwebui-analytic
```

### 2. Create Environment File
```bash
cat > .env << EOF
WEBUI_SECRET_KEY=$(openssl rand -hex 32)
OLLAMA_BASE_URL=http://host.docker.internal:11434
NODE_ENV=development
STARTUP_DELAY=90
EOF
```

### 3. Create Data Directory
```bash
mkdir -p openwebui-data
chmod 755 openwebui-data
```

### 4. Deploy with Universal Configuration
```bash
# Use the universal docker-compose file
docker-compose -f docker-compose.universal.yml up -d --build
```

### 5. Monitor Startup
```bash
# Watch logs for successful startup
docker-compose -f docker-compose.universal.yml logs -f
```

## Error Prevention Features

### Internal Server Error Prevention

The universal configuration includes several mechanisms to prevent the "Internal Server Error":

#### 1. **Database Readiness Check**
```bash
# The startup script waits for database file creation
while [ ! -f /app/backend/data/webui.db ]; do
  echo 'Waiting for database file to be created...'
  sleep 10
done
```

#### 2. **Extended Startup Delays**
```yaml
environment:
  - STARTUP_DELAY=90  # Wait 90 seconds before starting analytics
```

#### 3. **Health Checks**
- Open WebUI: Checks for database file existence
- Analytics: Tests API endpoint availability
- Extended grace periods for slow systems

#### 4. **Dependency Management**
```yaml
depends_on:
  open-webui:
    condition: service_healthy  # Wait for Open WebUI to be fully ready
```

### Advanced Error Recovery

#### Automatic Restart Policy
```yaml
restart: unless-stopped  # Auto-restart on failure
```

#### Health Monitoring
```bash
# Check container health
docker-compose -f docker-compose.universal.yml ps

# View detailed health status
docker inspect --format='{{.State.Health.Status}}' webui-analytics
```

## Linux-Specific Optimizations

### 1. **File Permissions**
```bash
# Ensure proper ownership
sudo chown -R $USER:$USER openwebui-data
chmod -R 755 openwebui-data
```

### 2. **Firewall Configuration**
```bash
# Ubuntu/Debian
sudo ufw allow 3000  # Open WebUI
sudo ufw allow 3001  # Analytics API
sudo ufw allow 5173  # Analytics UI

# CentOS/RHEL
sudo firewall-cmd --add-port=3000/tcp --permanent
sudo firewall-cmd --add-port=3001/tcp --permanent
sudo firewall-cmd --add-port=5173/tcp --permanent
sudo firewall-cmd --reload
```

### 3. **Resource Limits** (Production)
```yaml
# Add to docker-compose.universal.yml services
deploy:
  resources:
    limits:
      memory: 512M
      cpus: '0.5'
    reservations:
      memory: 256M
```

## Troubleshooting Guide

### Common Issues & Solutions

#### Issue 1: "Internal Server Error"
**Symptoms**: Frontend shows "Unable to Load Data, API Error: Internal Server Error"

**Solutions**:
```bash
# Check if backend is running
curl http://localhost:3001/api/stats/overview

# Restart analytics container
docker-compose -f docker-compose.universal.yml restart webui-analytics

# Check logs for specific error
docker logs webui-analytics --tail 50
```

#### Issue 2: Database Connection Failed
**Symptoms**: Backend logs show database connection errors

**Solutions**:
```bash
# Verify database file exists
ls -la openwebui-data/webui.db

# Check file permissions
chmod 644 openwebui-data/webui.db

# Verify mount is working
docker exec webui-analytics ls -la /app/backend/data/
```

#### Issue 3: Container Won't Start
**Solutions**:
```bash
# Clean up and rebuild
docker-compose -f docker-compose.universal.yml down
docker system prune -f
docker-compose -f docker-compose.universal.yml up -d --build --force-recreate
```

#### Issue 4: Port Conflicts
**Solutions**:
```bash
# Check what's using the ports
ss -tulpn | grep -E ':(3000|3001|5173)'

# Modify ports in docker-compose file
ports:
  - "3002:3001"  # Change host port
  - "5174:5173"  # Change host port
```

## Production Deployment

### 1. **Reverse Proxy Setup (Nginx)**
```nginx
server {
    listen 80;
    server_name analytics.yourdomain.com;
    
    location / {
        proxy_pass http://localhost:5173;
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
    
    location /api/ {
        proxy_pass http://localhost:3001;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
    }
}
```

### 2. **SSL/TLS Configuration**
```bash
# Install Certbot
sudo apt install certbot python3-certbot-nginx

# Get SSL certificate
sudo certbot --nginx -d analytics.yourdomain.com
```

### 3. **Monitoring & Logging**
```bash
# Set up log rotation
sudo tee /etc/logrotate.d/docker-analytics << EOF
/var/lib/docker/containers/*/*.log {
    daily
    missingok
    rotate 52
    compress
    notifempty
    create 644 root root
    postrotate
        /usr/bin/docker kill --signal=USR1 \$(docker ps -q) 2>/dev/null || true
    endscript
}
EOF
```

### 4. **Backup Strategy**
```bash
# Create backup script
cat > backup-analytics.sh << 'EOF'
#!/bin/bash
BACKUP_DIR="/backup/openwebui-analytics"
DATE=$(date +%Y%m%d_%H%M%S)

mkdir -p $BACKUP_DIR
docker exec open-webui cp /app/backend/data/webui.db /tmp/
docker cp open-webui:/tmp/webui.db $BACKUP_DIR/webui_$DATE.db
echo "Backup created: $BACKUP_DIR/webui_$DATE.db"
EOF

chmod +x backup-analytics.sh

# Add to crontab for daily backups
echo "0 2 * * * /path/to/backup-analytics.sh" | crontab -
```

## Performance Tuning

### 1. **Database Optimization**
```bash
# For large databases, consider indexing
docker exec webui-analytics sqlite3 /app/backend/data/webui.db "PRAGMA optimize;"
```

### 2. **Memory Management**
```yaml
# Add to docker-compose.universal.yml
services:
  webui-analytics:
    mem_limit: 512m
    memswap_limit: 512m
```

### 3. **Docker Daemon Optimization**
```json
// /etc/docker/daemon.json
{
  "log-driver": "json-file",
  "log-opts": {
    "max-size": "10m",
    "max-file": "3"
  }
}
```

## Access Points

After successful deployment:

- **Analytics Dashboard**: http://your-server:5173
- **Analytics API**: http://your-server:3001
- **Open WebUI**: http://your-server:3000

## Summary

This Linux deployment guide includes:
- ✅ **Error Prevention**: Multiple layers of startup validation
- ✅ **Health Monitoring**: Automatic container health checks  
- ✅ **Robust Recovery**: Auto-restart and dependency management
- ✅ **Production Ready**: Security, monitoring, and backup strategies
- ✅ **Cross-Platform**: Works on Ubuntu, CentOS, and other Linux distributions

The universal configuration should eliminate the "Internal Server Error" issues you encountered by properly handling database initialization timing and providing comprehensive error recovery mechanisms.