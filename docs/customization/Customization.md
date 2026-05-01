# Adapting This Infrastructure for a New Project

This guide walks through every change needed to take this repository and deploy it for a new project under a different AWS account, domain, and identity provider.

---

## Prerequisites

### 1. AWS Account

- Create a new AWS account (or use an existing one)
- Note the **12-digit Account ID** — you will need it in several places
- Enable **AWS Cost Explorer** and set a billing alert to avoid surprise charges
- Ensure the account has the following service quotas available:
  - VPC (default: 5 per region — 1 needed)
  - EC2 Client VPN Endpoints (default: 5 per region — 1 needed)
  - NAT Gateways (default: 5 per region — 1 needed)

### 2. AWS IAM Identity Center (SSO)

AWS SSO is used for both CLI access (Terragrunt/Terraform) and VPN authentication (SAML).

**Set up IAM Identity Center:**
1. In the AWS Console, go to **IAM Identity Center** → **Enable**
2. Choose your identity source:
   - **Built-in identity store** — simple, manage users directly in AWS
   - **External IdP (Okta, Azure AD, etc.)** — required if your org already uses one
3. Create a **Permission Set** (e.g. `AdministratorAccess`) and assign it to your user
4. Note the **SSO Start URL** (e.g. `https://d-xxxxxxxxxx.awsapps.com/start/`) and **SSO Region**

**Add a CLI profile** in `~/.aws/config`:
```ini
[profile my-project-dev]
sso_session = my-project
sso_account_id = <YOUR_ACCOUNT_ID>
sso_role_name = AdministratorAccess
region = us-east-2
output = json

[sso-session my-project]
sso_start_url = https://d-xxxxxxxxxx.awsapps.com/start/
sso_region = us-east-1
sso_registration_scopes = sso:account:access
```

Log in and verify:
```bash
aws sso login --profile my-project-dev
aws sts get-caller-identity --profile my-project-dev
```

### 3. Registered Domain

A publicly registered domain is required for:
- **ACM certificate validation** (DNS-based) — needed before HTTPS works
- **VPN DNS resolution** — users reach internal services by name

**Steps:**
1. Register a domain via **AWS Route53 Domains**, Namecheap, GoDaddy, or any registrar
2. If registered outside Route53, you will need to update the nameservers manually (see [DNS Setup](#4-dns--acm-certificate) below)
3. Note the domain name — e.g. `myproject.io`

> **Important:** ACM certificate DNS validation can take 5–30 minutes after nameservers are correctly delegated. Plan for this before your first `terragrunt apply` on `dns-public`.

### 4. VPN Identity Provider (for Client VPN)

The Client VPN uses SAML federated authentication. You need an IdP application configured before deploying the VPN module.

**Option A — Okta:**
1. In Okta Admin Console, create a new **SAML 2.0 application**
2. Set the following SAML settings exactly:

   | Field | Value |
   |---|---|
   | Single sign-on URL (ACS) | `http://127.0.0.1:35001` |
   | Audience URI (SP Entity ID) | `urn:amazon:webservices:clientvpn` |
   | Name ID format | `EmailAddress` |
   | Name ID | `user.email` |

3. Download the **IdP metadata XML** from the app's Sign On tab
4. Save it to `live/<env>/<region>/core/vpn/secrets/saml-metadata.xml`
5. Assign all users who need VPN access to this application in Okta

**Option B — Azure AD / Microsoft Entra:**
Follow the same pattern — create an Enterprise Application with the same ACS URL and Entity ID above, then export the Federation Metadata XML.

### 5. Required Local Tools

| Tool | Version | Install |
|---|---|---|
| Terraform | >= 1.0 | https://developer.hashicorp.com/terraform/install |
| Terragrunt | >= 0.45 | https://terragrunt.gruntwork.io/docs/getting-started/install/ |
| AWS CLI v2 | latest | https://docs.aws.amazon.com/cli/latest/userguide/install-cliv2.html |
| AWS VPN Client | latest | https://aws.amazon.com/vpn/client-vpn-download/ |
| Git | any | https://git-scm.com |

**Windows only:** Enable Git long path support (required for deep terragrunt cache paths):
```powershell
# Run as Administrator
git config --system core.longpaths true
New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem" `
  -Name "LongPathsEnabled" -Value 1 -PropertyType DWORD -Force
```

**Windows only:** Ensure your system clock is synced to NTP before deploying — ACM rejects certificates with a future `not_before` timestamp if the clock is ahead:
```powershell
# Run as Administrator
w32tm /config /manualpeerlist:"time.windows.com" /syncfromflags:manual /reliable:YES /update
w32tm /resync /force
```

---

## Configuration Changes

### Step 1 — Fork / Copy the Repository

```bash
git clone <this-repo> my-project-infra
cd my-project-infra
```

### Step 2 — Update Account Configuration

Edit [live/iq-dev/account.hcl](../../live/iq-dev/account.hcl) — rename the folder to match your environment name (e.g. `live/my-project-dev/`) and update the file:

```hcl
locals {
  account_name   = "my-project-dev"        # ← your environment name
  aws_account_id = "123456789012"          # ← your AWS account ID
}
```

### Step 3 — Update Region (if needed)

Edit `live/<env>/us-east-2/region.hcl` — rename the folder if using a different region:

```hcl
locals {
  aws_region = "us-east-2"    # ← change to your target region
}
```

### Step 4 — Update Remote State Backend

Edit [live/root.hcl](../../live/root.hcl) and update the S3 bucket name to be globally unique:

```hcl
remote_state {
  backend = "s3"
  config = {
    encrypt        = true
    bucket         = "my-project-terraform-state-123456789012"  # ← unique bucket name
    key            = "${path_relative_to_include()}/terraform.tfstate"
    region         = "us-east-2"
    dynamodb_table = "terraform-locks"
  }
  ...
}
```

Also update the `allowed_account_ids` in the provider block:

```hcl
generate "provider" {
  contents = <<EOF
provider "aws" {
  region              = "${local.aws_region}"
  allowed_account_ids = ["123456789012"]    # ← your account ID
}
EOF
}
```

### Step 5 — Update VPC CIDR (if needed)

Edit `live/<env>/<region>/core/vpc/terragrunt.hcl`. The default `10.0.0.0/16` works for most single-account setups. Change it only if it conflicts with your corporate network or other VPCs:

```hcl
inputs = {
  cidr = "10.0.0.0/16"    # ← update if needed
  ...
}
```

> **Note:** If you change the VPC CIDR, also update the `dns_servers` in the VPN config to match the new VPC's DNS resolver (always the VPC CIDR base + 2, e.g. `10.1.0.2` for `10.1.0.0/16`).

### Step 6 — Update VPN Configuration

Edit `live/<env>/<region>/core/vpn/terragrunt.hcl`:

```hcl
locals {
  saml_metadata = file("./secrets/saml-metadata.xml")  # ← place your IdP XML here
  tgw_cidrs     = ["10.1.0.0/16"]                      # ← CIDRs reachable via Transit Gateway
}

inputs = {
  client_cidr       = "10.250.0.0/22"    # ← VPN client IP pool (must not overlap VPC)
  organization_name = "MyProject"         # ← your org name (used in cert CN)
  name              = "client-vpn"

  dns_servers = ["10.0.0.2"]             # ← VPC base CIDR + 2
  ...
}
```

Place your SAML metadata XML at:
```
live/<env>/<region>/core/vpn/secrets/saml-metadata.xml
```

### Step 7 — Update Public DNS

Edit `live/<env>/<region>/core/dns-public/terragrunt.hcl`:

```hcl
inputs = {
  domain_name = "myproject.io"    # ← your registered domain
}
```

### Step 8 — Update the AWS CLI Profile in Terragrunt (if needed)

If your AWS CLI profile name differs, search for any hardcoded profile references. The profile is typically picked up from environment variables — ensure `AWS_PROFILE` is set or the default profile is correct before running Terragrunt.

---

## 4. DNS & ACM Certificate

After deploying `dns-public`, the Route53 hosted zone will be created with 4 nameservers. You must point your domain registrar at these before ACM can validate.

**If registered via Route53 Domains** (same account):
```bash
# Get the nameservers
aws route53 get-hosted-zone --id <ZONE_ID> \
  --query "DelegationSet.NameServers" --output text

# Update the registrar
aws route53domains update-domain-nameservers \
  --domain-name myproject.io \
  --region us-east-1 \
  --nameservers Name=ns-xxx.awsdns-xx.org Name=ns-xxx.awsdns-xx.com \
                Name=ns-xxx.awsdns-xx.net Name=ns-xxx.awsdns-xx.co.uk
```

**If registered via Route53 Domains in a different account** — use the AWS Console:
1. Route53 → Registered domains → your domain → Edit nameservers
2. Paste the 4 nameservers from above

**If registered at an external registrar** — log into your registrar's control panel and update the nameservers there.

> After updating nameservers, wait 5–15 minutes for propagation, then verify:
> ```bash
> nslookup -type=NS myproject.io 8.8.8.8
> ```

---

## 5. Deployment Order

Run these in sequence from the repo root:

```bash
# 0. Bootstrap — creates S3 state bucket and DynamoDB lock table
cd live/<env>/<region>/core/bootstrap
terragrunt apply

# 1. VPC
cd ../vpc
terragrunt apply

# 2. Security Groups
cd security-groups
terragrunt apply

# 3. Transit Gateway
cd ../../transit-gateway
terragrunt apply

# 4. Public DNS (can run in parallel with steps 1-3)
cd ../dns-public
terragrunt apply
# ↑ then update registrar nameservers before continuing

# 5. VPN
cd ../vpn
terragrunt apply

# 6. Hello App (optional — smoke test)
cd ../hello-app
terragrunt apply
```

Or deploy everything at once (Terragrunt resolves dependency order automatically):
```bash
cd live/<env>/<region>/core
terragrunt run-all apply
```

---

## 6. Connecting to the VPN

1. Export the client config:
   ```bash
   aws ec2 export-client-vpn-client-configuration \
     --client-vpn-endpoint-id <ENDPOINT_ID> \
     --output text > my-project-vpn.ovpn
   ```
2. Open **AWS VPN Client** → File → Manage Profiles → Add Profile → select the `.ovpn` file
3. Click **Connect** — a browser window will open for SAML authentication
4. Log in with your IdP credentials (Okta/Azure AD)
5. Verify connectivity:
   ```powershell
   Test-NetConnection -ComputerName 10.0.0.2 -Port 53   # VPC DNS — should succeed
   Test-NetConnection -ComputerName <instance-ip> -Port 80
   ```

---

## 7. Files to Update — Summary Checklist

| File | What to Change |
|---|---|
| `live/<env>/account.hcl` | `account_name`, `aws_account_id` |
| `live/<env>/<region>/root.hcl` | S3 bucket name, `allowed_account_ids` |
| `live/<env>/<region>/core/vpc/terragrunt.hcl` | VPC CIDR (if needed) |
| `live/<env>/<region>/core/vpn/terragrunt.hcl` | `organization_name`, `client_cidr`, `dns_servers`, `tgw_cidrs` |
| `live/<env>/<region>/core/vpn/secrets/saml-metadata.xml` | Replace with your IdP metadata |
| `live/<env>/<region>/core/dns-public/terragrunt.hcl` | `domain_name` |
| `~/.aws/config` | New SSO profile for the new account |

---

## 8. Security Reminders

- **Never commit** `secrets/saml-metadata.xml`, `.aws/`, `*.pem`, or `*.key` — all covered by `.gitignore`
- **Never commit** `.terragrunt-cache/` — generated locally, contains downloaded modules
- Use **SOPS or AWS Secrets Manager** if you need to store secrets in the repo encrypted
- Rotate the SSM/IAM role credentials periodically
- The VPN uses **split-tunnel disabled** — all client internet traffic routes through AWS while connected; adjust in `vpn/terragrunt.hcl` if needed
