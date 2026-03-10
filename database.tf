# ──────────────────────────────────────────────────────────────
# database.tf
# Project: TJIP-Technical-Challenge
# Author:  Jorge Moreno Ozores
# ──────────────────────────────────────────────────────────────

# ──────────────────────────────────────────────────────────────
# Tier 3 · Data — Azure SQL Server + Database
# ──────────────────────────────────────────────────────────────
# Access is restricted to the data subnet via a VNet rule.
# public_network_access_enabled must be true for VNet rules to
# work — the rule itself is what limits which traffic is allowed.
#
# storage_account_type is set to Local because geo-redundant
# storage is not available in all regions on dev subscriptions.
#
# In production you would swap the VNet rule for a Private
# Endpoint, use Azure AD auth instead of SQL auth, and store
# credentials in Key Vault.  Kept simple here for the demo.
# ──────────────────────────────────────────────────────────────

resource "azurerm_mssql_server" "main" {
  name                         = "sql-${var.project_name}-${var.environment}"
  resource_group_name          = azurerm_resource_group.main.name
  location                     = azurerm_resource_group.main.location
  version                      = "12.0"
  administrator_login          = var.sql_admin_username
  administrator_login_password = var.sql_admin_password

  # Must be true so the VNet rule below can be applied.
  # The VNet rule restricts access to the data subnet only.
  public_network_access_enabled = true

  tags = local.common_tags
}

resource "azurerm_mssql_database" "main" {
  name      = "sqldb-${var.project_name}-${var.environment}"
  server_id = azurerm_mssql_server.main.id
  sku_name  = "Basic"

  # Geo-redundant storage is not available in all regions on dev
  # subscriptions — local redundancy is sufficient for this demo.
  storage_account_type = "Local"

  tags = local.common_tags
}

# Allow connections only from the data subnet
resource "azurerm_mssql_virtual_network_rule" "allow_data_subnet" {
  name      = "allow-data-subnet"
  server_id = azurerm_mssql_server.main.id
  subnet_id = azurerm_subnet.data.id
}
