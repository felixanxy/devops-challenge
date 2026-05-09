output "server_public_ip" {
  description = "Public IP of the server"
  value       = module.ec2.public_ip
}

output "jenkins_url" {
  description = "Jenkins UI URL"
  value       = module.ec2.jenkins_url
}

output "prometheus_url" {
  description = "Prometheus UI URL"
  value       = module.ec2.prometheus_url
}

output "grafana_url" {
  description = "Grafana UI URL"
  value       = module.ec2.grafana_url
}

output "vpc_id" {
  description = "VPC ID"
  value       = module.networking.vpc_id
}

output "instance_id" {
  description = "EC2 instance ID"
  value       = module.ec2.instance_id
}
