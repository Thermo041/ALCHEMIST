# VPC Network
resource "google_compute_network" "vpc" {
  name                    = "iii-vpc"
  auto_create_subnetworks = false
  description             = "VPC for iii distributed inference system"
}

# Private Subnet
resource "google_compute_subnetwork" "private_subnet" {
  name          = "iii-private-subnet"
  ip_cidr_range = var.subnet_cidr
  region        = var.region
  network       = google_compute_network.vpc.id
  description   = "Private subnet for iii workers and engine"
}

# Cloud Router for NAT
resource "google_compute_router" "router" {
  name    = "iii-router"
  region  = var.region
  network = google_compute_network.vpc.id
}

# Cloud NAT - allows private VMs to access internet for package downloads
resource "google_compute_router_nat" "nat" {
  name                               = "iii-nat"
  router                             = google_compute_router.router.name
  region                             = var.region
  nat_ip_allocate_option             = "AUTO_ONLY"
  source_subnetwork_ip_ranges_to_nat = "ALL_SUBNETWORKS_ALL_IP_RANGES"

  log_config {
    enable = false
    filter = "ERRORS_ONLY"
  }
}

# Firewall Rules

# Allow internal communication between VMs in the subnet
resource "google_compute_firewall" "allow_internal" {
  name    = "iii-allow-internal"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "udp"
    ports    = ["0-65535"]
  }

  allow {
    protocol = "icmp"
  }

  source_ranges = [var.subnet_cidr]
  description   = "Allow all internal communication within the subnet"
}

# Allow SSH through Identity-Aware Proxy. This keeps private VMs off the public internet.
resource "google_compute_firewall" "allow_iap_ssh" {
  name    = "iii-allow-iap-ssh"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }

  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["iii-vm"]
  description   = "Allow SSH to VMs through Google Cloud IAP only"
}

# Allow public HTTP API access only to the caller/API VM.
resource "google_compute_firewall" "allow_http_api" {
  name    = "iii-allow-http-api"
  network = google_compute_network.vpc.name

  allow {
    protocol = "tcp"
    ports    = ["3111"]
  }

  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["iii-api"]
  description   = "Allow HTTP API access on port 3111 to caller worker only"
}
