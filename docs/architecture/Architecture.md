# FedGrantHub Cloud Architecture

An editable draw.io version of this diagram is available at [Architecture.drawio](Architecture.drawio) — open with [diagrams.net](https://app.diagrams.net) or the VS Code Draw.io extension.



**Account:** `iq-dev` (015524245475) | **Region:** `us-east-2`

```mermaid
flowchart TD
    subgraph Internet["Internet"]
        User(["👤 Developer\nmike.kosior@sunrise-beverage.com"])
        Okta["Okta\nSAML IdP"]
    end

    subgraph DNS["Public DNS & TLS"]
        R53Parent["Route53\nfedgranthub.cloud"]
        R53Child["Route53\niq.fedgranthub.cloud"]
        ACM["ACM Certificate\n*.iq.fedgranthub.cloud"]
        R53Parent -->|"NS delegation"| R53Child
        R53Child -->|"DNS validation"| ACM
    end

    subgraph State["Terraform Remote State"]
        S3["S3 Bucket\nfedgranthub-terraform-state-015524245475"]
        DDB["DynamoDB\nterraform-locks"]
    end

    subgraph VPC["VPC — 10.0.0.0/16"]
        subgraph Public["Public Subnet — 10.0.101.0/24"]
            IGW["Internet Gateway"]
            NAT["NAT Gateway"]
        end

        subgraph Private["Private Subnet — 10.0.1.0/24"]
            VPNEndpoint["EC2 Client VPN Endpoint\nClient CIDR: 10.250.0.0/22\nAuth: SAML / Okta"]
            HelloApp["EC2 t3.micro\nnginx — Hello World\n10.0.1.x"]
            SG["Security Group\nIngress: TCP 80 0.0.0.0/0\nEgress: All"]
            SSM["SSM Agent\nAmazonSSMManagedInstanceCore"]
            HelloApp --- SG
            HelloApp --- SSM
        end

        VPNEndpoint -->|"routes traffic"| Private
        Private -->|"0.0.0.0/0"| NAT
        NAT -->|"0.0.0.0/0"| IGW
    end

    subgraph TGW["Transit Gateway"]
        TGWHub["Transit Gateway\nMulti-VPC Hub"]
        RemoteVPC["Remote VPC\n10.1.0.0/16\n(prod / staging)"]
        TGWHub <-->|"future attachment"| RemoteVPC
    end

    %% User flows
    User -->|"1 - aws sso login"| Okta
    User -->|"2 - connect AWS VPN Client"| Okta
    Okta -->|"3 - SAML assertion"| VPNEndpoint
    User <-->|"4 - VPN tunnel\n10.250.0.34 → 10.0.1.x"| VPNEndpoint
    User -->|"5 - http://10.0.1.x"| HelloApp

    %% VPN routes
    VPNEndpoint -->|"allow-tgw 10.1.0.0/16"| TGWHub
    VPNEndpoint -->|"allow-internet 0.0.0.0/0"| IGW

    %% Internet access for instances
    IGW <--> Internet

    %% Terraform state
    State -.->|"remote state backend"| VPC
```

## Module Deployment Order

```mermaid
flowchart LR
    Bootstrap["1\nBootstrap\nS3 + DynamoDB"]
    VPC["2\nVPC\n10.0.0.0/16"]
    SG["3\nSecurity Groups"]
    TGW["4\nTransit Gateway"]
    VPN["5\nClient VPN"]
    DNS["6\nPublic DNS\niq.fedgranthub.cloud"]
    App["7\nHello App\nEC2 nginx"]

    Bootstrap --> VPC
    VPC --> SG
    SG --> VPN
    TGW --> VPN
    VPC --> App
    SG --> App
    DNS
```

## Network Summary

| Component | CIDR / Value |
|---|---|
| VPC | `10.0.0.0/16` |
| Public subnet | `10.0.101.0/24` |
| Private subnet | `10.0.1.0/24` |
| VPN client pool | `10.250.0.0/22` |
| Remote VPC (via TGW) | `10.1.0.0/16` |
| VPC DNS resolver | `10.0.0.2` |
| Public domain | `iq.fedgranthub.cloud` |

## Key Design Decisions

- **Single NAT gateway** — cost-optimised for dev; replace with per-AZ NAT for production
- **Private subnets tagged for EKS** — `kubernetes.io/role/internal-elb` ready for future EKS deployment
- **Split-tunnel disabled** on VPN — all client traffic routes through AWS
- **Federated auth (SAML/Okta)** — no VPN certificates distributed to users
- **SSM on EC2** — no SSH keys or bastion host needed; use Session Manager for shell access
