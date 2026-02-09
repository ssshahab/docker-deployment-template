# ================================
# Multi-stage Dockerfile Template
# ================================
# Adjust FROM images based on your technology stack

# ================================
# Stage 1: Dependencies
# ================================
FROM node:20-alpine AS deps

WORKDIR /app

# Copy package files
COPY package*.json ./
# Or for pnpm: COPY package.json pnpm-lock.yaml ./
# Or for yarn: COPY package.json yarn.lock ./

# Install dependencies
RUN npm ci --only=production
# Or for pnpm: RUN npm install -g pnpm && pnpm install --frozen-lockfile --prod
# Or for yarn: RUN yarn install --frozen-lockfile --production

# ================================
# Stage 2: Builder
# ================================
FROM node:20-alpine AS builder

WORKDIR /app

# Copy package files and install all dependencies (including dev)
COPY package*.json ./
RUN npm ci
# Or for pnpm: RUN npm install -g pnpm && pnpm install --frozen-lockfile
# Or for yarn: RUN yarn install --frozen-lockfile

# Copy source code
COPY . .

# Build application
RUN npm run build
# Or: RUN pnpm build
# Or: RUN yarn build

# ================================
# Stage 3: Runner (Production)
# ================================
FROM node:20-alpine AS runner

# Install dumb-init for proper signal handling
RUN apk add --no-cache dumb-init

# Create app user for security
RUN addgroup --system --gid 1001 nodejs && \
    adduser --system --uid 1001 appuser

WORKDIR /app

# Set environment to production
ENV NODE_ENV=production

# Copy built application from builder
COPY --from=builder --chown=appuser:nodejs /app/.output ./output
# Adjust path based on your build output:
# Next.js: /app/.next and /app/public
# Vite: /app/dist
# Custom: /app/build

# Copy production dependencies from deps stage
COPY --from=deps --chown=appuser:nodejs /app/node_modules ./node_modules

# Copy package.json for runtime
COPY --chown=appuser:nodejs package.json ./

# Switch to non-root user
USER appuser

# Expose port (adjust as needed)
EXPOSE 3000

# Health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD node -e "require('http').get('http://localhost:3000/health', (r) => {process.exit(r.statusCode === 200 ? 0 : 1)})" || exit 1

# Use dumb-init to handle signals properly
ENTRYPOINT ["dumb-init", "--"]

# Start application
CMD ["node", ".output/server/index.mjs"]
# Adjust based on your setup:
# Next.js: CMD ["node", "server.js"]
# Custom: CMD ["npm", "start"]
# Or: CMD ["node", "dist/index.js"]


# ================================
# ALTERNATIVE: Python/FastAPI
# ================================
# FROM python:3.11-slim
# 
# WORKDIR /app
# 
# # Install system dependencies
# RUN apt-get update && apt-get install -y --no-install-recommends \
#     && rm -rf /var/lib/apt/lists/*
# 
# # Copy requirements and install
# COPY requirements.txt .
# RUN pip install --no-cache-dir -r requirements.txt
# 
# # Copy application
# COPY . .
# 
# # Create non-root user
# RUN useradd -m -u 1001 appuser && chown -R appuser:appuser /app
# USER appuser
# 
# EXPOSE 8000
# 
# CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]


# ================================
# ALTERNATIVE: Go Application
# ================================
# FROM golang:1.21 AS builder
# 
# WORKDIR /app
# COPY go.mod go.sum ./
# RUN go mod download
# 
# COPY . .
# RUN CGO_ENABLED=0 GOOS=linux go build -o app .
# 
# FROM alpine:latest
# RUN apk --no-cache add ca-certificates
# WORKDIR /root/
# COPY --from=builder /app/app .
# 
# EXPOSE 8080
# CMD ["./app"]
