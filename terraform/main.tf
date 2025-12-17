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
  name                = "gke-cluster"
  location            = "${var.region}-a"
  initial_node_count  = 2
  deletion_protection = false
  node_config {
    machine_type = "e2-small"
  }

  depends_on = [google_project_service.container]
}

# Enable Cloud SQL API
resource "google_project_service" "sqladmin" {
  service            = "sqladmin.googleapis.com"
  disable_on_destroy = false
}

# Cloud SQL Instance
resource "google_sql_database_instance" "postgres" {
  name             = "gke-postgres-instance"
  database_version = "POSTGRES_15"
  region           = var.region

  settings {
    tier = "db-f1-micro"

    ip_configuration {
      ipv4_enabled = true # Public IP
      authorized_networks {
        name  = "allow-all"
        value = "0.0.0.0/0" # Allow from anywhere (for learning only!)
      }
    }
  }

  deletion_protection = false

  depends_on = [google_project_service.sqladmin]
}

# Database
resource "google_sql_database" "database" {
  name     = "app_db"
  instance = google_sql_database_instance.postgres.name
}

# User
resource "google_sql_user" "user" {
  name     = "app_user"
  instance = google_sql_database_instance.postgres.name
  password = "changeme123" # Use a variable in real scenarios
}