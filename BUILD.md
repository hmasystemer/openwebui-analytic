# Open WebUI Analytics - Build from Source

This guide shows how to build and deploy Open WebUI Analytics using Docker, building the image from source code instead of using pre-built images.

## Quick Start

### Option 1: Automated Build and Deploy

```bash
# Make the script executable
chmod +x build-and-deploy.sh

# Run the automated setup
./build-and-deploy.sh
```

### Option 2: Manual Build

```bash
# 1. Create data directory
mkdir -p openwebui-data

# 2. Create environment file
cat > .env << EOF
WEBUI_SECRET_KEY=$(openssl rand -hex 32)
OLLAMA_BASE_URL=http://host.docker.internal:11434
NODE_ENV=development
EOF

# 3. Build and start services
docker-compose up -d --build

# 4. View logs
docker-compose logs -f
```

## Build Options

### Production Build (`docker-compose.yml`)
- Multi-stage build with optimized production image
- Smaller final image size
- Built frontend assets
- Non-root user for security

```bash
docker-compose up -d --build
```

### Development Build (`docker-compose.dev.yml`)
- Single-stage build with all dev dependencies
- Source code mounted for hot reload
- Easier debugging and development

```bash
docker-compose -f docker-compose.dev.yml up -d --build
```

## Build Targets

### Dockerfile (Production)
- **Stage 1 (builder)**: Builds the frontend with Vite
- **Stage 2 (production)**: Runtime environment with only production dependencies
- **Security**: Runs as non-root user `analytics`
- **Size**: Optimized for smaller image size

### Dockerfile.dev (Development)
- **Single stage**: All dependencies included
- **Debugging**: Easier to debug and develop
- **Hot reload**: Source code changes reflected immediately

## Docker Image Details

### Base Image
- `node:18-alpine` - Lightweight Alpine Linux with Node.js 18

### System Dependencies
- `python3`, `make`, `g++` - Required for building better-sqlite3
- `sqlite` - SQLite CLI tools
- `curl`, `wget` - Health checks and utilities

### Application Structure
```
/app
├── dist/          # Built frontend assets (production only)
├── src/           # Source code
├── server.js      # Backend server
├── package.json   # Dependencies
└── backend/data/  # Database mount point
```

### Ports Exposed
- `3001` - Backend API server
- `5173` - Frontend Vite dev server

### Health Checks
- Checks both setup endpoint and API health endpoint
- 30-second intervals with 40-second startup grace period

## Database Configuration

### Volume Mounts
```yaml
volumes:
  # Host directory binding for direct database access
  - ./openwebui-data:/app/backend/data:ro
  - ./openwebui-data:/data:ro
```

### Database Paths
The application will look for the database at:
1. `/app/backend/data/webui.db` (primary)
2. `/data/webui.db` (fallback)

### Setup Mode
If no database is configured via `DATABASE_URL` environment variable, the application starts in setup mode accessible at:
- Frontend: http://localhost:5173
- Setup API: http://localhost:3001/setup

## Environment Variables

### Required
- `WEBUI_SECRET_KEY` - Secret key for Open WebUI (auto-generated)

### Optional
- `DATABASE_URL` - SQLite database path (if not set, uses setup mode)
- `NODE_ENV` - Runtime environment (development/production)
- `OLLAMA_BASE_URL` - Ollama service URL
- `TZ` - Timezone (defaults to UTC)

## Commands

### Build Commands
```bash
# Build production image
docker-compose build webui-analytics

# Build development image
docker-compose -f docker-compose.dev.yml build webui-analytics

# Force rebuild (no cache)
docker-compose build --no-cache webui-analytics
```

### Management Commands
```bash
# Start services
docker-compose up -d

# View logs
docker-compose logs -f webui-analytics

# Stop services
docker-compose down

# Restart analytics service
docker-compose restart webui-analytics

# Shell into container
docker exec -it webui-analytics sh
```

### Development Commands
```bash
# Start in development mode with hot reload
docker-compose -f docker-compose.dev.yml up -d

# View development logs
docker-compose -f docker-compose.dev.yml logs -f
```

## Troubleshooting

### Build Issues

#### "better-sqlite3 build failed"
**Solution**: Ensure system dependencies are installed
```dockerfile
RUN apk add --no-cache python3 make g++
```

#### "Permission denied" errors
**Solution**: Check volume mount permissions
```bash
chmod 755 openwebui-data
ls -la openwebui-data/
```

### Runtime Issues

#### "Cannot connect to database"
**Solutions**:
1. Ensure Open WebUI has created the database
2. Check volume mounts: `docker exec webui-analytics ls -la /app/backend/data/`
3. Use setup mode to configure database manually

#### "Port already in use"
**Solution**: Change ports in docker-compose.yml
```yaml
ports:
  - "3002:3001"  # Change host port
  - "5174:5173"  # Change host port
```

#### "Frontend not accessible"
**Solution**: Ensure vite.config.js has `host: '0.0.0.0'`

### Database Access Issues

#### Check database file
```bash
docker exec webui-analytics ls -la /app/backend/data/
docker exec open-webui ls -la /app/backend/data/
```

#### Test database connection
```bash
docker exec webui-analytics sqlite3 /app/backend/data/webui.db ".tables"
```

## Custom Modifications

### Modifying Source Code
1. Edit files in `src/`, `server.js`, etc.
2. For production: Rebuild image
   ```bash
   docker-compose build --no-cache webui-analytics
   docker-compose up -d
   ```
3. For development: Changes are automatically reflected (hot reload)

### Adding Dependencies
1. Update `package.json`
2. Rebuild the image:
   ```bash
   docker-compose build --no-cache webui-analytics
   ```

### Custom Environment Variables
Add to `.env` file or docker-compose environment section:
```yaml
environment:
  - CUSTOM_VAR=value
  - ANOTHER_VAR=another_value
```

## Security Considerations

### Production Deployment
- Change default secret keys
- Use proper firewall rules
- Consider using Docker secrets for sensitive data
- Run with non-root user (already configured)

### Network Security
```yaml
# Restrict to local network only
ports:
  - "127.0.0.1:3001:3001"
  - "127.0.0.1:5173:5173"
```

This build configuration provides a flexible, secure, and maintainable way to deploy Open WebUI Analytics from source code.