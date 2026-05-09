output "instance_id" {
  description = "ID of the EC2 instance"
  value       = aws_instance.main.id
}

output "public_ip" {
  description = "Elastic public IP of the EC2 instance"
  value       = aws_eip.main.public_ip
}

output "private_ip" {
  description = "Private IP of the EC2 instance"
  value       = aws_instance.main.private_ip
}

output "jenkins_url" {
  description = "URL to access Jenkins"
  value       = "http://${aws_eip.main.public_ip}:8080"
}

output "prometheus_url" {
  description = "URL to access Prometheus"
  value       = "http://${aws_eip.main.public_ip}:30090"
}

output "grafana_url" {
  description = "URL to access Grafana"
  value       = "http://${aws_eip.main.public_ip}:30030"
}