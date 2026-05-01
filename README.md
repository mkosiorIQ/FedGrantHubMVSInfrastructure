# Overview
This repository serves as the foundational Infrastructure-as-Code (IaC) layer
for the FedGrantHub application. Leveraging a modern stack of Terraform,
Terragrunt, and Amazon EKS, it facilitates a GitOps-driven deployment workflow
via ArgoCD. The architecture follows a robust multi-account,
multi-region strategy, strictly adhering to AWS and Gruntwork best practices
for scalability and governance.

This repository is roughly based on [the terragrunt example repo]
(https://github.com/gruntwork-io/terragrunt-infrastructure-live-stacks-example)
for separation by account and region.


## Prerequisites — Install Tools
### Windows
```powershell
# Required tooling
winget install Hashicorp.Terraform Gruntwork.Terragrunt Amazon.AWSCLI getsops.sops

# Verify versions
terraform version
terragrunt --version
aws --version
```

Manual Installation
If you prefer not to use a package manager,
you must download the .exe files manually:
1. Terraform:
    Download from the Terraform Downloads page
    and add the folder to your System PATH.
2. AWS CLI:
   Download the MSI installer.
3. Terragrunt/SOPS:
    Download the Windows binaries from their respective GitHub Releases pages
    (Terragrunt / SOPS) and place them in a folder included in your PATH.

### Linux
```bash
# Required tooling
brew install terraform terragrunt awscli sops

# Verify versions
terraform version
terragrunt --version
aws --version
```


Step A: Authentication
Before running commands, ensure your terminal is authenticated to the iq-dev account:
Ensure you have a file at C:\Users<YourUsername>.aws\credentials
  or the path set
  $env:AWS_SHARED_CREDENTIALS_FILE="C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\.aws\credentials"

1. Setup credentials
```
[iq-dev]
aws_access_key_id = ACCESS_KEY
aws_secret_access_key = SECRET_ACCESS_KEY
```

2. Setup Config
```
[profile iq-dev]
region = us-east-2
output = json
```

aws s3 ls --profile iq-dev


## Bootstrap
Create this structure in your terminal:
- mkdir -p live/iq-dev/us-east-2/core
- live/root.hcl
- live/iq-dev/account.hcl
    To get 12 digit account
    aws sts get-caller-identity --query Account --output text --profile iq-dev
- live/iq-dev/us-east-2/region.hcl

Before anything you need bootstrap to store state
- live/iq-dev/us-east-2/core/bootstrap/terragrunt.hcl
  live/iq-dev/us-east-2/core/bootstrap/create-terraform-state-bucket.tf
  cd live/iq-dev/us-east-2/core/bootstrap/
  terragrunt init
  terragrunt apply

## Network
Before you can have EKS, you need a Network.
We will use the Official AWS VPC Module for simplicity.
- live/iq-dev/us-east-2/core/vpc/terragrunt.hcl
  cd ../vpc
  terragrunt init
  terragrunt apply

  Verify
    - terragrunt output
        What you want to see:
        vpc_id: A string starting with vpc-xxxx
        private_subnets: A list of at least three subnet IDs
        public_subnets: A list of at least three subnet IDs.

- live/iq-dev/us-east-2/core/vpc/securtiy-groups/terragrunt.hcl
  Once the network is defined, this module creates security groups inside that VPC
  essentially firewall rules that control what traffic is allowed in/out of AWS resources.

  It depends on the network module and pulls two outputs from it: the VPC ID (to place the groups in the right network) and the private subnet CIDR blocks (to scope ingress rules).

  It creates two security groups:

  allow-postgres — opens port 5432 (PostgreSQL), but only for traffic originating from the private subnets. So only resources inside the private subnets can reach a database, not the public internet.
  allow-efs — opens port 2049 (NFS/EFS), again restricted to the private subnets. This lets EC2 instances or containers mount EFS filesystems.

  These groups are then referenced by other modules (RDS, EFS, etc.) to attach the correct firewall rules to those resources.

  cd securtiy-groups
  terragrunt init
  terragrunt apply

- live/iq-dev/us-east-2/core/transit-gateway
  For this VPC can you add transite-gateway/main.tf
  that will Once a VPC/network has been defined,
  this creates an AWS Transit Gateway (TGW) — a central hub router
  that lets multiple VPCs (and on-premises networks)
  connect to each other through a single point rather
  than needing individual VPC peering connections between each pair.
  cd ../../transit-gateway
  terragrunt init
  terragrunt apply

- live\iq-dev\us-east-2\core\dns-private
  (Depends on VPC)
    Private DNS (Route53 private zone)
      - Used for internal service names inside the VPC.
      - VPN does depend on private DNS, because the VPN endpoint pushes DNS servers to clients.
   Currently not implemented

- live/iq-dev/us-east-2/core/vpn
  Once the network and transit gateway are defined,
  this sets up an AWS Client VPN — an endpoint that lets users
  (developers, admins) connect securely into the private VPC from their laptops.
  Key things it configures:
    - Authentication — uses SAML federated auth (SSO),
      with the metadata coming from vpn/secrets/saml-metadata.xml
      which is encrypted at rest via SOPS.
    - Client IP range — connected VPN clients get assigned IPs
     from 10.250.0.0/22, which doesn't overlap with any VPC CIDRs.
  What VPN clients can reach — three authorization rules are created:
    - allow-vpc — access to the main VPC (10.0.0.0/16)
    - allow-internet — full internet access through the VPN (split tunnel is off)
    - allow-tgw-* — access to 10.1.0.0/16 (a separate VPC reachable via the Transit Gateway, e.g. a prod or staging VPC)
    - Routes — internet and TGW routes are added per private subnet
      to avoid the intermittent access issue AWS documents
      (if a client lands on a subnet with no route, it loses internet access).
  cd ../vpn
  terragrunt init
  terragrunt apply

- live\iq-dev\us-east-2\core\dns-public
  This applies the DNS module, which does three things for the domain iq.fedgranthub.cloud:
    1. Creates a Route53 hosted zone (main.tf:1-3) —
       the authoritative DNS zone for iq.fedgranthub.cloud.
       Any DNS records for subdomains (e.g. api.iq.fedgranthub.cloud) will live here.

    2. Requests a wildcard TLS certificate (main.tf:5-13)
       via AWS Certificate Manager (ACM) —
       covers both *.iq.fedgranthub.cloud and the apex domain itself, using DNS validation.

    3. Auto-validates the certificate (main.tf:15-36) —
       writes the DNS challenge records ACM requires into the Route53 zone,
       then waits for ACM to confirm the certificate is valid.
       This is fully automated — no manual DNS changes needed.

    "iq.fedgranthub.cloud"
  cd ../dns-public
  terragrunt init
  terragrunt apply

- live\iq-dev\us-east-2\core\iam\pod-identity-roles
  In this project, IAM (Identity and Access Management) refers to AWS IAM —
  the access control system that governs what AWS resources
  can be accessed and by whom. Here's how it's used:

   Key IAM Patterns in This Project
   1. EKS Pod Identity (the primary pattern)
      Kubernetes pods authenticate to AWS services without
      long-lived credentials. A service account is bound to
      an IAM role, and the pod uses it automatically.
      Defined in catalog/modules/terraform-eks-pod-identity/.
   2. IAM Roles for Services
      - AWS Load Balancer Controller — role with permissions
        to manage ALBs/NLBs (terraform-helm-aws-lbc/)
      - ArgoCD — cross-cluster access role (terraform-eks-argocd-access/)
      - GitHub Actions — assumes roles via OIDC
        so no static AWS credentials are stored in GitHub
   3. Secret Access Control
      IAM policies restrict which roles can read secrets
      from AWS Secrets Manager —
      used for database credentials and Cognito pool configs.
   4. Centralized Role Management
      Pod identity roles are defined once in
      core/iam/pod-identity-roles/ and shared across dev/test environments.

- live\iq-dev\us-east-2\core\ecr
  This project deploys all ECR (Elastic Container Registry)
  infrastructure under the ecr/ directory.
  That translates to creating two AWS container image registries.
  | Repository | Purpose |
  |----------------|-------------|
  | **fedgranthubcloud/web** | Stores Docker images for the frontend |

  A few notable things about how the repos are configured:

    - KMS encryption — images at rest are encrypted with a KMS key
    - Immutable tags — once you push an image with a tag (e.g. v1.2.3),
      you can't overwrite it — prevents accidental or malicious tag stomping.
      Tags matching cache* are excluded from this rule so Docker
      layer caching still works.
    - No access ARNs by default — access is locked down;
      only explicitly granted roles (like GitHub Actions via OIDC) can push images


- live\iq-dev\us-east-2\core\iam\github-oidc
  GitHub OIDC is a passwordless authentication bridge
  between GitHub Actions and AWS. It's split across two stacks —
  github-oidc sets up the trust, github-iam defines what that trust can do.
    - github-oidc/ — tells AWS to trust GitHub as an identity provider.
      AWS will accept tokens issued by https://token.actions.githubusercontent.com
      (GitHub's token service) as valid proof of identity.
      This is a one-time setup per AWS account.
    - github-iam/ — creates the GitHubECRPushRole IAM role
      that a GitHub Actions workflow can assume. It's restricted to:
        * Only the mkosiorIQ/fedgranthub-application (via oidc_wildcard_subjects)
        * Only ECR push operations (upload layers, put image, get auth token)

  The flow at CI time is:
    GitHub Actions job runs
    → GitHub issues a short-lived OIDC token (proves "I am mkosiorIQ/fedgranthub-application")
    → AWS verifies the token against the trusted OIDC provider
    → AWS hands back temporary credentials for GitHubECRPushRole
    → Job uses those credentials to docker push to fedgranthubcloud/web ECR

  The key benefit: no AWS credentials stored in GitHub Secrets.
  There's nothing to rotate, leak, or accidentally commit.
  The token is only valid for the duration of that one job run.


- live\iq-dev\us-east-2\core\iam\github-iam
  So github-oidc establishes the trust with GitHub,
  and github-iam is where you define the actual permissions that trust unlocks.
  They're separate because the OIDC provider is account-wide (created once),
  while IAM roles can be added/changed without touching the provider.




# Install instuctions:
1. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure
   $env:AWS_SHARED_CREDENTIALS_FILE="C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\.aws\credentials"
   $env:AWS_PROFILE="iq-dev"

2. cd .\live\iq-dev\us-east-2\core\bootstrap
   terragrunt init
   terragrunt apply

   terragrunt destroy -> To undo it

3. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\vpc
   terragrunt init
   terragrunt apply

   terragrunt destroy -> To undo it

4. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\vpc\security-groups
   terragrunt init
   terragrunt apply

   terragrunt destroy -> To undo it

5. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\transit-gateway
   terragrunt init
   terragrunt apply

   terragrunt destroy -> To undo it

6. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\dns-private
    Currently not implemented

7. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\vpn
  terragrunt init
  terragrunt apply

  Note: may need to run in admin powershell
        because of a computer aws timeshift?
  # In elevated PowerShell
>> w32tm /config /manualpeerlist:"time.windows.com" /syncfromflags:manual /reliable:YES /update
>> w32tm /resync /force
>>

  terragrunt destroy -> To undo it

8. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\dns-public
  terragrunt init
  terragrunt apply

  terragrunt destroy -> To undo it

9. C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\iam\pod-identity-roles
  terragrunt init
  terragrunt apply

  terragrunt destroy -> To undo it

10. C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\ecr
  terragrunt init
  terragrunt apply

  terragrunt destroy -> To undo it

11. C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\github-oidc
  terragrunt init
  terragrunt apply

  terragrunt destroy -> To undo it

12. C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core\github-iam
  terragrunt init
  terragrunt apply

  terragrunt destroy -> To undo it


13. cd C:\Projects\Bench\DevOps\FedGrantHubMVSInfrastructure\live\iq-dev\us-east-2\core
  cd bootstrap
    terragrunt init
    terragrunt apply
  cd ..
  terragrunt run --all init      # To init all modules (Terragrunt v0.50+ syntax)
  terragrunt run --all plan
  terragrunt run --all apply     # To apply all modules
    or
  terragrunt run-all apply --terragrunt-working-dir vpc
  terragrunt run-all apply --terragrunt-working-dir vpc/security-groups
  terragrunt run-all apply --terragrunt-working-dir transit-gateway
  terragrunt run-all apply --terragrunt-working-dir vpn
  terragrunt run-all apply --terragrunt-working-dir dns-public
  terragrunt run-all apply --terragrunt-working-dir iam/pod-identity-roles
  terragrunt run-all apply --terragrunt-working-dir ecr
  terragrunt run-all apply --terragrunt-working-dir github-oidc
  terragrunt run-all apply --terragrunt-working-dir github-iam

  terragrunt run --all destroy   # To destroy all modules

  to cleanup the .terragrunt-cache
Get-ChildItem -Recurse -Directory -Filter ".terragrunt-cache" -ErrorAction SilentlyContinue |
  ForEach-Object {
      Write-Host "Deleting $($_.FullName)"
      Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
  }




## Testing
A simple application has been added in live/iq-dev/us-east-2/core/hello-app:

It launches an EC2 instance in your VPC, in a private subnet, with a security group.
The instance runs nginx and serves "Hello World" at its root endpoint.
The public IP is output as public_ip.
You can deploy it with terragrunt apply in the hello-app directory.
Once deployed, you can ping the instance or use
Invoke-WebRequest in PowerShell:
    Invoke-WebRequest http://<public_ip>
        You should see "Hello World" in the response.




# Defintions:
A DevOps Engineer bridges software development and IT operations
to accelerate delivery speed and improve system reliability.
They automate deployment pipelines (CI/CD), manage cloud infrastructure
(AWS, Azure, GCP) using Infrastructure as Code (IaC),
monitor system performance, and enforce security protocols
to streamline the software development lifecycle.
