output "domain" {
  value = aws_route53_zone.dns.name
}

output "zone_id" {
  value = aws_route53_zone.dns.zone_id
}

output "certificate_arn" {
  value = aws_acm_certificate.zone_certificate.arn
}
