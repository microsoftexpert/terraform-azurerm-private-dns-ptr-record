output "id" {
  value       = azurerm_private_dns_ptr_record.this.id
  description = "The record set's Resource ID: the zone's ID plus /PTR/<name>. Emitted first. Note the record TYPE is a path segment, which is why an RBAC assignment can be scoped to one record type or even one record set."
}

output "name" {
  value       = local.name
  description = "The record's label within the zone, trimmed. Force-new. Lower-case, enforced by both this module and the provider. In a reverse zone this is the address backwards - \"4.0.20\" for 10.20.0.4 in \"10.in-addr.arpa\"."
}

output "zone_name" {
  value       = local.zone_name
  description = "The private DNS zone holding this record, by NAME. Force-new. A name rather than a Resource ID on this provider line - see the_provider_documentation_describes_the_next_major_version."
}

output "resource_group_name" {
  value       = local.resource_group_name
  description = "The resource group holding the zone, trimmed but not case-altered. Force-new."
}

output "fqdn" {
  value       = azurerm_private_dns_ptr_record.this.fqdn
  description = "The fully qualified name Azure computed for this record. Available only after apply; use expected_fqdn for the plan-time equivalent."
}

output "expected_fqdn" {
  value       = local.expected_fqdn
  description = "The FQDN a reverse lookup queries, reconstructed from name and zone_name at PLAN time, with the trailing dot Azure uses. Emitted because the provider's own fqdn is computed and therefore unknown until apply, which makes it useless in a check block on a first run."
}

output "records" {
  value       = local.records
  description = "The hostnames this address resolves back to, trimmed. A PTR record's payload is a hostname - the address is the record's NAME, which is the inversion this record type invites."
}

output "record_count" {
  value       = local.record_count
  description = "How many hostnames this address maps back to. More than one is legal and occasionally intended, but most reverse-lookup consumers use only the first answer they receive, so a set of several is rarely as useful as it looks."
}

output "resolves_to_a_single_name" {
  value       = local.resolves_to_a_single_name
  description = "True when exactly one hostname is published, which is the normal shape for a reverse record. False is legal; read record_count and be aware that consumers generally do not merge multiple PTR answers."
}

output "is_apex" {
  value       = local.is_apex
  description = "True when the record sits at the zone apex. Legal, and unusual for a reverse zone: the apex of \"10.in-addr.arpa\" is the whole 10.0.0.0/8 block rather than any host, so a PTR record there answers a lookup no client normally makes."
}

output "is_in_a_reverse_lookup_zone" {
  value       = local.is_in_a_reverse_lookup_zone
  description = "True when zone_name ends in \"in-addr.arpa\" or \"ip6.arpa\" - the two namespaces reverse DNS actually uses. A PTR record in a forward zone is legal DNS and answers no reverse lookup at all, so FALSE is the single most likely reason a correct-looking PTR record does nothing. Reported rather than enforced, because the provider and Azure both accept it and a caller may have a deliberate reason."
}

output "is_in_an_ipv4_reverse_zone" {
  value       = local.is_in_an_ipv4_reverse_zone
  description = "True for an \"in-addr.arpa\" zone. Emitted separately from the IPv6 case because only the IPv4 form lets this module reconstruct the address - see reverse_lookup_address."
}

output "is_in_an_ipv6_reverse_zone" {
  value       = local.is_in_an_ipv6_reverse_zone
  description = "True for an \"ip6.arpa\" zone. IPv6 reverse names are nibble-reversed rather than octet-reversed, which is why no address is reconstructed for them here rather than reconstructed badly."
}

output "reverse_lookup_address" {
  value       = local.reverse_lookup_address
  description = "The IPv4 address this record answers for, rebuilt from the zone's octets plus the record's name reversed - so \"4.0.20\" in \"10.in-addr.arpa\" yields \"10.20.0.4\". Null when the zone is not an IPv4 reverse zone, when the record is at the apex, or when the parts do not assemble into four valid octets. This is the output that makes a reverse record legible: nothing else in a plan states which address it is about."
}

output "address_is_reconstructable" {
  value       = local.address_is_reconstructable
  description = "True when reverse_lookup_address could be derived. False is not an error - an ip6.arpa zone, an apex record, or a partial-delegation zone can all be legitimate - but it does mean nothing in this module can tell you which address the record answers for, so a reviewer has to read the zone and name together."
}

output "ttl" {
  value       = var.ttl
  description = "Time to live in seconds, as configured. Required by the provider with no default."
}

output "ttl_is_one" {
  value       = local.ttl_is_one
  description = "True when ttl is 1, the lowest value this record type accepts. A one-second TTL asks resolvers not to cache the answer in any useful way: appropriate immediately before a renumbering, and an avoidable load afterwards. Note that 0 - which the CNAME record accepts - is rejected here."
}

output "the_ttl_lower_bound_is_one_on_this_record_type" {
  value       = true
  description = "Constant true, and an asymmetry that catches people moving between these modules. The provider applies THREE different treatments to the same ttl field across the seven private DNS record types: none at all on A and AAAA, a range beginning at 0 on CNAME, and a range beginning at 1 here and on MX, SRV and TXT. So a zero TTL is accepted by the CNAME module and rejected at plan time by this one. The bound is in the provider's source and in no documentation."
}

output "a_ptr_records_payload_is_a_hostname_and_its_name_is_the_address" {
  value       = true
  description = "Constant true, and the inversion that makes this record type the easiest in the family to fill in backwards. Every other record in this suite takes a name and points it at a value; a PTR record takes an ADDRESS - encoded backwards as the record's name inside a reverse zone - and points it at a HOSTNAME. The provider's only check on records is the set type, so an address in the payload is accepted and the reverse lookup then returns something no client can use. This module rejects that specific mistake and reconstructs the address as reverse_lookup_address so the two halves can be read together."
}

output "there_is_no_cap_on_this_record_set" {
  value       = true
  description = "Constant true. The provider sets no maximum on records for this record type, exactly as on the AAAA record and unlike the A record's undocumented cap of 20. No cap is invented here: enforcing the A record's limit would reject input the provider and Azure both accept."
}

output "an_empty_record_set_is_equivalent_to_deletion" {
  value       = true
  description = "Constant true. The provider sets no minimum on records, so an empty set is legal - and Microsoft states that removing all records to leave an empty record set has the same effect as deleting the record set from a DNS resolution viewpoint. That is an outage with no error attached at any stage, which is why this module rejects an empty set rather than reporting it."
}

output "a_write_replaces_the_whole_record_set" {
  value       = true
  description = "Constant true. The configured set becomes the record's complete contents rather than being merged into whatever is already there, so a hostname omitted from records is removed from DNS."
}

output "a_destroy_carries_no_etag_precondition" {
  value       = true
  description = "Constant true, and it is visible only in the provider's source. Both the create-or-update and the delete calls send an empty ETag precondition, so neither is conditional on the record set being unchanged since Terraform last read it. A destroy therefore removes whatever record set currently sits at this name, including one that something else rewrote after the last refresh - and the plan shows an ordinary destroy either way. Where that matters, the control is a management lock on the zone rather than anything this module can express."
}

output "deleting_this_does_not_delete_the_zone" {
  value       = true
  description = "Constant true. Destroying this record set removes one record from the zone and leaves the zone, its virtual-network links and every other record intact. The zone is owned by terraform-azurerm-private-dns-zone, which does not manage record sets at all - so these two modules divide the zone cleanly between them with no overlap and no mutually exclusive inputs."
}

output "the_zone_module_counts_this_record" {
  value       = true
  description = "Constant true, and a cross-module fact worth knowing. terraform-azurerm-private-dns-zone emits number_of_record_sets, a value Azure computes - so creating this record increments an output belonging to a different module. If both modules live in one configuration, that output changes on every record added or removed, which is expected rather than drift."
}

output "the_provider_documentation_describes_the_next_major_version" {
  value       = true
  description = "Constant true, and the most consequential fact for anyone extending this module. The provider carries a standing note to replace zone_name and resource_group_name with a single zone-ID argument in its next major version, and the documentation published for that unreleased line already describes it that way. Against the version this module pins, the record is addressed by zone NAME plus resource group, which is what the provider's compiled schema exposes and what the documentation shipped alongside that version says. Read the documentation at the pinned tag, not the currently published page."
}

output "rbac_can_be_scoped_to_this_record_type_or_this_record_set" {
  value       = true
  description = "Constant true, and unusually fine-grained for Azure. Because the record type and name are path segments of the Resource ID, a role assignment can be scoped to one record TYPE within a zone through a custom role, or to a single record SET through the built-in role at this resource's own ID."
}

output "preventing_deletion_by_rbac_does_not_prevent_an_outage" {
  value       = true
  description = "Constant true, and Microsoft says so directly: using a custom role to prevent deleting record sets while still permitting updates is not an effective control, because permitted modifications include emptying the set - which has the same effect as deletion for DNS resolution."
}

output "has_no_location_of_its_own" {
  value       = true
  description = "Constant true. A private DNS zone is a global resource and so are its records: there is no location argument on this resource at all. This module therefore carries the tags half of the universal tail and no region, which is a real property of the resource rather than an omission."
}

output "only_the_name_and_zone_references_are_force_new" {
  value       = true
  description = "Constant true. name, zone_name and resource_group_name are force-new; records, ttl and tags all update in place, which is why the timeouts block carries all four operations. Renaming the record replaces it, and between the destroy and the create the reverse lookup returns nothing."
}

output "accepts_no_credential" {
  value       = true
  description = "Constant true. Every input is a name, a hostname, a number or a tag map, and the computed attributes are the Resource ID and the FQDN. Nothing here is sensitive, so plan access to this module is not credential access. The security question for this resource is authority: a reverse record is what a log, an audit trail or an access-control list will show as the identity of an address, so whoever can change it can change how a host is named in someone else's evidence."
}
