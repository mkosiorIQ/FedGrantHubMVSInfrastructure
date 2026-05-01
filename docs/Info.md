# Question
What is the route taken from 10.0.1.199 to the hello-app

10.0.1.199 is the hello-app
it's the private IP of the EC2 instance itself.
The route to it from your developer machine goes:

Developer PC
  │  AWS VPN Client (TAP adapter) gets a VPN pool IP, e.g. 10.250.0.34
  │  UDP 443 over the public internet
  ▼
EC2 Client VPN Endpoint          (lives in Private Subnet 10.0.1.0/24)
  │  VPN route: 10.0.0.0/16 → associate to VPC
  │  AWS routes packet within the subnet
  ▼
EC2 hello-app — 10.0.1.199       (Private Subnet 10.0.1.0/24)
  │  Security Group: ingress TCP 80 0.0.0.0/0 → allowed
  ▼
nginx — responds "Hello World"

Key points:
- The VPN endpoint and the hello-app are in the same subnet (10.0.1.0/24),
  so there is no router hop between them —
  the VPN endpoint injects the packet directly into the subnet.
- The security group is the only gate;
  it allows TCP 80 from any source, including the VPN client pool (10.250.0.x).
- Return traffic goes directly back through the VPN tunnel —
  no NAT involved, because the VPN endpoint
  does the encapsulation/decapsulation in both directions.
- The NAT Gateway is not in this path —
  it only handles outbound internet traffic
  originating from instances inside the VPC
  (e.g., the hello-app downloading packages).
