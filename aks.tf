# ──────────────────────────────────────────────────────────────
# aks.tf
# Project: TJIP-Technical-Challenge
# Author:  Jorge Moreno Ozores
# ──────────────────────────────────────────────────────────────

# ──────────────────────────────────────────────────────────────
# Tier 2 · Application — Azure Kubernetes Service (AKS)
# ──────────────────────────────────────────────────────────────
# The backend API runs on AKS because the challenge lists AKS
# as a core part of the platform.  Using Azure CNI so pods
# get IPs directly from the AKS subnet, which means NSG rules
# and VNet peering work natively without extra overlays.
#
# VM size: Standard_B2s_v2 (2 vCPU, 4 GB RAM) — the v2 series
# is available in SpainCentral on this subscription. Zone 1 is
# excluded via the zones argument due to a subscription-level
# restriction; zones 2 and 3 are available.
#
# In a production setup you would also add:
#   - An ingress controller (NGINX or Azure App Gateway)
#   - Pod-level network policies (Calico / Azure NPM)
#   - Azure Monitor + Grafana for observability
# These are out of scope for this demo.
# ──────────────────────────────────────────────────────────────

resource "azurerm_kubernetes_cluster" "main" {
  name                = "aks-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  dns_prefix          = "aks-${var.project_name}-${var.environment}"

  # ── Default node pool ───────────────────────────────────────
  default_node_pool {
    name           = "default"
    node_count     = var.aks_node_count
    vm_size        = var.aks_node_vm_size
    vnet_subnet_id = azurerm_subnet.aks.id

    # Zone 1 is restricted on this subscription in SpainCentral
    zones = ["2", "3"]

    # Temporary disk for OS — keeps costs low in dev
    os_disk_size_gb = 30
  }

  # ── Identity ────────────────────────────────────────────────
  # System-assigned managed identity avoids storing service
  # principal secrets — better for compliance (ISO27001/SOC2).
  identity {
    type = "SystemAssigned"
  }

  # ── Networking ──────────────────────────────────────────────
  # Azure CNI assigns pod IPs from the AKS subnet so traffic
  # is routable through the VNet and visible to NSGs.
  network_profile {
    network_plugin = "azure"
    service_cidr   = "172.16.0.0/16"
    dns_service_ip = "172.16.0.10"
  }

  tags = local.common_tags
}
