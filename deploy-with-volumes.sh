#!/bin/bash

# Open WebUI Analytics - Docker Volume Deployment Script
# This script manages deployment with Docker volumes for container orchestration

set -e

echo "🐳 Open WebUI Analytics - Docker Volume Deployment"
echo "=================================================="

# Configuration
COMPOSE_FILE="docker-compose.orchestration.yml"
PROJECT_NAME="openwebui-analytics"
VOLUME_NAME="openwebui_data"

# Functions
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $1"
}

check_prerequisites() {
    log "Checking prerequisites..."
    
    if ! command -v docker &> /dev/null; then
        echo "❌ Docker not found. Please install Docker."
        exit 1
    fi
    
    if ! command -v docker-compose &> /dev/null; then
        echo "❌ Docker Compose not found. Please install Docker Compose."
        exit 1
    fi
    
    echo "✅ Docker: $(docker --version)"
    echo "✅ Docker Compose: $(docker-compose --version)"
}

create_environment() {
    log "Setting up environment..."
    
    if [ ! -f .env ]; then
        cat > .env << EOF
# Open WebUI Analytics - Volume Configuration
WEBUI_SECRET_KEY=$(openssl rand -hex 32 2>/dev/null || echo "fallback-secret-$(date +%s)")
OLLAMA_BASE_URL=http://host.docker.internal:11434
NODE_ENV=development
STARTUP_DELAY=90
VOLUME_PATH=./openwebui-data
EOF
        log "✅ Environment file created"
    else
        log "✅ Using existing environment file"
    fi
}

initialize_volume() {
    log "Initializing Docker volume..."
    
    # Create volume if it doesn't exist
    if ! docker volume inspect $VOLUME_NAME &> /dev/null; then
        docker volume create $VOLUME_NAME
        log "✅ Volume '$VOLUME_NAME' created"
    else
        log "✅ Volume '$VOLUME_NAME' already exists"
    fi
    
    # Initialize volume structure
    log "Setting up volume directory structure..."
    docker-compose -f $COMPOSE_FILE --profile init run --rm db-init
    log "✅ Volume initialized"
}

deploy_services() {
    log "Deploying services with Docker volumes..."
    
    # Stop any running services
    docker-compose -f $COMPOSE_FILE down 2>/dev/null || true
    
    # Start services
    log "Starting Open WebUI and Analytics services..."
    docker-compose -f $COMPOSE_FILE up -d --build
    
    log "✅ Services started"
}

monitor_startup() {
    log "Monitoring service startup..."
    
    local max_wait=600
    local check_interval=15
    local elapsed=0
    
    while [ $elapsed -lt $max_wait ]; do
        log "Checking service health... ($elapsed/${max_wait}s)"
        
        # Check Open WebUI health
        if docker inspect --format='{{.State.Health.Status}}' open-webui 2>/dev/null | grep -q "healthy"; then
            log "✅ Open WebUI is healthy"
            break
        else
            log "⏳ Open WebUI still initializing..."
        fi
        
        sleep $check_interval
        elapsed=$((elapsed + check_interval))
    done
    
    if [ $elapsed -ge $max_wait ]; then
        log "⚠️  Open WebUI health check timeout - continuing anyway"
    fi
    
    # Monitor analytics service
    log "Monitoring analytics service startup..."
    elapsed=0
    
    while [ $elapsed -lt $max_wait ]; do
        log "Checking analytics service... ($elapsed/${max_wait}s)"
        
        if curl -s -f http://localhost:3001/api/stats/overview &>/dev/null; then
            log "✅ Analytics API is responding"
            break
        else
            log "⏳ Analytics API not ready yet..."
        fi
        
        sleep $check_interval
        elapsed=$((elapsed + check_interval))
    done
    
    if [ $elapsed -ge $max_wait ]; then
        log "❌ Analytics service startup timeout"
        show_troubleshooting
        return 1
    fi
}

inspect_volume() {
    log "Inspecting Docker volume..."
    
    echo "Volume information:"
    docker volume inspect $VOLUME_NAME
    
    echo ""
    echo "Volume contents:"
    docker run --rm -v $VOLUME_NAME:/inspect alpine ls -la /inspect
    
    if docker run --rm -v $VOLUME_NAME:/inspect alpine test -f /inspect/webui.db; then
        echo ""
        echo "Database file details:"
        docker run --rm -v $VOLUME_NAME:/inspect alpine ls -la /inspect/webui.db
    else
        echo ""
        echo "⚠️  Database file not found in volume"
    fi
}

show_status() {
    log "Service status:"
    docker-compose -f $COMPOSE_FILE ps
    
    echo ""
    echo "Volume status:"
    inspect_volume
    
    echo ""
    echo "Container logs (last 10 lines):"
    echo "=== Open WebUI logs ==="
    docker logs open-webui --tail 10
    echo ""
    echo "=== Analytics logs ==="
    docker logs webui-analytics --tail 10
}

test_services() {
    log "Testing service endpoints..."
    
    # Test Open WebUI
    if curl -s -f http://localhost:3000 &>/dev/null; then
        echo "✅ Open WebUI accessible at http://localhost:3000"
    else
        echo "❌ Open WebUI not accessible"
    fi
    
    # Test Analytics API
    if curl -s -f http://localhost:3001/api/stats/overview &>/dev/null; then
        echo "✅ Analytics API accessible at http://localhost:3001"
        echo "   Sample data: $(curl -s http://localhost:3001/api/stats/overview | head -c 100)..."
    else
        echo "❌ Analytics API not accessible"
    fi
    
    # Test Analytics UI
    if curl -s -f http://localhost:5173 &>/dev/null; then
        echo "✅ Analytics UI accessible at http://localhost:5173"
    else
        echo "❌ Analytics UI not accessible"
    fi
}

show_troubleshooting() {
    echo ""
    echo "🔧 Troubleshooting Information:"
    echo "=============================="
    
    echo ""
    echo "1. Check container status:"
    echo "   docker-compose -f $COMPOSE_FILE ps"
    
    echo ""
    echo "2. View detailed logs:"
    echo "   docker logs open-webui"
    echo "   docker logs webui-analytics"
    
    echo ""
    echo "3. Inspect volume contents:"
    echo "   docker run --rm -v $VOLUME_NAME:/inspect alpine ls -la /inspect"
    
    echo ""
    echo "4. Test volume accessibility:"
    echo "   docker run --rm -v $VOLUME_NAME:/test alpine test -f /test/webui.db && echo 'DB exists' || echo 'DB missing'"
    
    echo ""
    echo "5. Restart services:"
    echo "   docker-compose -f $COMPOSE_FILE restart"
    
    echo ""
    echo "6. Clean deployment:"
    echo "   docker-compose -f $COMPOSE_FILE down"
    echo "   docker volume rm $VOLUME_NAME"
    echo "   ./deploy-with-volumes.sh"
}

# Main execution
case "${1:-deploy}" in
    "deploy")
        check_prerequisites
        create_environment
        initialize_volume
        deploy_services
        monitor_startup
        test_services
        echo ""
        echo "🎉 Deployment complete!"
        echo ""
        echo "Access points:"
        echo "  - Open WebUI:     http://localhost:3000"
        echo "  - Analytics UI:   http://localhost:5173"
        echo "  - Analytics API:  http://localhost:3001"
        ;;
    
    "status")
        show_status
        ;;
    
    "test")
        test_services
        ;;
    
    "volume")
        inspect_volume
        ;;
    
    "troubleshoot")
        show_troubleshooting
        ;;
    
    "monitor")
        log "Starting volume monitor..."
        docker-compose -f $COMPOSE_FILE --profile monitor up -d volume-monitor
        docker logs -f volume-monitor
        ;;
    
    "clean")
        log "Cleaning up deployment..."
        docker-compose -f $COMPOSE_FILE down
        read -p "Remove volume '$VOLUME_NAME'? (y/N): " -n 1 -r
        echo
        if [[ $REPLY =~ ^[Yy]$ ]]; then
            docker volume rm $VOLUME_NAME 2>/dev/null || true
            log "Volume removed"
        fi
        ;;
    
    *)
        echo "Usage: $0 [deploy|status|test|volume|troubleshoot|monitor|clean]"
        echo ""
        echo "Commands:"
        echo "  deploy       - Full deployment with volume setup"
        echo "  status       - Show current status"
        echo "  test         - Test service endpoints"
        echo "  volume       - Inspect volume contents"
        echo "  troubleshoot - Show troubleshooting information"
        echo "  monitor      - Start volume monitoring service"
        echo "  clean        - Clean up deployment"
        exit 1
        ;;
esac