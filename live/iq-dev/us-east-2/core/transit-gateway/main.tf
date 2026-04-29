# Create the Transit Gateway
resource "aws_ec2_transit_gateway" "main" {
  description                         = "Central Transit Gateway for VPC interconnectivity"

  # Enable DNS support for the TGW
  dns_support                         = "enable"

  # Enable auto-acceptance for attachments from the same account
  auto_accept_shared_attachments       = "enable"

  # Use the default route table for associations and propagations
  default_route_table_association      = "enable"
  default_route_table_propagation      = "enable"

  tags = {
    Name = "main-tgw"
  }
}

output "ec2_transit_gateway_id" {
  value = aws_ec2_transit_gateway.main.id
}

output "association_default_route_table_id" {
  value = aws_ec2_transit_gateway.main.association_default_route_table_id
}
