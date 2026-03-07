#!/bin/bash
set -e

echo "=== FIAPX Hackathon 170 - EC2 Setup ==="

# Update system
yum update -y

# Install Docker
yum install -y docker git
systemctl enable docker
systemctl start docker
usermod -a -G docker ec2-user

# Install Docker Compose v2
DOCKER_COMPOSE_VERSION="v2.24.0"
mkdir -p /usr/local/lib/docker/cli-plugins
curl -SL "https://github.com/docker/compose/releases/download/$${DOCKER_COMPOSE_VERSION}/docker-compose-linux-x86_64" \
  -o /usr/local/lib/docker/cli-plugins/docker-compose
chmod +x /usr/local/lib/docker/cli-plugins/docker-compose

# Also install as standalone for compatibility
cp /usr/local/lib/docker/cli-plugins/docker-compose /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose

# Login to ECR
aws ecr get-login-password --region ${aws_region} | docker login --username AWS --password-stdin ${aws_account_id}.dkr.ecr.${aws_region}.amazonaws.com

# Create app directory
mkdir -p /home/ec2-user/app
cd /home/ec2-user/app

# Create .env with ECR image URLs
cat > .env << 'ENVFILE'
# ECR Image URLs
ECR_VIDEO_SERVICE_IMAGE=${ecr_video_service_repo}:latest
ECR_PROCESSING_SERVICE_IMAGE=${ecr_processing_repo}:latest
AWS_REGION=${aws_region}
AWS_ACCOUNT_ID=${aws_account_id}

# PostgreSQL Videos
POSTGRES_VIDEOS_DB=videos
POSTGRES_VIDEOS_USER=video_user
POSTGRES_VIDEOS_PASSWORD=video_pass

# PostgreSQL Jobs
POSTGRES_JOBS_DB=jobs
POSTGRES_JOBS_USER=job_user
POSTGRES_JOBS_PASSWORD=job_pass

# MinIO
MINIO_ROOT_USER=minioadmin
MINIO_ROOT_PASSWORD=minioadmin

# RabbitMQ
RABBITMQ_DEFAULT_USER=guest
RABBITMQ_DEFAULT_PASS=guest

# Keycloak
KEYCLOAK_ADMIN=admin
KEYCLOAK_ADMIN_PASSWORD=admin
ENVFILE

# Create deploy script
cat > deploy.sh << 'DEPLOYSCRIPT'
#!/bin/bash
set -e
cd /home/ec2-user/app
source .env

# Login to ECR
aws ecr get-login-password --region $AWS_REGION | docker login --username AWS --password-stdin $AWS_ACCOUNT_ID.dkr.ecr.$AWS_REGION.amazonaws.com

# Pull latest images and restart
docker compose pull video-service processing-service 2>/dev/null || true
docker compose up -d
docker system prune -f
echo "Deploy completed at $(date)"
DEPLOYSCRIPT
chmod +x deploy.sh

# Create docker-compose.yml with full stack
cat > docker-compose.yml << 'COMPOSEFILE'
version: '3.8'

services:
  # ===== INFRASTRUCTURE =====

  postgres-videos:
    image: postgres:15-alpine
    container_name: postgres-videos
    ports:
      - "5432:5432"
    environment:
      POSTGRES_DB: $${POSTGRES_VIDEOS_DB:-videos}
      POSTGRES_USER: $${POSTGRES_VIDEOS_USER:-video_user}
      POSTGRES_PASSWORD: $${POSTGRES_VIDEOS_PASSWORD:-video_pass}
    volumes:
      - videos-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U video_user -d videos"]
      interval: 10s
      timeout: 5s
      retries: 5
    restart: always

  postgres-jobs:
    image: postgres:15-alpine
    container_name: postgres-jobs
    ports:
      - "5433:5432"
    environment:
      POSTGRES_DB: $${POSTGRES_JOBS_DB:-jobs}
      POSTGRES_USER: $${POSTGRES_JOBS_USER:-job_user}
      POSTGRES_PASSWORD: $${POSTGRES_JOBS_PASSWORD:-job_pass}
    volumes:
      - jobs-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U job_user -d jobs"]
      interval: 10s
      timeout: 5s
      retries: 5
    restart: always

  minio:
    image: minio/minio:latest
    container_name: minio
    ports:
      - "9000:9000"
      - "9001:9001"
    environment:
      MINIO_ROOT_USER: $${MINIO_ROOT_USER:-minioadmin}
      MINIO_ROOT_PASSWORD: $${MINIO_ROOT_PASSWORD:-minioadmin}
    command: server /data --console-address ":9001"
    volumes:
      - minio-data:/data
    healthcheck:
      test: ["CMD", "curl", "-f", "http://localhost:9000/minio/health/live"]
      interval: 30s
      timeout: 20s
      retries: 3
    restart: always

  rabbitmq:
    image: rabbitmq:3.12-management-alpine
    container_name: rabbitmq
    ports:
      - "5672:5672"
      - "15672:15672"
    environment:
      RABBITMQ_DEFAULT_USER: $${RABBITMQ_DEFAULT_USER:-guest}
      RABBITMQ_DEFAULT_PASS: $${RABBITMQ_DEFAULT_PASS:-guest}
    volumes:
      - rabbitmq-data:/var/lib/rabbitmq
    healthcheck:
      test: ["CMD", "rabbitmq-diagnostics", "ping"]
      interval: 30s
      timeout: 10s
      retries: 5
    restart: always

  redis:
    image: redis:7-alpine
    container_name: redis
    ports:
      - "6379:6379"
    volumes:
      - redis-data:/data
    restart: always

  keycloak:
    image: quay.io/keycloak/keycloak:23.0
    container_name: keycloak
    ports:
      - "8081:8080"
    environment:
      KEYCLOAK_ADMIN: $${KEYCLOAK_ADMIN:-admin}
      KEYCLOAK_ADMIN_PASSWORD: $${KEYCLOAK_ADMIN_PASSWORD:-admin}
    command: start-dev
    depends_on:
      postgres-videos:
        condition: service_healthy
    restart: always

  mailhog:
    image: mailhog/mailhog:latest
    container_name: mailhog
    ports:
      - "1025:1025"
      - "8025:8025"
    restart: always

  prometheus:
    image: prom/prometheus:latest
    container_name: prometheus
    ports:
      - "9090:9090"
    volumes:
      - prometheus-data:/prometheus
    restart: always

  grafana:
    image: grafana/grafana:latest
    container_name: grafana
    ports:
      - "3000:3000"
    environment:
      GF_SECURITY_ADMIN_PASSWORD: admin
    volumes:
      - grafana-data:/var/lib/grafana
    depends_on:
      - prometheus
    restart: always

  # ===== APPLICATION SERVICES =====

  video-service:
    image: $${ECR_VIDEO_SERVICE_IMAGE:-fiapx/video-service:latest}
    container_name: video-service
    ports:
      - "8082:8082"
    environment:
      DB_HOST: postgres-videos
      DB_PORT: 5432
      DB_NAME: videos
      DB_USER: video_user
      DB_PASSWORD: video_pass
      MINIO_ENDPOINT: http://minio:9000
      MINIO_ACCESS_KEY: minioadmin
      MINIO_SECRET_KEY: minioadmin
      RABBITMQ_HOST: rabbitmq
      RABBITMQ_PORT: 5672
      RABBITMQ_USER: guest
      RABBITMQ_PASSWORD: guest
      REDIS_HOST: redis
      REDIS_PORT: 6379
      KEYCLOAK_ISSUER_URI: http://keycloak:8080/realms/fiapx
      SPRING_PROFILES_ACTIVE: docker
    depends_on:
      postgres-videos:
        condition: service_healthy
      rabbitmq:
        condition: service_healthy
      minio:
        condition: service_healthy
    restart: always

  processing-service:
    image: $${ECR_PROCESSING_SERVICE_IMAGE:-fiapx/processing-service:latest}
    container_name: processing-service
    environment:
      RABBITMQ_URL: amqp://guest:guest@rabbitmq:5672/
      RABBITMQ_PROCESSING_QUEUE: video.processing
      RABBITMQ_STATUS_QUEUE: video.status
      RABBITMQ_DLQ: video.processing.dlq
      RABBITMQ_EXCHANGE: fiapx.video
      RABBITMQ_PREFETCH: 5
      MINIO_ENDPOINT: minio:9000
      MINIO_ACCESS_KEY: minioadmin
      MINIO_SECRET_KEY: minioadmin
      MINIO_USE_SSL: "false"
      MINIO_UPLOAD_BUCKET: uploads
      MINIO_ZIP_BUCKET: zips
      DATABASE_URL: postgresql://job_user:job_pass@postgres-jobs:5432/jobs?sslmode=disable
      WORKER_COUNT: 3
      FFMPEG_FPS: 1
      FFMPEG_FORMAT: png
      SMTP_HOST: mailhog
      SMTP_PORT: 1025
      SMTP_FROM: noreply@fiapx.local
      NOTIFICATION_TO: admin@fiapx.local
      METRICS_PORT: 8083
      LOG_LEVEL: info
      TEMP_DIR: /tmp/fiapx
    ports:
      - "8083:8083"
    depends_on:
      postgres-jobs:
        condition: service_healthy
      rabbitmq:
        condition: service_healthy
      minio:
        condition: service_healthy
    restart: always

volumes:
  videos-data:
  jobs-data:
  minio-data:
  rabbitmq-data:
  redis-data:
  prometheus-data:
  grafana-data:

networks:
  default:
    name: fiapx-network
COMPOSEFILE

# Set permissions
chown -R ec2-user:ec2-user /home/ec2-user/app

# Start infrastructure services first, then app services will fail gracefully
# until images are pushed via CI/CD
su - ec2-user -c "cd /home/ec2-user/app && docker compose up -d postgres-videos postgres-jobs minio rabbitmq redis keycloak mailhog prometheus grafana" || true

echo "=== EC2 Setup Complete ==="