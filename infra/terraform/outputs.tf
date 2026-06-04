output "api_url" {
  description = "Public JSON API endpoint."
  value       = "http://${aws_instance.gateway.public_dns}/v1/chat/completions"
}

output "health_url" {
  description = "Public gateway health endpoint."
  value       = "http://${aws_instance.gateway.public_dns}/health"
}

output "gateway_public_ip" {
  description = "Public IP of the API gateway and SSH bastion."
  value       = aws_instance.gateway.public_ip
}

output "gateway_public_dns" {
  description = "Public DNS name of the API gateway."
  value       = aws_instance.gateway.public_dns
}

output "engine_private_ip" {
  description = "Private IP of the iii engine VM."
  value       = aws_instance.engine.private_ip
}

output "caller_private_ip" {
  description = "Private IP of the TypeScript caller worker VM."
  value       = aws_instance.caller.private_ip
}

output "inference_private_ip" {
  description = "Private IP of the Python inference worker VM."
  value       = aws_instance.inference.private_ip
}

output "ssh_gateway_command" {
  description = "Example SSH command for the gateway."
  value       = "ssh ec2-user@${aws_instance.gateway.public_ip}"
}

output "ssh_private_proxyjump_example" {
  description = "Example SSH command for a private VM through the gateway."
  value       = "ssh -J ec2-user@${aws_instance.gateway.public_ip} ec2-user@${aws_instance.engine.private_ip}"
}
