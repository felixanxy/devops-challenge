####################################
# Terraform & Provider Configuration
####################################
terraform {
  required_version = ">= 1.5.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

   backend "s3" {
   bucket                      = "felix-devops-challenge-tfstate"
   key                         = "dev/terraform.tfstate"
   region                      = "us-east-1"
   encrypt                     = true
   skip_metadata_api_check     = true
   skip_region_validation      = true
   skip_credentials_validation = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Environment = var.environment
      Project     = var.project_name
      ManagedBy   = "terraform"
    }
  }
}

####################################
# Networking Module
####################################
module "networking" {
  source = "../../modules/networking"

  project_name       = var.project_name
  environment        = var.environment
  vpc_cidr           = var.vpc_cidr
  public_subnet_cidr = var.public_subnet_cidr
  availability_zone  = var.availability_zone
  allowed_ssh_cidrs  = var.allowed_ssh_cidrs
}

####################################
# IAM Module
####################################
module "iam" {
  source = "../../modules/iam"

  project_name = var.project_name
  environment  = var.environment
}

####################################
# EC2 Module
####################################
module "ec2" {
  source = "../../modules/ec2"

  project_name          = var.project_name
  environment           = var.environment
  app_name              = var.app_name
  ami_id                = var.ami_id
  instance_type         = var.instance_type
  subnet_id             = module.networking.public_subnet_id
  security_group_id     = module.networking.security_group_id
  instance_profile_name = module.iam.instance_profile_name
  key_name              = var.key_name
  volume_size           = var.volume_size

  jenkins_admin_user     = var.jenkins_admin_user
  jenkins_admin_password = var.jenkins_admin_password
  dockerhub_username     = var.dockerhub_username
  dockerhub_token        = var.dockerhub_token
  github_repo_url        = var.github_repo_url
  github_token           = var.github_token
}