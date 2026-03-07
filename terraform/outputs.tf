output "ec2_public_ip" {
  description = "Public IP of the EC2 instance"
  value       = aws_instance.app.public_ip
}

output "ec2_instance_id" {
  description = "EC2 instance ID"
  value       = aws_instance.app.id
}

output "ecr_video_service_url" {
  description = "ECR repository URL for Video Service"
  value       = aws_ecr_repository.video_service.repository_url
}

output "ecr_processing_service_url" {
  description = "ECR repository URL for Processing Service"
  value       = aws_ecr_repository.processing_service.repository_url
}

output "ecr_frontend_url" {
  description = "ECR repository URL for Frontend"
  value       = aws_ecr_repository.frontend.repository_url
}

output "vpc_id" {
  description = "VPC ID"
  value       = aws_vpc.main.id
}

output "security_group_id" {
  description = "Security Group ID"
  value       = aws_security_group.app.id
}

output "app_urls" {
  description = "Application URLs (replace EC2_IP with the public IP)"
  value = {
    frontend             = "http://${aws_instance.app.public_ip}:8085"
    video_service_api    = "http://${aws_instance.app.public_ip}:8082"
    video_service_swagger = "http://${aws_instance.app.public_ip}:8082/swagger-ui.html"
    keycloak             = "http://${aws_instance.app.public_ip}:8081"
    minio_console        = "http://${aws_instance.app.public_ip}:9001"
    rabbitmq_management  = "http://${aws_instance.app.public_ip}:15672"
    grafana              = "http://${aws_instance.app.public_ip}:3000"
    prometheus           = "http://${aws_instance.app.public_ip}:9090"
    mailhog              = "http://${aws_instance.app.public_ip}:8025"
  }
}
