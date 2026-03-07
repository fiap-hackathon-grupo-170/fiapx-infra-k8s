# Infraestrutura AWS - FIAP X Hackathon Grupo 170

Terraform para provisionar a infraestrutura AWS Academy do sistema FIAP X de processamento de videos.

## Arquitetura AWS

```
┌─────────────────────────────────────────────────────────────────┐
│                         AWS Cloud (us-east-1)                   │
│                                                                 │
│  ┌─── VPC 10.0.0.0/16 ─────────────────────────────────────┐   │
│  │                                                           │   │
│  │  ┌─── Subnet Publica (10.0.1.0/24) ──────────────────┐  │   │
│  │  │                                                     │  │   │
│  │  │  ┌──────────────────────────────────────────────┐   │  │   │
│  │  │  │  EC2 (t3.large) - Docker Compose             │   │  │   │
│  │  │  │                                              │   │  │   │
│  │  │  │  ┌──────────────┐  ┌───────────────────┐    │   │  │   │
│  │  │  │  │Video Service │  │Processing Service │    │   │  │   │
│  │  │  │  │(Java :8082)  │  │(Go + FFmpeg)      │    │   │  │   │
│  │  │  │  └──────┬───────┘  └────────┬──────────┘    │   │  │   │
│  │  │  │         │                   │               │   │  │   │
│  │  │  │  ┌──────┴───────────────────┴──────────┐    │   │  │   │
│  │  │  │  │         Docker Network              │    │   │  │   │
│  │  │  │  ├─────────┬──────────┬────────────────┤    │   │  │   │
│  │  │  │  │PostgreSQL│ RabbitMQ │    MinIO       │    │   │  │   │
│  │  │  │  │ :5432    │ :5672   │  :9000/:9001   │    │   │  │   │
│  │  │  │  ├─────────┼──────────┼────────────────┤    │   │  │   │
│  │  │  │  │Keycloak  │  Redis  │   MailHog      │    │   │  │   │
│  │  │  │  │ :8081    │ :6379   │  :8025         │    │   │  │   │
│  │  │  │  ├─────────┴──────────┴────────────────┤    │   │  │   │
│  │  │  │  │Prometheus :9090 │ Grafana :3000     │    │   │  │   │
│  │  │  │  └────────────────────────────────────┘    │   │  │   │
│  │  │  └──────────────────────────────────────────────┘   │  │   │
│  │  └─────────────────────────────────────────────────────┘  │   │
│  └───────────────────────────────────────────────────────────┘   │
│                                                                 │
│  ┌──────────┐                                                   │
│  │   ECR    │  video-service, processing-service                │
│  └──────────┘                                                   │
│                                                                 │
│  ┌──────────┐                                                   │
│  │    S3    │  Terraform state                                  │
│  └──────────┘                                                   │
└─────────────────────────────────────────────────────────────────┘
```

## Recursos Criados

| Recurso | Descricao |
|---------|-----------|
| VPC | VPC com subnets publicas |
| EC2 | Instancia t3.large com Docker Compose (todo o stack) |
| ECR | 2 repositorios (video-service, processing-service) |
| Security Group | Portas abertas para todos os servicos |
| S3 | Bucket para Terraform state |

## Pre-requisitos

1. Conta **AWS Academy** com Learner Lab ativo
2. Credenciais AWS do lab (Access Key, Secret Key, Session Token)

## Como Usar

### Passo 1: Configurar Secrets no GitHub

Va em **Settings > Secrets and variables > Actions** da **organizacao** e adicione:

| Secret | Descricao | Onde encontrar |
|--------|-----------|----------------|
| `AWS_ACCESS_KEY_ID` | Access Key | AWS Academy > Learner Lab > AWS Details |
| `AWS_SECRET_ACCESS_KEY` | Secret Key | AWS Academy > Learner Lab > AWS Details |
| `AWS_SESSION_TOKEN` | Session Token | AWS Academy > Learner Lab > AWS Details |

> **IMPORTANTE**: As credenciais do AWS Academy expiram a cada ~4h. Atualize os secrets quando iniciar uma nova sessao do lab.

### Passo 2: Executar Terraform via GitHub Actions

1. Va em **Actions** > **Terraform - AWS Infrastructure**
2. Clique em **Run workflow**
3. Selecione action = **apply**
4. Aguarde o workflow completar
5. Anote o **EC2 Public IP** nos outputs

### Passo 3: Configurar Secrets de Deploy nos Repos de Servico

Apos o Terraform criar a EC2, adicione nos repos `fiapx-video-service` e `fiapx-processing-service`:

| Secret | Valor |
|--------|-------|
| `EC2_HOST` | IP publico da EC2 (do output do Terraform) |
| `EC2_SSH_KEY` | Conteudo da chave SSH `vockey` (baixe do AWS Academy) |

### Passo 4: Fazer Deploy dos Servicos

Faca push na branch `main` dos repos de servico. O CI/CD vai:
1. Rodar testes
2. Buildar imagem Docker
3. Fazer push para ECR
4. SSH na EC2 e executar `docker compose pull && docker compose up -d`

### Destruir Infraestrutura

1. Va em **Actions** > **Terraform - AWS Infrastructure**
2. Clique em **Run workflow**
3. Selecione action = **destroy**

## URLs da Aplicacao

Apos o deploy, acesse (substitua `EC2_IP` pelo IP publico):

| Servico | URL |
|---------|-----|
| Video Service API | `http://EC2_IP:8082` |
| Swagger UI | `http://EC2_IP:8082/swagger-ui.html` |
| Keycloak Admin | `http://EC2_IP:8081` (admin/admin) |
| MinIO Console | `http://EC2_IP:9001` (minioadmin/minioadmin) |
| RabbitMQ Management | `http://EC2_IP:15672` (guest/guest) |
| Grafana | `http://EC2_IP:3000` (admin/admin) |
| Prometheus | `http://EC2_IP:9090` |
| MailHog | `http://EC2_IP:8025` |

## Custos Estimados (AWS Academy)

| Recurso | Custo/hora |
|---------|-----------|
| EC2 t3.large | ~$0.083 |
| **Total estimado** | **~$0.083/hora (~$2/dia)** |

ECR e S3 possuem free tier generoso.

## Estrutura do Terraform

```
terraform/
├── providers.tf        # Configuracao do provider AWS + backend S3
├── variables.tf        # Variaveis (regiao, tipo EC2, etc.)
├── vpc.tf              # VPC, subnets, internet gateway, route tables
├── security_groups.tf  # Security groups com portas dos servicos
├── ecr.tf              # Repositorios ECR para imagens Docker
├── ec2.tf              # Instancia EC2 com user_data
├── user_data.sh        # Script de bootstrap (Docker, Compose, stack)
├── outputs.tf          # Outputs (IP, URLs, ECR repos)
└── .gitignore          # Ignora state e arquivos sensiveis
```
