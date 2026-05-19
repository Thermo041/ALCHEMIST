# Engine VM - Runs iii engine
resource "google_compute_instance" "engine" {
  name         = "iii-engine"
  machine_type = "e2-medium"
  zone         = var.zone

  tags = ["iii-vm", "iii-engine"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = 20
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.private_subnet.id
    # No external IP. The caller worker VM is the only public endpoint.
  }

  metadata = {
    ssh-keys = "ubuntu:${var.ssh_public_key}"
  }

  metadata_startup_script = file("${path.module}/startup-scripts/engine.sh")

  service_account {
    scopes = ["cloud-platform"]
  }

  allow_stopping_for_update = true
}

# Inference Worker VM - Runs Python inference worker
resource "google_compute_instance" "inference_worker" {
  name         = "iii-inference-worker"
  machine_type = "e2-standard-4" # 4 vCPUs, 16GB RAM for model inference
  zone         = var.zone

  tags = ["iii-vm", "iii-worker"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = 30
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.private_subnet.id
    # No external IP - private only
  }

  metadata = {
    ssh-keys  = "ubuntu:${var.ssh_public_key}"
    engine-ip = google_compute_instance.engine.network_interface[0].network_ip
  }

  metadata_startup_script = file("${path.module}/startup-scripts/inference-worker.sh")

  service_account {
    scopes = ["cloud-platform"]
  }

  allow_stopping_for_update = true

  depends_on = [google_compute_instance.engine]
}

# Caller Worker VM - Runs TypeScript caller worker + HTTP endpoint
resource "google_compute_instance" "caller_worker" {
  name         = "iii-caller-worker"
  machine_type = "e2-medium"
  zone         = var.zone

  tags = ["iii-vm", "iii-worker", "iii-api"]

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-2404-lts-amd64"
      size  = 20
      type  = "pd-standard"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.private_subnet.id

    # External IP for public API access
    access_config {
      # Ephemeral external IP
    }
  }

  metadata = {
    ssh-keys  = "ubuntu:${var.ssh_public_key}"
    engine-ip = google_compute_instance.engine.network_interface[0].network_ip
  }

  metadata_startup_script = file("${path.module}/startup-scripts/caller-worker.sh")

  service_account {
    scopes = ["cloud-platform"]
  }

  allow_stopping_for_update = true

  depends_on = [google_compute_instance.engine]
}
