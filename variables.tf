variable "name" {
  description = <<-EOT
    The record's name within the reverse-lookup zone - the label to the left of the zone name.
    Force-new.

    FOR A REVERSE ZONE THE NAME IS THE ADDRESS, BACKWARDS. In "10.in-addr.arpa" the host 10.20.0.4 is
    named "4.0.20", because the octets are reversed and the zone already supplies the leading "10". So
    a name here is normally a digit or a dotted run of digits, not a hostname - which is why no
    hostname grammar is enforced on it beyond the DNS label rules.

    MUST BE LOWER-CASE. The provider enforces that on this resource with a validator whose own comment
    attributes it to a broken Azure REST API - the same validator the A and CNAME records carry and the
    AAAA record does not. Use "@" for the zone apex.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.name)) > 0
    error_message = "name must not be empty or whitespace. Use \"@\" for the zone apex."
  }

  validation {
    condition     = trimspace(var.name) == lower(trimspace(var.name))
    error_message = "name must be lower-case. The provider validates this on the PTR record because the Azure REST API mishandles mixed case; a mixed-case name would be rejected at plan time anyway."
  }

  validation {
    condition     = trimspace(var.name) == "@" || can(regex("^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?(\\.[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?)*$", trimspace(var.name)))
    error_message = "name must be \"@\" for the zone apex, or one or more DNS labels of 1-63 lower-case alphanumerics and hyphens, each beginning and ending with an alphanumeric. For a reverse zone this is normally the reversed host portion of an address, such as \"4.0.20\"."
  }

  validation {
    condition     = !can(regex("/", var.name))
    error_message = "name must be the record's label only, not a path or Resource ID - the value contains a slash."
  }
}

variable "zone_name" {
  description = <<-EOT
    Name of the private DNS zone that holds this record. Force-new.

    NORMALLY A REVERSE-LOOKUP ZONE - "10.in-addr.arpa" for IPv4, or an "ip6.arpa" zone for IPv6. A PTR
    record in a forward zone is legal DNS and resolves nothing useful, so the zone is where a reverse
    record's correctness begins.

    A ZONE NAME, not a Resource ID. The provider carries a standing note to replace zone_name and
    resource_group_name with a single zone-ID argument in its next major version, and the documentation
    published for that unreleased line already describes it that way - so the documentation a caller is
    most likely to read describes an argument this module cannot accept. Against the pinned provider
    line, the zone is addressed by name plus resource group. See
    the_provider_documentation_describes_the_next_major_version.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.zone_name)) > 0
    error_message = "zone_name must not be empty or whitespace."
  }

  validation {
    condition     = !can(regex("/", var.zone_name))
    error_message = "zone_name must be the zone's NAME, not a Resource ID - the value contains a slash. The provider's currently published documentation describes a private_dns_zone_id argument, but that belongs to its next major version; against this pinned line, pass terraform-azurerm-private-dns-zone's name output."
  }
}

variable "resource_group_name" {
  description = <<-EOT
    Name of the resource group holding the zone. Force-new.

    The provider applies a case-suppressing diff to this field, again because the Azure API mishandles
    case - so a change of capitalisation alone produces no plan diff. This module trims the value but
    does not alter its case, so what is emitted is what was supplied.
  EOT
  type        = string

  validation {
    condition     = length(trimspace(var.resource_group_name)) > 0
    error_message = "resource_group_name must not be empty or whitespace."
  }

  validation {
    condition     = !can(regex("/", var.resource_group_name))
    error_message = "resource_group_name must be a NAME, not a Resource ID - the value contains a slash."
  }
}

variable "records" {
  description = <<-EOT
    The hostnames this address resolves back to. Required, and this module requires at least one.

    A PTR RECORD'S PAYLOAD IS A HOSTNAME, NOT AN ADDRESS - the address is the record's NAME. That is
    the inversion that makes this record type easy to fill in backwards, and the provider cannot catch
    it: its only check is the set type, so an address here is accepted and the reverse lookup then
    returns something no client can use.

    Two provider facts shape the checks below:
      - There is NO cap on this set, exactly as on the AAAA record and unlike the A record's 20.
      - There is NO minimum either, so the provider accepts an EMPTY set. Microsoft is explicit about
        what that means: removing all records to leave an empty record set "has the same effect as
        deleting the record set from a DNS resolution viewpoint". An empty set is therefore rejected
        here - it is an outage with no error attached.

    A write REPLACES the whole set rather than merging into it, so this list is the complete intended
    contents of the record.
  EOT
  type        = set(string)

  validation {
    condition     = length(var.records) > 0
    error_message = "records must contain at least one hostname. The provider accepts an empty set, and Microsoft states that leaving a record set empty has the same effect as deleting it from a DNS resolution viewpoint - so an empty set is an outage rather than a configuration."
  }

  validation {
    condition = alltrue([
      for r in var.records : length(trimspace(r)) > 0
    ])
    error_message = "No entry in records may be empty or whitespace."
  }

  validation {
    condition = alltrue([
      for r in var.records :
      !can(regex("^((25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])[.]){3}(25[0-5]|2[0-4][0-9]|1[0-9][0-9]|[1-9]?[0-9])[.]?$", trimspace(r)))
    ])
    error_message = "An entry in records is an IPv4 address, and a PTR record's payload is a HOSTNAME - the address is the record's NAME. This is the inversion this record type invites: to map 10.20.0.4 back to a name, set name to the reversed host portion (\"4.0.20\" in zone \"10.in-addr.arpa\") and put the hostname here."
  }

  validation {
    condition = alltrue([
      for r in var.records : !can(regex(":", trimspace(r)))
    ])
    error_message = "An entry in records contains a colon, so it is either an IPv6 address or a host:port pair. A PTR record's payload is a bare hostname; for IPv6 reverse lookup the ADDRESS belongs in the record's name within an ip6.arpa zone, and the hostname belongs here."
  }

  validation {
    condition = alltrue([
      for r in var.records :
      can(regex("^[a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?([.][a-zA-Z0-9]([a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?)*[.]?$", trimspace(r)))
    ])
    error_message = "Every entry in records must be a hostname - one or more DNS labels of 1-63 alphanumerics and hyphens separated by periods, each beginning and ending with an alphanumeric, optionally ending in a trailing dot."
  }
}

variable "ttl" {
  description = <<-EOT
    Time to live, in seconds. Required by the provider with no default, so every caller states it.

    THE LOWER BOUND IS 1, NOT 0, ON THIS RECORD TYPE. The same field gets three different treatments
    across the seven private DNS record types: no validator at all on A and AAAA, a range beginning at
    0 on the CNAME record, and a range beginning at 1 here and on MX, SRV and TXT. So a zero TTL is
    accepted by the CNAME module and rejected at plan time by this one - see
    the_ttl_lower_bound_is_one_on_this_record_type.
  EOT
  type        = number

  validation {
    condition     = var.ttl >= 1 && var.ttl <= 2147483647 && floor(var.ttl) == var.ttl
    error_message = "ttl must be a whole number of seconds between 1 and 2147483647. The lower bound on this record type is 1, not 0 - the provider rejects a zero TTL here even though the CNAME record accepts one."
  }
}

variable "tags" {
  description = "Tags applied to the record set. Updates in place. Note that this record type genuinely has tags, unlike the DNS resolver's forwarding rules and virtual-network links, which expose a differently-named metadata field instead."
  type        = map(string)
  default     = {}
}

variable "timeouts" {
  description = <<-EOT
    Optional per-operation timeouts. All four operations are supported on this resource.

    Object-type conversion silently discards keys that are not declared here, so a misspelled key is
    dropped without an error.
  EOT
  type = object({
    create = optional(string)
    read   = optional(string)
    update = optional(string)
    delete = optional(string)
  })
  default = null

  validation {
    condition = var.timeouts == null ? true : alltrue([
      for v in compact([
        try(var.timeouts.create, null),
        try(var.timeouts.read, null),
        try(var.timeouts.update, null),
        try(var.timeouts.delete, null),
      ]) : can(regex("^[0-9]+([.][0-9]+)?(s|m|h)$", v))
    ])
    error_message = "Each timeouts value must be a Go duration such as \"30m\", \"5m\" or \"1h\". Values like \"30 minutes\" are rejected."
  }
}
