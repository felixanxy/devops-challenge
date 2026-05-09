####################################
# EC2 Instance
####################################
resource "aws_instance" "main" {
  ami                    = var.ami_id
  instance_type          = var.instance_type
  subnet_id              = var.subnet_id
  vpc_security_group_ids = [var.security_group_id]
  iam_instance_profile   = var.instance_profile_name
  key_name               = var.key_name

  root_block_device {
    volume_size           = var.volume_size
    volume_type           = "gp3"
    delete_on_termination = true

    tags = {
      Name        = "${var.project_name}-${var.environment}-root-volume"
      Environment = var.environment
      Project     = var.project_name
      ManagedBy   = "terraform"
    }
  }

  user_data = templatefile("${path.module}/userdata.sh", {
    project_name           = var.project_name
    environment            = var.environment
    app_name               = var.app_name
    jenkins_admin_user     = var.jenkins_admin_user
    jenkins_admin_password = var.jenkins_admin_password
    dockerhub_username     = var.dockerhub_username
    dockerhub_token        = var.dockerhub_token
    github_repo_url        = var.github_repo_url
    github_token           = var.github_token
  })

  user_data_replace_on_change = true

  tags = {
    Name        = "${var.project_name}-${var.environment}-server"
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "terraform"
  }
}

####################################
# Elastic IP
####################################
resource "aws_eip" "main" {
  instance = aws_instance.main.id
  domain   = "vpc"

  tags = {
    Name        = "${var.project_name}-${var.environment}-eip"
    Environment = var.environment
    Project     = var.project_name
    ManagedBy   = "terraform"
  }
}