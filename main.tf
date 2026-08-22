locals {
  name                = trimspace(var.name)
  zone_name           = trimspace(var.zone_name)
  resource_group_name = trimspace(var.resource_group_name)
  records             = toset([for r in var.records : trimspace(r)])

  record_count = length(local.records)
  is_apex      = local.name == "@"

  # The FQDN this record will answer for, reconstructed from the inputs. The provider also computes
  # one, but only after apply - this is the plan-time equivalent, useful in a check block.
  expected_fqdn = local.is_apex ? format("%s.", local.zone_name) : format("%s.%s.", local.name, local.zone_name)

  resolves_to_a_single_name = local.record_count == 1
  ttl_is_one                = var.ttl == 1

  # A reverse zone is what makes a PTR record answer a reverse lookup. Both suffixes are checkable.
  zone_lower                  = lower(local.zone_name)
  is_in_an_ipv4_reverse_zone  = endswith(local.zone_lower, ".in-addr.arpa") || local.zone_lower == "in-addr.arpa"
  is_in_an_ipv6_reverse_zone  = endswith(local.zone_lower, ".ip6.arpa") || local.zone_lower == "ip6.arpa"
  is_in_a_reverse_lookup_zone = local.is_in_an_ipv4_reverse_zone || local.is_in_an_ipv6_reverse_zone

  # For an IPv4 reverse zone the record's full name is the address, octet-reversed. Reconstructing the
  # address it answers for is the one derivation that turns this record back into something readable.
  zone_octets = local.is_in_an_ipv4_reverse_zone ? [
    for o in split(".", trimsuffix(local.zone_lower, ".in-addr.arpa")) : o if length(o) > 0
  ] : []
  name_octets = local.is_in_an_ipv4_reverse_zone && !local.is_apex ? [
    for o in split(".", local.name) : o if length(o) > 0
  ] : []

  # BOTH halves are least-significant-first, because the whole reverse name is reversed - a zone of
  # "0.20.10.in-addr.arpa" is the 10.20.0.0/24 block, not 0.20.10.0/24. So the full address is the
  # name's octets followed by the zone's, and the concatenation is reversed once at the end.
  candidate_octets = reverse(concat(local.name_octets, local.zone_octets))

  address_is_reconstructable = (
    local.is_in_an_ipv4_reverse_zone &&
    length(local.candidate_octets) == 4 &&
    alltrue([for o in local.candidate_octets : can(regex("^(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])$", o))])
  )
  reverse_lookup_address = local.address_is_reconstructable ? join(".", local.candidate_octets) : null
}

resource "azurerm_private_dns_ptr_record" "this" {
  name                = local.name
  zone_name           = local.zone_name
  resource_group_name = local.resource_group_name
  records             = local.records
  ttl                 = var.ttl

  tags = var.tags

  dynamic "timeouts" {
    for_each = var.timeouts == null ? [] : [var.timeouts]
    content {
      create = try(timeouts.value.create, null)
      read   = try(timeouts.value.read, null)
      update = try(timeouts.value.update, null)
      delete = try(timeouts.value.delete, null)
    }
  }
}
