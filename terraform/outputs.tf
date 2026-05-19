output "engine_private_ip" {
  description = "Private IP of the iii engine VM"
  value       = google_compute_instance.engine.network_interface[0].network_ip
}

output "inference_worker_private_ip" {
  description = "Private IP of the inference worker VM"
  value       = google_compute_instance.inference_worker.network_interface[0].network_ip
}

output "caller_worker_private_ip" {
  description = "Private IP of the caller worker VM"
  value       = google_compute_instance.caller_worker.network_interface[0].network_ip
}

output "caller_worker_public_ip" {
  description = "Public IP of the caller worker VM (API endpoint)"
  value       = google_compute_instance.caller_worker.network_interface[0].access_config[0].nat_ip
}

output "api_endpoint" {
  description = "HTTP API endpoint for inference"
  value       = "http://${google_compute_instance.caller_worker.network_interface[0].access_config[0].nat_ip}:3111/v1/chat/completions"
}

output "ssh_commands" {
  description = "SSH commands to connect to VMs"
  value = {
    engine           = "gcloud compute ssh ubuntu@iii-engine --zone=${var.zone} --tunnel-through-iap"
    inference_worker = "gcloud compute ssh ubuntu@iii-inference-worker --zone=${var.zone} --tunnel-through-iap"
    caller_worker    = "gcloud compute ssh ubuntu@iii-caller-worker --zone=${var.zone} --tunnel-through-iap"
  }
}

output "test_api_command" {
  description = "curl command to test the API"
  value       = "curl -X POST http://${google_compute_instance.caller_worker.network_interface[0].access_config[0].nat_ip}:3111/v1/chat/completions -H 'Content-Type: application/json' -d '{\"messages\": [{\"role\": \"user\", \"content\": \"What is 2+2?\"}]}'"
}
