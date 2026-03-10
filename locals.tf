# ──────────────────────────────────────────────────────────────
# locals.tf
# Project: TJIP-Technical-Challenge
# Author: Jorge Moreno Ozores
# ──────────────────────────────────────────────────────────────

# ──────────────────────────────────────────────────────────────
# Local Values — naming helpers and shared tags
# ──────────────────────────────────────────────────────────────

locals {
  common_tags = {
    Project     = var.project_name
    Environment = var.environment
    ManagedBy   = "terraform"
  }
}