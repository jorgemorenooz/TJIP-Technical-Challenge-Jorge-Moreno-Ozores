# ──────────────────────────────────────────────────────────────
# web.tf
# Project: TJIP-Technical-Challenge
# Author: Jorge Moreno Ozores
# ──────────────────────────────────────────────────────────────

# ──────────────────────────────────────────────────────────────
# Tier 1 · Presentation — App Service (Frontend)
# ──────────────────────────────────────────────────────────────
# Serves a static HTML page deployed via zip push.
# Using Python 3.12 runtime as the host — App Service on Linux
# can serve static files through it without any app code.
#
# VNet integration routes outbound traffic through snet-web
# so NSG rules apply when it communicates with the AKS API tier.
# ──────────────────────────────────────────────────────────────

resource "azurerm_service_plan" "web" {
  name                = "plan-web-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  os_type             = "Linux"
  sku_name            = var.app_service_sku

  tags = local.common_tags
}

resource "azurerm_linux_web_app" "web" {
  name                = "app-web-${var.project_name}-${var.environment}"
  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  service_plan_id     = azurerm_service_plan.web.id

  site_config {
    always_on = false

    application_stack {
      python_version = "3.12"
    }
  }

  app_settings = {
    # Points the frontend to the AKS-hosted API
    "API_BASE_URL" = "https://${azurerm_kubernetes_cluster.main.fqdn}"
    # Serve index.html as the default document
    "SCM_DO_BUILD_DURING_DEPLOYMENT" = "false"
  }

  tags = local.common_tags
}

# VNet integration for outbound traffic
resource "azurerm_app_service_virtual_network_swift_connection" "web" {
  app_service_id = azurerm_linux_web_app.web.id
  subnet_id      = azurerm_subnet.web.id
}
