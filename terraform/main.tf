terraform {
  required_version = ">= 1.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 5.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

# Enable required APIs
resource "google_project_service" "artifact_registry" {
  service            = "artifactregistry.googleapis.com"
  disable_on_destroy = false
}

resource "google_project_service" "container" {
  service            = "container.googleapis.com"
  disable_on_destroy = false
}

# Create Artifact Registry repository for Docker images
resource "google_artifact_registry_repository" "docker_repo" {
  location      = var.region
  repository_id = var.repository_id
  description   = "Docker repository for GKE deployment"
  format        = "DOCKER"

  depends_on = [google_project_service.artifact_registry]
}

# Create Container Cluster
resource "google_container_cluster" "primary" {
  name               = "gke-cluster"
  location           = "${var.region}-a"
  initial_node_count = 2
  deletion_protection = false
  node_config {
    machine_type = "e2-small"
  }

  depends_on = [google_project_service.container]
}