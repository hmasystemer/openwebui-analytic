#!/bin/bash

# Open WebUI Analytics - Deployment Test Script
# This script tests the deployment and provides diagnostic information

echo "🧪 Open WebUI Analytics - Deployment Test"
echo "=========================================="

# Function to check if command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to check port availability
check_port() {
    local port=$1
    local service=$2
    if curl -s -o /dev/null -w "%{http_code}" http://localhost:$port 2>/dev/null | grep -q "200"; then
        echo "✅ $service (port $port): Accessible"
        return 0
    else
        echo "❌ $service (port $port): Not accessible"
        return 1
    fi
}

# Check prerequisites
echo "📋 Checking Prerequisites..."
if command_exists docker; then
    echo "✅ Docker: $(docker --version)"
else
    echo "❌ Docker: Not installed"
    exit 1
fi

if command_exists docker-compose; then
    echo "✅ Docker Compose: $(docker-compose --version)"
else
    echo "❌ Docker Compose: Not installed"
    exit 1
fi

# Check if containers are running
echo ""
echo "🐳 Container Status:"
if docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}" | grep -E "(open-webui|webui-analytics)"; then
    echo "✅ Containers found"
else
    echo "❌ No analytics containers running"
    echo "Run: docker-compose -f docker-compose.universal.yml up -d"
    exit 1
fi

# Check service accessibility
echo ""
echo "🌐 Service Accessibility:"
sleep 5  # Wait a moment for services to be ready

check_port 3000 "Open WebUI"
check_port 3001 "Analytics API" 
check_port 5173 "Analytics UI"

# Test API endpoints
echo ""
echo "🔍 API Endpoint Tests:"

if curl -s http://localhost:3001/api/stats/overview >/dev/null; then
    echo "✅ Overview API: Working"
    overview_data=$(curl -s http://localhost:3001/api/stats/overview)
    echo "   Data: $overview_data"
else
    echo "❌ Overview API: Failed"
fi

if curl -s http://localhost:3001/api/stats/users >/dev/null; then
    echo "✅ Users API: Working"
    user_count=$(curl -s http://localhost:3001/api/stats/users | jq length 2>/dev/null || echo "unknown")
    echo "   Users found: $user_count"
else
    echo "❌ Users API: Failed"
fi

# Check database file
echo ""
echo "💾 Database Status:"
if [ -f openwebui-data/webui.db ]; then
    db_size=$(du -h openwebui-data/webui.db | cut -f1)
    echo "✅ Database file: Found ($db_size)"
else
    echo "❌ Database file: Not found"
fi

# Check container health
echo ""
echo "🏥 Container Health:"
for container in $(docker ps --format "{{.Names}}" | grep -E "(open-webui|webui-analytics)"); do
    health=$(docker inspect --format='{{.State.Health.Status}}' $container 2>/dev/null || echo "no-health-check")
    echo "   $container: $health"
done

# Check logs for errors
echo ""
echo "📋 Recent Logs Check:"
if docker logs webui-analytics --tail 5 2>/dev/null | grep -i error; then
    echo "⚠️  Errors found in analytics logs"
else
    echo "✅ No recent errors in analytics logs"
fi

# Performance check
echo ""
echo "📊 Performance Check:"
response_time=$(curl -s -o /dev/null -w "%{time_total}" http://localhost:3001/api/stats/overview 2>/dev/null || echo "failed")
if [ "$response_time" != "failed" ]; then
    echo "✅ API response time: ${response_time}s"
else
    echo "❌ API response time: Failed to measure"
fi

# Summary
echo ""
echo "📄 Summary:"
echo "==========="
echo "Access your analytics at:"
echo "  - Analytics Dashboard: http://localhost:5173"
echo "  - Analytics API: http://localhost:3001"
echo "  - Open WebUI: http://localhost:3000"
echo ""
echo "For troubleshooting, run:"
echo "  docker-compose -f docker-compose.universal.yml logs -f"
echo ""
echo "Test completed at: $(date)"