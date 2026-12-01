data "aws_availability_zones" "available" { state = "available" }

locals {
  name = "${var.project}-${var.environment}"
  azs  = slice(data.aws_availability_zones.available.names, 0, 2)
}

resource "aws_kms_key" "eks" {
  description             = "EKS ${local.name} secrets encryption"
  enable_key_rotation     = true
  deletion_window_in_days = 30
}
resource "aws_kms_alias" "eks" {
  name          = "alias/${local.name}-eks"
  target_key_id = aws_kms_key.eks.key_id
}

module "vpc" {
  source              = "terraform-aws-modules/vpc/aws"
  version             = "~> 5.0"
  name                = local.name
  cidr                = var.vpc_cidr
  azs                 = local.azs
  private_subnets     = ["10.20.1.0/24", "10.20.2.0/24"]
  public_subnets      = ["10.20.101.0/24", "10.20.102.0/24"]
  enable_nat_gateway  = true
  single_nat_gateway  = var.environment == "dev"
  public_subnet_tags  = { "kubernetes.io/role/elb" = 1 }
  private_subnet_tags = { "kubernetes.io/role/internal-elb" = 1 }
}

module "eks" {
  source                               = "terraform-aws-modules/eks/aws"
  version                              = "~> 20.0"
  cluster_name                         = local.name
  cluster_version                      = var.cluster_version
  subnet_ids                           = module.vpc.private_subnets
  vpc_id                               = module.vpc.vpc_id
  cluster_endpoint_private_access      = true
  cluster_endpoint_public_access       = var.cluster_endpoint_public_access
  cluster_endpoint_public_access_cidrs = var.cluster_endpoint_public_access_cidrs
  cluster_enabled_log_types            = ["api", "audit", "authenticator", "controllerManager", "scheduler"]
  cluster_encryption_config = {
    provider_key_arn = aws_kms_key.eks.arn
    resources        = ["secrets"]
  }
  enable_irsa                              = true
  enable_cluster_creator_admin_permissions = true
  cluster_addons = {
    coredns    = {}
    kube-proxy = {}
    vpc-cni    = { most_recent = true }
  }
  eks_managed_node_groups = {
    default = {
      instance_types = var.environment == "production" ? ["t3.large"] : ["t3.medium"]
      min_size       = var.environment == "production" ? 2 : 1
      max_size       = var.environment == "production" ? 6 : 3
      desired_size   = var.environment == "production" ? 2 : 1
    }
  }
}

resource "aws_ecr_repository" "services" {
  name                 = "${local.name}/services"
  image_tag_mutability = "IMMUTABLE"
  image_scanning_configuration { scan_on_push = true }
  encryption_configuration { encryption_type = "AES256" }
}
resource "aws_ecr_lifecycle_policy" "services" {
  repository = aws_ecr_repository.services.name
  policy = jsonencode({
    rules = [{ rulePriority = 1, description = "Keep the newest 30 images", selection = { tagStatus = "any", countType = "imageCountMoreThan", countNumber = 30 }, action = { type = "expire" } }]
  })
}
