# SCOPE — `terraform-azurerm-private-dns-ptr-record`

## Design intent

Creates one **PTR record set** in an existing Azure private DNS zone: the name an address answers with. Seven
inputs, one resource, no children, no credential anywhere.

Structurally it is the last of the seven private DNS record types and a near-clone of the address records —
`records` is a flat `set(string)`, `name` is required, there is no cap. Semantically it is **the inverse of every
other record in the family**, and that is the whole content of this module:

1. 🔴 **The NAME is the address and the PAYLOAD is a hostname.** Every other record here takes a name and points
   it at a value; this one takes an address — encoded backwards as the record's name inside a reverse zone — and
   points it at a name. The provider's only check on `records` is the set type, so an address in the payload is
   accepted and the reverse lookup answers with something no client can use. **Rejected here**, with a message
   naming which half goes where.
2. ✅ **The address is reconstructed** from the zone and the name, because a plan shows `name = "4.0.20"` in zone
   `10.in-addr.arpa` and never mentions **10.20.0.4**. The one non-obvious fact this needs: a reverse zone's own
   octets are *also* least-significant-first.
3. ⚠️ **Zone correctness is reported, not enforced.** Reverse lookups query `in-addr.arpa` and `ip6.arpa`; a PTR
   record in a forward zone is valid DNS that nothing ever asks for, and that is the commonest reason a
   correct-looking PTR record does nothing.
4. 🔴 **`ttl`'s lower bound is 1, not 0** — one of three treatments of the same field across the seven record
   types.

And the two facts shared with the whole record family: **the currently published documentation describes the next
major version** (`private_dns_zone_id` in place of `zone_name` plus `resource_group_name`), and **an empty record
set is an outage with no error attached**.

## In scope

| Resource / block | Cardinality |
|---|---|
| `azurerm_private_dns_ptr_record.this` | single — one record set, per name, per zone |
| `timeouts` | 0–1, all four operations |

**This module owns exactly one resource type.** It does not create the zone, its virtual-network links, the
resource group, the forward record it should match, or the host at the address.

## Out of scope / consumed by id

| Not created here | Owned by |
|---|---|
| **The private DNS zone** | `terraform-azurerm-private-dns-zone` — referenced by **name**, not by ID. 🔴 Normally a **reverse** zone (`in-addr.arpa` / `ip6.arpa`) |
| **The zone's virtual-network links** | `terraform-azurerm-private-dns-zone` |
| ⚠️ **The matching forward record** | `terraform-azurerm-private-dns-a-record` / `terraform-azurerm-private-dns-aaaa-record`. A PTR with no corresponding A record is legal and inconsistent, and many mail and logging systems check both. **Nothing here verifies the pair** — the end-to-end example shows the composition-level `check` that can |
| **The other six record types in the same zone** | The sibling record modules |
| **The `SOA` record** | 🔴 **Azure.** Created with the zone and not managed as a record set here |
| **The host at the address** | Whatever owns it. This module records a name, it does not name a machine |
| The resource group | `terraform-azurerm-resource-group` |

✅ **There is no mutual exclusion with the zone module.** `terraform-azurerm-private-dns-zone` manages the zone
and its virtual-network links and declares no record-set input at all, so the two divide the zone cleanly. That
was checked against the zone module's declared variables rather than assumed.

## Consumes

| Input | Type | Source module |
|---|---|---|
| `zone_name` | **name**, not a Resource ID | `terraform-azurerm-private-dns-zone` → **`name`** — normally a reverse zone |
| `resource_group_name` | name | `terraform-azurerm-resource-group` → **`name`** |
| `records` | `set(string)` of **hostnames** | `terraform-azurerm-private-dns-a-record` → **`name`** or **`expected_fqdn`** |
| `name` | the address, octet-reversed, relative to the zone | Caller |
| `ttl` | seconds, **minimum 1** | Caller — required, no default |

⚠️ **Consume the sibling's `name` or `expected_fqdn`, not its `fqdn`.** The provider's `fqdn` is computed and
unknown until apply, which would make a first-run plan opaque.

## 🔑 Required Azure RBAC Roles / Permissions

| Principal | Permission | Scope | Why |
|---|---|---|---|
| The Terraform identity | **`Private DNS Zone Contributor`** | The zone, or its resource group | The least-privilege built-in role for record management. `Contributor` also works and is broader than needed |
| The Terraform identity | `Microsoft.Network/privateDnsZones/PTR/write` | The zone | Creating and updating the record set |
| The Terraform identity | `Microsoft.Network/privateDnsZones/PTR/read` | The zone | Refresh and plan |
| The Terraform identity | `Microsoft.Network/privateDnsZones/PTR/delete` | The zone | Destroy |

✅ **Plan access is NOT credential access here.** Every input is a name, a hostname, a number or a tag map, and
the only computed attributes are the Resource ID and the FQDN. Nothing in this module is sensitive.

🔴 **The security question for this resource is ATTRIBUTION, which is different from every other record type in
the family.** A forward record decides where traffic goes; a reverse record decides what an address is *called* —
and that name is what a log, an audit trail or a host-based access-control list will show. Whoever can write PTR
records in a zone can change how a host appears in someone else's evidence. It is a quieter capability than
redirection and correspondingly harder to notice.

- ✅ **The scope narrows further than most Azure resources allow.** Because the record **type** and **name** are
  path segments of the Resource ID, a custom role can grant write on `privateDnsZones/PTR` alone, and a built-in
  role assignment can target a **single record set** at this module's own `id`.
- 🔴 **Withholding `delete` does not protect the record.** Microsoft states directly that preventing record-set
  deletion while permitting updates is not an effective control, because a permitted update can empty the set.

## Azure Prerequisites

- **`Microsoft.Network` registered** on the subscription.
- **An existing private DNS zone**, referenced by name, in the supplied resource group — 🔴 **normally a
  reverse-lookup zone**, or the record answers nothing.
- **At least one virtual-network link on that zone**, or nothing resolves the record.
- ⚠️ **A matching forward record**, if consistency matters to whatever consumes the reverse lookup.
- **No region to choose.** A private DNS zone is a global resource and so are its record sets — this resource has
  no `location` argument at all.

## Emits

| Output | Description | Consumed by |
|---|---|---|
| `id` | Resource ID: the zone's ID plus `/PTR/<name>`. Emitted first, and a valid RBAC scope | Role assignments, audit |
| `name` / `zone_name` / `resource_group_name` | The three force-new references, trimmed | Compositions, `check` blocks |
| `fqdn` | The FQDN Azure computed — **unknown until apply** | Client configuration |
| `expected_fqdn` | The same value reconstructed at **plan** time | `check` blocks on a first run |
| `records` | The hostnames, trimmed | Audit |
| `record_count` / `resolves_to_a_single_name` | Derived | Design review |
| `is_apex` | Derived — unusual for a reverse zone | Design review |
| `is_in_a_reverse_lookup_zone` | Derived — **false means it answers nothing** | **`check` blocks** |
| `is_in_an_ipv4_reverse_zone` / `is_in_an_ipv6_reverse_zone` | Derived — separate, because only IPv4 reconstructs | Design review |
| `reverse_lookup_address` | Derived — 🔴 **the address this record answers for** | **`check` blocks**, audit |
| `address_is_reconstructable` | Derived — false is not an error | Design review |
| `ttl` / `ttl_is_one` | Configured value, plus the floor case | Change review |
| `the_ttl_lower_bound_is_one_on_this_record_type` | Constant `true` | **Anyone moving between these modules** |
| `a_ptr_records_payload_is_a_hostname_and_its_name_is_the_address` | Constant `true` | **Read this** |
| `there_is_no_cap_on_this_record_set` | Constant `true` | Capacity review |
| `an_empty_record_set_is_equivalent_to_deletion` | Constant `true` | **Read this** |
| `a_write_replaces_the_whole_record_set` | Constant `true` | Change review |
| `a_destroy_carries_no_etag_precondition` | Constant `true` | Change review |
| `deleting_this_does_not_delete_the_zone` | Constant `true` | Design review |
| `the_zone_module_counts_this_record` | Constant `true` | Cross-module review |
| `the_provider_documentation_describes_the_next_major_version` | Constant `true` | **Anyone extending this module** |
| `rbac_can_be_scoped_to_this_record_type_or_this_record_set` | Constant `true` | Security review |
| `preventing_deletion_by_rbac_does_not_prevent_an_outage` | Constant `true` | **Security review** |
| `has_no_location_of_its_own` | Constant `true` | Design review |
| `only_the_name_and_zone_references_are_force_new` | Constant `true` | Change review |
| `accepts_no_credential` | Constant `true` | Security review |

## Provider gotchas

- 🔴 **`records` is a `set(string)` whose only validation is the type.** A payload containing an address is
  accepted and the reverse lookup then answers uselessly. *(Provider Go source at the pinned tag, by absence of
  any element validator.)*
- 🔴 **`ttl` is `IntBetween(1, math.MaxInt32)`.** Compared across all seven record types: absent on A and AAAA,
  `IntBetween(0, ...)` on CNAME, `IntBetween(1, ...)` on PTR, MX, SRV and TXT. *(Provider Go source at the pinned
  tag.)*
- 🔴 **`records` has NO `MinItems` and NO `MaxItems`.** The absent minimum makes an empty set legal, and Microsoft
  states that leaving a record set empty has the same effect as deleting it from a DNS resolution viewpoint. The
  absent maximum matches the AAAA record and differs from the A record's undocumented cap of 20. *(Binary schema;
  Microsoft Learn.)*
- 🔴 **The published documentation describes `private_dns_zone_id`; the pinned provider exposes `zone_name` plus
  `resource_group_name`.** The provider's own source carries a standing note to make the replacement. ✅ **The
  `website/docs` markdown AT THE PINNED TAG documents `zone_name` correctly** — only the currently rendered page,
  built from the development branch, disagrees. *(Compiled schema; provider Go source and docs, both at the pinned
  tag; the published page.)*
- 🔴 **Neither the write nor the delete sends an ETag precondition.** Both set `IfMatch` to an empty string, so
  neither operation is conditional on the record set being unchanged since the last read. *(Provider Go source,
  create and delete bodies.)*
- ⚠️ **`name` is validated lower-case** — the same lower-case validator the A and CNAME records carry, and which
  the AAAA record omits despite carrying the identical explanatory comment. *(Provider Go source, all four
  compared.)*
- ⚠️ **The flatten silently SKIPS a record whose value comes back nil**, so an incompletely-returned record
  disappears from state rather than raising an error — the same behaviour as the SRV and MX flattens, and unlike
  the TXT one. *(Provider Go source, flatten body.)*
- ⚠️ **`resource_group_name` carries a case-suppressing diff.** A change of capitalisation alone produces no plan
  diff. *(Provider Go source.)*
- ⚠️ **`name`, `zone_name` and `resource_group_name` are force-new; `records`, `ttl` and `tags` update in place.**
  *(Provider Go source; the compiled schema carries no force-new marker at all.)*
- ⚠️ **No `location`, and no identity, diagnostic-settings or private-endpoint surface.** ✅ **But it does have real
  `tags`** — unlike the DNS resolver's forwarding rules and virtual-network links, which expose a
  differently-named `metadata` field. *(Binary schema.)*
- ℹ️ **The zone's `number_of_record_sets` is Azure-computed**, so creating this record changes an output belonging
  to the zone module. Expected, not drift. *(Binary schema, zone resource.)*

## Design decisions

- **An address in `records` is rejected, and the message names both halves.** This is the one mistake the record
  type invites and the provider cannot catch. The error does not merely say "not a hostname" — it says to put the
  reversed address in `name` and the hostname here, because a caller who has just got it backwards needs the
  mapping rather than a type complaint. IPv6 addresses and `host:port` pairs are rejected by the same reasoning.
- **The address is reconstructed, and the reconstruction turned on one non-obvious fact.** A reverse zone's octets
  are **also** least-significant-first — `0.20.10.in-addr.arpa` is the 10.20.0.0/24 block, not 0.20.10.0/24 — so
  the correct derivation concatenates the name's octets with the zone's and reverses **once** at the end. The first
  attempt reversed only the name and produced `0.20.10.4`; a fixture caught it. The proof that it is right is that
  a /8 zone with a three-label name and a /24 zone with a one-label name now yield the same address **and** the
  same FQDN, as they must.
- **`address_is_reconstructable` is emitted alongside the address, and false is explicitly not an error.** Three
  legitimate cases cannot be rebuilt: an `ip6.arpa` zone (nibble-reversed, so no address is offered rather than a
  wrong one), an apex record, and a partial name that is a delegation point. Emitting the flag is what makes
  `null` readable instead of suspicious.
- **IPv6 reverse zones are recognised but not reconstructed.** `is_in_an_ipv6_reverse_zone` is a separate output
  from `is_in_an_ipv4_reverse_zone` precisely so that "this is a valid reverse zone" and "this module can rebuild
  the address" are two answerable questions rather than one confused one. Producing a wrong address for a
  nibble-reversed name would be worse than producing none.
- **Zone correctness is reported, never enforced.** A PTR record in a forward zone is legal for the provider and
  for Azure, and a caller may have a deliberate reason — so `is_in_a_reverse_lookup_zone` reports it. It is
  nonetheless the first thing to check when a PTR record does nothing, which is why the README's troubleshooting
  table opens with it.
- **An empty `records` set is rejected, not reported.** The provider allows it and Microsoft says plainly what it
  means. There is no reading under which an empty record set is intended — it is a deletion written as an update.
  ⚠️ Note this is the **opposite** decision from the forward-zone case, and deliberately: an empty set has one
  meaning and it is destructive, whereas a forward zone has a possible legitimate reading.
- **No cap is invented for `records`.** The A record's 20-entry limit is a property of that resource, not of the
  service, and applying it here would reject input the provider and Azure both accept.
  `there_is_no_cap_on_this_record_set` states the absence instead — the same decision, and the same wording, as
  the AAAA module.
- **Several hostnames are reported rather than rejected.** Legal, and rarely as useful as it looks: most
  reverse-lookup consumers use only the first answer, so `resolves_to_a_single_name` tells a reviewer whether the
  record is doing what its author probably assumed.
- **A Resource ID in `zone_name` is rejected with an error explaining the version split.** That is the probable
  mistake for this resource specifically, because the documentation a caller is most likely to read tells them to
  pass an ID.
- **`ttl`'s floor of 1 is enforced and emitted.** Three treatments of one field across seven record types is the
  kind of asymmetry that only bites when moving a working configuration between modules, so the constant names all
  three states rather than just this one.
- **The forward/reverse consistency check is left to the composition, and the composition is shown.** This module
  cannot see the A record; a caller who has both in scope can assert that the A record's address is the one this
  module reconstructed — which catches a transposed octet at plan time. The end-to-end example does exactly that,
  because it is the single most valuable check available and neither module can perform it alone.
- **No secret handling, stated explicitly.** `accepts_no_credential` is constant `true`, which is what lets the
  security section be about attribution instead.
- **`tags` is carried; `location` is not** — and the `tags` description notes that this record type genuinely has
  tags, unlike the resolver's rules and links, because a reader arriving from those two modules will wonder.
