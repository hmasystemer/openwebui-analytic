#!/bin/bash

# Open WebUI Analytics - Build and Deploy Script
# This script builds the Docker image from source and deploys it

set -e  # Exit on any error

echo "🔨 Open WebUI Analytics - Build and Deploy from Source"
echo "================================================="

# Check if Docker is available
if ! command -v docker &> /dev/null; then
    echo "❌ Docker is not installed or not available"
    exit 1
fi

if ! command -v docker-compose &> /dev/null; then
    echo "❌ Docker Compose is not installed or not available"
    exit 1
fi

# Create data directory
echo "📁 Creating data directory..."
mkdir -p openwebui-data
chmod 755 openwebui-data

# Create environment file if it doesn't exist
if [ ! -f .env ]; then
    echo "⚙️ Creating environment file..."
    cat > .env << EOF
# Open WebUI Analytics Configuration
WEBUI_SECRET_KEY=$(openssl rand -hex 32 2>/dev/null || echo "fallback-secret-key-$(date +%s)")
OLLAMA_BASE_URL=http://host.docker.internal:11434
NODE_ENV=development
EOF
    echo "✅ Environment file created"
else
    echo "⚙️ Using existing environment file"
fi

# Build the Docker image
echo "🔨 Building Analytics Docker image from source..."
docker-compose build --no-cache webui-analytics

echo "✅ Image built successfully"

# Start the services
echo "🚀 Starting services..."
docker-compose up -d

# Wait a moment for services to start
sleep 5

# Check status
echo "📊 Service Status:"
docker-compose ps

echo ""
echo "🌐 Access Points:"
echo "  - Open WebUI:     http://localhost:3000"
echo "  - Analytics UI:   http://localhost:5173"
echo "  - Analytics API:  http://localhost:3001"

echo ""
echo "📋 To view logs:"
echo "  docker-compose logs -f"

echo ""
echo "🛑 To stop services:"
echo "  docker-compose down"

echo ""
echo "🔍 To rebuild after code changes:"
echo "  docker-compose build --no-cache webui-analytics"
echo "  docker-compose up -d"

echo ""
echo "✅ Deployment complete!"