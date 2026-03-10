# TJIP's Technical Challenge - Jorge Moreno Ozores

As explained in the mail received, I am building a Terraform project that defines the infrastructure for a 3-tier web application on Microsoft Azure, using a Hub-and-Spoke network topology with AKS as the application tier. A custom HTML frontend is deployed via ZIP deploy to App Service.

---

## The architecture and design decisions

### Schema (made using [https://app.diagrams.net/](https://app.diagrams.net/))

![Architecture Diagram](architecture-diagram.jpg)

> **Note on diagram accuracy:** The diagram was created at the start of the project and reflects the original design intent. Two details differ from the final deployed configuration: the Tier 1 service is shown generically but runs on a **Python 3.12** runtime serving a static `index.html` via ZIP deploy (not a container image); and the AKS node pool is deployed across **availability zones 2 and 3 only** (zone 1 is excluded due to a subscription-level restriction in Spain Central). All other elements, network topology, subnets, NSGs, and peering, match the actual Terraform code exactly.

### How users connect
Everything starts with the end user. A person (for example a bank customer checking their account) opens a browser and hits the App Service frontend over HTTPS. The frontend does not hold any business logic, it just renders the UI and forwards requests to the AKS cluster, which runs the backend API. The API processes the request, queries the Azure SQL database for data, and sends the response back through the same chain.
All three tiers live inside the Spoke VNet, this is the workload network. But sitting above it is the Hub VNet, connected via VNet Peering. The Hub does not serve user traffic directly. Instead, it is the central point for shared services that every spoke needs: the Azure Firewall (which filters and logs all outbound traffic leaving the network), VPN gateways (so engineers can connect from home), and DNS. Think of it as the building's security desk, visitors don't go there, but every floor depends on it.
In this demo the Hub subnet is provisioned and ready, but the actual Firewall resource is not deployed to save costs. In production, all outbound traffic from the Spoke would route through the Hub Firewall before reaching the internet.
Each step in the chain is isolated in its own subnet with its own NSG (Network Security Group), so traffic can only flow in one direction:

### Hub-and-Spoke network topology

I chose Hub-and-Spoke because it is the network pattern described in the TJIP Cloud Engineer role. It separates shared infrastructure from workload resources, which is the landing zone approach used in financial-sector platforms.

The **Azure Hub Virtual Network** (`10.0.0.0/16`) holds the Azure Firewall Subnet, the standard location for a central firewall, VPN gateways, and DNS. The subnet is provisioned and ready, but I did not deploy the actual Azure Firewall resource because the SKU is expensive for a demo.

The **Spoke Virtual Network** (`10.1.0.0/16`) holds the three application subnets where the workload lives.

**Virtual Network Peering** connects them bidirectionally so traffic flows between Hub and Spoke without touching the public internet. This makes it straightforward to add more spokes later (for example a staging or production spoke) without touching the Hub or existing workloads.

### Tier 1 — Presentation (App Service)

The frontend runs on Azure App Service with a **Python 3.12** runtime, serving a custom `index.html` deployed via ZIP deploy. The startup command `python -m http.server 8000 --directory /home/site/wwwroot` is configured once after deployment to serve the static file. I chose App Service because it is fully managed, supports Virtual Network integration, and keeps the presentation layer lightweight. In production, this would be replaced with the team's actual frontend build artifact via CI/CD in Azure DevOps.

### Tier 2 — Application (AKS)

The backend API runs on Azure Kubernetes Service because AKS is a core part of the TJIP tech stack. I used **Azure CNI** for networking, which assigns pod IPs directly from the AKS subnet. This means NSG rules and Virtual Network peering work natively without overlay networks. The cluster uses a **System-assigned Managed Identity** instead of a service principal, so there are no stored secrets. The node pool uses **`Standard_B2s_v2`** VMs (2 vCPU, 4 GB RAM) across availability **zones 2 and 3**, zone 1 is excluded due to a subscription-level restriction in Spain Central.

### Tier 3 — Data (Azure SQL)

Azure SQL Database provides fully managed relational storage with no patching or backups to manage. A Virtual Network service endpoint rule restricts connections to the data subnet only. `storage_account_type` is set to `Local` because geo-redundant storage is not available in all regions on dev subscriptions. In production I would use a Private Endpoint instead, which is more secure but adds complexity beyond the scope of this demo.

### Network Security Groups

Each subnet has its own NSG to enforce traffic isolation between tiers:

- **nsg-web** — allows HTTP (:80) and HTTPS (:443) from the internet.
- **nsg-aks** — allows HTTPS (:443) only from snet-web. Denies everything else.
- **nsg-data** — allows SQL (:1433) only from snet-aks. Denies everything else.

### Possible improvements

The assignment asks to keep the project focused and reasonably small. These are things I would add in a real platform but excluded on purpose:

- **Azure Firewall resource** — the subnet is ready, but the SKU is expensive for a demo.
- **Ingress controller** (NGINX or App Gateway) — needed to route traffic into AKS pods in production.
- **Azure Monitor + Grafana** — the observability stack from the job description, out of scope here.
- **Azure DevOps CI/CD pipelines** — excluded per the assignment instructions.
- **Terragrunt wrapper** — would use in production for DRY config across environments.
- **Remote state backend** — would use an Azure Storage Account with state locking.
- **Key Vault for secrets** — the SQL password would live there instead of in a Terraform variable.
- **Private Endpoints** — more secure than VNet rules, but adds complexity.
- **Pod-level network policies** — Calico or Azure NPM for intra-cluster traffic control.

---

## Assumptions I made

1. You have the **Azure CLI** installed and are authenticated (`az login`).
2. You have **Terraform >= 1.5** (or OpenTofu) installed.
3. You have an active Azure subscription with permissions to create resources.
4. The **Spain Central** region is used (`spaincentral`). This can be changed via the `location` variable.
5. This is a dev/demo environment, production would require the items listed in the section above.
6. The App Service frontend serves a custom `index.html` via ZIP deploy, keeping the demo self-contained without needing a Docker registry or container image.
7. Each tier gets its own subnet (`/24` for web and data, `/23` for AKS), which provides enough addresses for a dev environment and is easy to expand later.
8. AKS availability zones are restricted to zones 2 and 3 due to a subscription-level limitation in Spain Central.

---

## How to initialize and run the project

### Step 1 — Enter the project directory

```bash
cd terraform-3tier
```

### Step 2 — Review your variable file

A `terraform.tfvars` file is included with sensible defaults for this demo. Open it and set at minimum a strong value for `sql_admin_password` before applying.

For security reasons, this file was not commited as it contains credentials, please find uploaded terraform.tfvars.example instead.

### Step 3 — terraform init

```bash
terraform init
```

This downloads the AzureRM provider plugin and prepares the working directory. You should see:

```
Terraform has been successfully initialized!
```

### Step 4 — terraform plan

```bash
terraform plan
```

Terraform will show approximately 20 resources it intends to create. Review the output to confirm everything looks correct. **No resources are created at this step**, it is a dry run only.

The plan will include: 1 resource group, 2 VNets (hub + spoke), 4 subnets, 2 VNet peerings, 3 NSGs with their subnet associations, 1 App Service Plan, 1 App Service, 1 AKS cluster, 1 SQL Server, 1 SQL Database, and 1 SQL VNet rule.

### Step 5 — Apply (optional, creates real Azure resources and costs money)

```bash
terraform apply -auto-approve
```

After a few minutes the outputs will display the web app URL, AKS cluster name, and SQL Server FQDN.

### Step 5b — Deploy your frontend

Once the infrastructure is up, deploy your `index.html` via ZIP deploy:

```bash
# 1. Deploy the ZIP
az webapp deploy \
  --resource-group rg-threetier-dev \
  --name app-web-threetier-dev \
  --src-path index.zip \
  --type zip

# 2. Set the startup command so App Service serves the static file
az webapp config set \
  --resource-group rg-threetier-dev \
  --name app-web-threetier-dev \
  --startup-file "python -m http.server 8000 --directory /home/site/wwwroot"

# 3. Restart to apply the new startup command
az webapp restart \
  --resource-group rg-threetier-dev \
  --name app-web-threetier-dev
```

Your page will be live at the URL shown in the `terraform apply` output. To update the frontend later, just re-zip your `index.html` and re-run the deploy command — the startup command and restart are only needed once.

To connect to the AKS cluster after apply:

```bash
az aks get-credentials \
  --resource-group rg-threetier-dev \
  --name aks-threetier-dev

kubectl get nodes
```

### Step 6 — Tear down

```bash
terraform destroy
```

This removes all created resources. Type `yes` when prompted.
