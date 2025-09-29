# Multi-stage build for Open WebUI Analytics
FROM node:18-alpine AS builder

# Set working directory
WORKDIR /app

# Copy package files
COPY package*.json ./

# Install all dependencies (including dev dependencies for build)
RUN npm ci --only=production=false

# Copy source code
COPY . .

# Build the frontend
RUN npm run build

# Production stage
FROM node:18-alpine AS production

# Install system dependencies
RUN apk add --no-cache \
    python3 \
    make \
    g++ \
    sqlite \
    curl \
    wget

# Create non-root user
RUN addgroup -g 1001 -S nodejs && \
    adduser -S analytics -u 1001 -G nodejs

# Set working directory
WORKDIR /app

# Copy package files
COPY package*.json ./

# Install only production dependencies
RUN npm ci --only=production && npm cache clean --force

# Copy built application from builder stage
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/index.html ./
COPY --from=builder /app/server.js ./
COPY --from=builder /app/vite.config.js ./

# Copy source files needed for runtime
COPY src ./src

# Create necessary directories and set permissions
RUN mkdir -p /app/backend/data && \
    mkdir -p /data && \
    chown -R analytics:nodejs /app && \
    chmod -R 755 /app

# Switch to non-root user
USER analytics

# Expose ports
EXPOSE 3001 5173

# Health check
HEALTHCHECK --interval=30s --timeout=10s --start-period=40s --retries=3 \
    CMD wget --no-verbose --tries=1 --spider http://localhost:3001/setup || \
        wget --no-verbose --tries=1 --spider http://localhost:3001/api/health || exit 1

# Default command
CMD ["npm", "run", "dev"]