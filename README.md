# ☁️ Azure **Private DNS PTR Record** Terraform Module

> Publishes a reverse-lookup record in an existing Azure private DNS zone — the name an address answers with. Targets `hashicorp/azurerm ~> 4.0`.

[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D%201.12.0-7B42BC?logo=terraform)](https://developer.hashicorp.com/terraform)
[![azurerm](https://img.shields.io/badge/azurerm-~%3E%204.0-0078D4?logo=microsoftazure)](https://registry.terraform.io/providers/hashicorp/azurerm/latest)
[![Module](https://img.shields.io/badge/module-v1.0.0-1F6FEB)](#)
[![Type](https://img.shields.io/badge/type-standalone-8957E5)](#)
[![Scope](https://img.shields.io/badge/1%20resource%20%2F%207%20inputs-2E7D32)](#)
[![Posture](https://img.shields.io/badge/plan--only-004578)](#)

---

## 🧩 Overview

- 🔁 Creates **one `azurerm_private_dns_ptr_record`** — the reverse of every other record in this family: the **name is the address** and the **payload is a hostname**.
- 🔴 Rejects the inversion that mistake invites — an address in `records` — which the provider accepts, because its only check there is the set type.
- 🧮 **Reconstructs the address the record answers for** from the zone and the name, so a reverse record is legible in a plan instead of being four reversed octets.
- ⚠️ Reports whether the zone is actually a **reverse-lookup zone**, which is the commonest reason a correct-looking PTR record does nothing.
- 🔢 `ttl`'s lower bound here is **1, not 0** — one of three different treatments of the same field across the seven record types.

> 💡 **Why it matters:** a reverse record is what a log, an audit trail or an access-control list shows as the identity of an address. Getting it backwards produces a record that exists, validates, applies and answers with something no client can use — and nothing in a plan says which address it was even about. This module names that address.

---

## ❤️ Support this project

If this module saved you time:

- ⭐ **Star the repository** — it genuinely helps.
- 💼 **Connect on LinkedIn:** [linkedin.com/in/microsoftexpert](https://linkedin.com/in/microsoftexpert)
- ☕ **Buy me a coffee:** [buymeacoffee.com/microsoftexpert](https://buymeacoffee.com/microsoftexpert)

---

## 🗺️ Where this fits in the family

```mermaid
flowchart TB
  RG["terraform-azurerm-resource-group"]
  VNET["terraform-azurerm-virtual-network"]
  RESOLVER["terraform-azurerm-private-dns-resolver"]
  OUTB["terraform-azurerm-private-dns-resolver-outbound-endpoint"]
  RS["terraform-azurerm-private-dns-resolver-dns-forwarding-ruleset"]
  RULE["terraform-azurerm-private-dns-resolver-forwarding-rule"]
  VNL["terraform-azurerm-private-dns-resolver-virtual-network-link"]
  ZONE["terraform-azurerm-private-dns-zone"]
  PTR["terraform-azurerm-private-dns-ptr-record"]
  EXT["an external DNS server, outside Azure"]

  RG -->|"name feeds resource_group_name"| RESOLVER
  VNET -->|"id feeds virtual_network_id"| RESOLVER
  RESOLVER -->|"id feeds private_dns_resolver_id"| OUTB
  OUTB -->|"id feeds the endpoint list, at most 2"| RS
  RS -->|"id feeds dns_forwarding_ruleset_id"| RULE
  RS -->|"id feeds dns_forwarding_ruleset_id"| VNL
  VNET -->|"id feeds virtual_network_id, one to one"| VNL
  VNL -.->|"WITHOUT THIS the rules are never consulted"| RULE
  RULE -.->|"forwards a namespace to up to 6 servers"| EXT
  RG -->|"name feeds resource_group_name"| ZONE
  ZONE -->|"name feeds zone_name, a reverse zone"| PTR

  classDef batch fill:#0078D4,stroke:#004578,color:#ffffff
  classDef anchor fill:#004578,stroke:#002d4d,color:#ffffff
  classDef ext fill:#f0f3f7,stroke:#9aa7b5,color:#1b2733
  class RULE,VNL,PTR batch
  class RS,ZONE anchor
  class RG,VNET,RESOLVER,OUTB,EXT ext
```

The zone module owns the zone and its virtual-network links; this module owns one record set inside it. For a PTR record the zone is normally a **reverse** zone — `10.in-addr.arpa` or an `ip6.arpa` zone.

---

## 🧬 What this module builds

```mermaid
flowchart TB
  NAME["name<br/>force new, lower case enforced by the provider here<br/>IN A REVERSE ZONE THIS IS THE ADDRESS BACKWARDS"]
  ZONE["zone_name<br/>resource_group_name<br/>both force new, both NAMES not IDs"]
  RECS["records<br/>a SET of HOSTNAMES, at least one<br/>no cap, and empty is rejected here"]
  TTL["ttl<br/>required, lower bound 1 not 0"]
  T["azurerm_private_dns_ptr_record.this"]
  OUT["id, a valid RBAC scope<br/>fqdn, computed<br/>expected_fqdn, available at plan time"]
  INVERT["a_ptr_records_payload_is_a_hostname_and_its_name_is_the_address<br/>the inversion this record type invites"]
  REV["is_in_a_reverse_lookup_zone<br/>reverse_lookup_address<br/>address_is_reconstructable"]
  SET["there_is_no_cap_on_this_record_set<br/>an_empty_record_set_is_equivalent_to_deletion<br/>a_write_replaces_the_whole_record_set"]
  VER["the_provider_documentation_describes_the_next_major_version"]

  NAME --> T
  ZONE --> T
  RECS --> T
  TTL --> T
  T --> OUT
  RECS --> INVERT
  NAME --> INVERT
  NAME --> REV
  ZONE --> REV
  RECS --> SET
  ZONE --> VER

  classDef keystone fill:#004578,stroke:#002d4d,color:#ffffff
  classDef io fill:#0078D4,stroke:#004578,color:#ffffff
  classDef note fill:#f0f3f7,stroke:#9aa7b5,color:#1b2733
  class T keystone
  class NAME,ZONE,RECS,TTL,OUT io
  class INVERT,REV,SET,VER note
```

| Resource | Count | Notes |
|---|---|---|
| `azurerm_private_dns_ptr_record.this` | 1 | The keystone. One record set, per name, per zone |
| `timeouts` block | 0..1 | All four operations |

---

## ✅ Provider / Versions

| Item | Value |
|---|---|
| Terraform | `>= 1.12.0` |
| `hashicorp/azurerm` | `~> 4.0` |
| Provider block | **None here** — the caller configures `provider "azurerm" { features {} }`, auth and subscription |
| ARM type | `Microsoft.Network/privateDnsZones/PTR` |

**Schema notes that bite**

- 🔴 **`records` holds HOSTNAMES; the address is the record's NAME.** The provider validates only the set type, so an address in the payload is accepted and the reverse lookup then answers with something unusable.
- 🔴 **`ttl`'s lower bound is 1 here, not 0.** Unvalidated on A and AAAA, from 0 on CNAME, from 1 on PTR, MX, SRV and TXT.
- 🔴 **`records` has no minimum**, so an empty set is legal — and Microsoft states that an empty record set has the same effect as deleting it. Rejected here.
- 🔴 **`records` has no maximum either**, exactly as on the AAAA record and unlike the A record's undocumented cap of 20. No cap is invented here.
- 🔴 **The currently published documentation describes the NEXT major version.** It documents a single `private_dns_zone_id`; the pinned provider exposes **`zone_name` plus `resource_group_name`**. Read the documentation *at the pinned tag*, where the two agree.
- ⚠️ **`name` is validated lower-case** — as on the A and CNAME records, and unlike the AAAA record, which carries the same explanatory comment and no validator.
- ⚠️ **`resource_group_name` carries a case-suppressing diff** — changing only capitalisation produces no plan diff.
- ⚠️ **Neither the write nor the delete sends an ETag precondition.**
- ⚠️ **`name`, `zone_name`, `resource_group_name` are force-new**; `records`, `ttl`, `tags` update in place.

---

## 🔑 Required Azure RBAC Roles / Permissions

| Principal | Permission | Scope | Why |
|---|---|---|---|
| The Terraform identity | **`Private DNS Zone Contributor`** | The zone, or its resource group | The least-privilege built-in role for record management |
| The Terraform identity | `Microsoft.Network/privateDnsZones/PTR/write` | The zone | Create and update |
| The Terraform identity | `Microsoft.Network/privateDnsZones/PTR/read` | The zone | Refresh and plan |
| The Terraform identity | `Microsoft.Network/privateDnsZones/PTR/delete` | The zone | Destroy |

✅ **Plan access is NOT credential access.** Nothing in this module is sensitive.

🔴 **The security question here is attribution.** A reverse record is what a log, an audit trail or a host-based access-control list will show as the *name* of an address. Whoever can write PTR records in a zone can change how a host appears in someone else's evidence — which is a quieter capability than redirecting traffic, and harder to notice.

- ✅ **The scope narrows further than most Azure resources allow.** Because the record **type** and **name** are path segments of the Resource ID, a custom role can grant write on `privateDnsZones/PTR` alone, and a built-in role assignment can target a **single record set** at this module's `id`.
- 🔴 **Withholding `delete` does not protect the record.** Microsoft states that preventing record-set deletion while permitting updates is not an effective control, because a permitted update can empty the set.

---

## Azure Prerequisites

- **`Microsoft.Network` registered** on the subscription.
- **An existing private DNS zone**, referenced by name — 🔴 **normally a reverse-lookup zone** (`in-addr.arpa` or `ip6.arpa`).
- **At least one virtual-network link on that zone**, or nothing resolves the record.
- ⚠️ **A forward record to match.** A PTR without a corresponding A record is legal and inconsistent; many mail and logging systems check both.
- **No region to choose.** This resource has no `location` argument at all.

---

## 📁 Module Structure

```text
terraform-azurerm-private-dns-ptr-record/
├── providers.tf     # required_version + pinned azurerm; no provider block
├── variables.tf     # 7 inputs, 15 validation blocks
├── main.tf          # one keystone `this`, derived locals including the address reconstruction
├── outputs.tf       # 31 outputs; id first
├── README.md        # this file
├── SCOPE.md         # the cross-module contract
├── LICENSE          # MIT
└── .gitignore
```

---

## ⚙️ Quick Start

```hcl
module "host_ptr" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  # 10.20.0.4 in zone 10.in-addr.arpa: the host octets, REVERSED.
  name                = "4.0.20"
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}
```

> ℹ️ The caller configures the provider, its authentication, and the mandatory `features {}` block. This module declares none of them.

---

## 🔌 Cross-Module Contract

**Consumes**

| Input | Type | Source |
|---|---|---|
| `zone_name` | `string` — a **name**, not an ID | `terraform-azurerm-private-dns-zone` → `name` |
| `resource_group_name` | `string` | `terraform-azurerm-resource-group` → `name` |
| `records` | `set(string)` — hostnames | `terraform-azurerm-private-dns-a-record` → `name` or `expected_fqdn` |
| `name` | `string` — the reversed address | Caller |
| `ttl` | `number` | Caller — required, no default |

**Emits**

| Output | Description |
|---|---|
| `id` | Resource ID — emitted first, and a valid RBAC scope |
| `reverse_lookup_address` | **The address this record answers for**, rebuilt from the zone and the name |
| `is_in_a_reverse_lookup_zone` | Whether the zone is one reverse DNS actually uses |
| `expected_fqdn` | The plan-time FQDN a reverse lookup queries |

---

## 📚 Example Library

<details><summary><strong>1 · A host in a /8 reverse zone</strong></summary>

```hcl
module "host_ptr" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"          # 10.20.0.4, host octets reversed
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}

output "which_address_is_this_even_about" {
  value = module.host_ptr.reverse_lookup_address # -> "10.20.0.4"
}
```

> 💡 **That output is the point of this module.** A plan shows `name = "4.0.20"` in zone `10.in-addr.arpa`, and nothing anywhere states that the record is about **10.20.0.4**. The reconstruction puts the octets back in order.

</details>

<details><summary><strong>2 · The same host in a /24 zone — identical result</strong></summary>

```hcl
module "host_ptr_slash24" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4"                    # just the host octet
  zone_name           = "0.20.10.in-addr.arpa" # the zone carries the other three
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}

output "same_address_same_fqdn" {
  value = {
    address = module.host_ptr_slash24.reverse_lookup_address # -> "10.20.0.4"
    fqdn    = module.host_ptr_slash24.expected_fqdn          # -> "4.0.20.10.in-addr.arpa."
  }
}
```

> 🔒 **Both zone shapes describe the same host and produce the same reverse name.** The reconstruction handles both, because a reverse zone's own octets are *also* least-significant-first — `0.20.10.in-addr.arpa` is the 10.20.0.0/24 block, not 0.20.10.0/24.

</details>

<details><summary><strong>3 · 🔴 The inversion this record type invites</strong></summary>

```hcl
# REJECTED at plan time by this module.
# ACCEPTED by the provider and by Azure, producing a record no client can use.
module "backwards" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "host1"              # a hostname where the ADDRESS belongs
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["10.20.0.4"]                    # an ADDRESS where the hostname belongs
}
```

> 🔴 **The provider's only check on `records` is the set type**, so the address version applies cleanly and the reverse lookup answers with an address. This module rejects it, and the error message says which way round the two halves go rather than just restating the type.
>
> ✅ `a_ptr_records_payload_is_a_hostname_and_its_name_is_the_address` states the rule as an output, because it is the one thing about this record type worth carrying away.

</details>

<details><summary><strong>4 · ⚠️ A PTR record in a forward zone</strong></summary>

```hcl
module "wrong_zone" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"
  zone_name           = "internal.contoso.com"   # a FORWARD zone
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}

output "this_answers_no_reverse_lookup" {
  value = {
    reverse       = module.wrong_zone.is_in_a_reverse_lookup_zone # -> false
    reconstructed = module.wrong_zone.address_is_reconstructable  # -> false
  }
}
```

> ⚠️ **`false` is the single most likely reason a correct-looking PTR record does nothing.** Reverse lookups query `in-addr.arpa` and `ip6.arpa`; a PTR record anywhere else is valid DNS and is never asked for. Reported rather than rejected, because the provider and Azure both accept it and a caller may have a deliberate reason.

</details>

<details><summary><strong>5 · An IPv6 reverse zone</strong></summary>

```hcl
module "ipv6_ptr" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "1.0.0.0"
  zone_name           = "8.b.d.0.1.0.0.2.ip6.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}

output "recognised_but_not_reconstructed" {
  value = {
    reverse       = module.ipv6_ptr.is_in_a_reverse_lookup_zone   # -> true
    ipv6          = module.ipv6_ptr.is_in_an_ipv6_reverse_zone    # -> true
    reconstructed = module.ipv6_ptr.address_is_reconstructable    # -> false
  }
}
```

> ℹ️ **IPv6 reverse names are nibble-reversed, not octet-reversed**, so no address is reconstructed for them rather than reconstructed badly. The zone is still recognised as a reverse zone — the two facts are separate outputs for exactly this reason.

</details>

<details><summary><strong>6 · A partial name — a delegation point, not a host</strong></summary>

```hcl
module "incomplete" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4"                # only one octet, in a /8 zone
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}

output "cannot_be_reassembled" {
  value = module.incomplete.address_is_reconstructable # -> false
}
```

> ⚠️ **`false` is not an error.** One octet plus a /8 zone is two octets, not four — a delegation point rather than a host. The output says plainly that nothing here can tell you which address the record is about, so a reviewer reads the zone and the name together.

</details>

<details><summary><strong>7 · One address, several names</strong></summary>

```hcl
module "multi_name_ptr" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = [
    "host1.internal.contoso.com",
    "alias1.internal.contoso.com",
  ]
}

output "more_than_one_answer" {
  value = {
    count  = module.multi_name_ptr.record_count               # -> 2
    single = module.multi_name_ptr.resolves_to_a_single_name   # -> false
  }
}
```

> ⚠️ **Legal, and rarely as useful as it looks.** Most reverse-lookup consumers use only the first answer they receive, so publishing several names gives you no control over which one a log will show. One name is the normal shape.

</details>

<details><summary><strong>8 · No cap, unlike the A record</strong></summary>

```hcl
locals {
  many = [for i in range(1, 26) : "host${i}.internal.contoso.com"]
}

module "uncapped" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = local.many          # 25 entries: fine here, REJECTED by the A-record module
}

output "no_maximum_on_this_type" {
  value = module.uncapped.there_is_no_cap_on_this_record_set # -> true
}
```

> ⚠️ **The A record caps its set at 20 — an undocumented provider limit — and this record type caps at nothing.** No cap is invented here, because enforcing another resource's limit would reject input the provider and Azure both accept. The AAAA record behaves the same way.

</details>

<details><summary><strong>9 · The TTL bound that differs from the CNAME module</strong></summary>

```hcl
# REJECTED here at plan time:
#   ttl = 0
# ACCEPTED by terraform-azurerm-private-dns-cname-record, whose validator starts at 0.

module "shortest_legal_ttl" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 1

  records = ["host1.internal.contoso.com"]
}

output "the_floor_here" {
  value = module.shortest_legal_ttl.ttl_is_one # -> true
}
```

> ⚠️ **Three treatments of one field across seven record types.** None on A and AAAA, from 0 on CNAME, from 1 here and on MX, SRV and TXT. `the_ttl_lower_bound_is_one_on_this_record_type` says so out loud, because moving a `ttl = 0` between these modules is otherwise a surprise.

</details>

<details><summary><strong>10 · An empty set is an outage, so it is rejected</strong></summary>

```hcl
# REJECTED at plan time — and ACCEPTED by the provider.
#   records = []

module "host_ptr" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}

output "why_empty_is_refused" {
  value = module.host_ptr.an_empty_record_set_is_equivalent_to_deletion # -> true
}
```

> 🔴 **Microsoft states that leaving a record set empty "has the same effect as deleting the record set from a DNS resolution viewpoint".** There is no reading under which an empty set is the intended configuration — it is a deletion written as an update — so this is a parse error rather than a derived flag.

</details>

<details><summary><strong>11 · A whole subnet's worth, from one map</strong></summary>

```hcl
locals {
  hosts = {
    "4.0.20" = "host1.internal.contoso.com"
    "5.0.20" = "host2.internal.contoso.com"
    "6.0.20" = "host3.internal.contoso.com"
  }
}

module "ptr_records" {
  source   = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"
  for_each = local.hosts

  name                = each.key
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = [each.value]

  tags = { managed_by = "network-team" }
}

output "address_to_name" {
  value = { for k, m in module.ptr_records : m.reverse_lookup_address => m.records }
}
```

> 💡 **Keyed by the reversed name, and the output re-keys by the real address** — which is what a human reviewing a reverse zone actually wants to read. Note that this record type genuinely has `tags`, unlike the DNS resolver's rules and links, which expose a differently-named `metadata` field.

</details>

<details><summary><strong>12 · What gets rejected, and why each rejection is worth having</strong></summary>

```hcl
# Each of these fails at plan time.

# An ADDRESS in the payload — the inversion this record type invites
#   records = ["10.20.0.4"]

# An IPv6 address, or a host:port pair
#   records = ["2001:db8::1"]
#   records = ["host1.internal.contoso.com:53"]

# An empty entry, or an empty set
#   records = ["  "]
#   records = []

# ttl = 0, which the CNAME module accepts and this record type does not
#   ttl = 0

# A mixed-case name — the provider rejects this too
#   name = "Host"

# A zone Resource ID where a zone NAME belongs — the mistake the published documentation invites
#   zone_name = "/subscriptions/.../privateDnsZones/10.in-addr.arpa"
```

> 🔒 Note what is deliberately **not** rejected: a forward zone, a partial name, more than one hostname, and any set size. Each is legal for the provider and for Azure, and each is reported instead.

</details>

<details><summary><strong>13 · Scoping write access to one reverse record</strong></summary>

```hcl
module "host_ptr" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"
  zone_name           = "10.in-addr.arpa"
  resource_group_name = "rg-network-prod"
  ttl                 = 3600

  records = ["host1.internal.contoso.com"]
}

module "ptr_admin" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = module.host_ptr.id

  role_assignments = {
    server_team = {
      role_definition_name = "Private DNS Zone Contributor"
      principal_id         = var.server_team_object_id
    }
  }
}
```

> 🔒 **Scoped to one record set**, because the record type and name are path segments of the ID.
>
> 🔴 And note `preventing_deletion_by_rbac_does_not_prevent_an_outage`: a role that permits update and forbids delete is not a safety control, because an update can empty the set.

</details>

<details><summary><strong>14 · 🏗️ End-to-end composition</strong></summary>

Resource group → a **forward** zone with the A record → a **reverse** zone with the matching PTR → an RBAC grant scoped to that record set.

```hcl
module "resource_group" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-resource-group.git?ref=v1.0.0"

  name     = "rg-network-prod"
  location = "eastus2"
}

# The FORWARD zone: name -> address.
module "forward_zone" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-zone.git?ref=v1.0.0"

  name                = "internal.contoso.com"
  resource_group_name = module.resource_group.name
}

# The REVERSE zone: address -> name. A separate zone, and the one PTR records belong in.
module "reverse_zone" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-zone.git?ref=v1.0.0"

  name                = "10.in-addr.arpa"
  resource_group_name = module.resource_group.name
}

module "host_a" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-a-record.git?ref=v1.0.0"

  name                = "host1"
  zone_name           = module.forward_zone.name
  resource_group_name = module.resource_group.name
  records             = ["10.20.0.4"]
  ttl                 = 3600
}

# The matching PTR: the address backwards as the name, the A record's own name as the payload.
module "host_ptr" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-private-dns-ptr-record.git?ref=v1.0.0"

  name                = "4.0.20"
  zone_name           = module.reverse_zone.name
  resource_group_name = module.resource_group.name
  ttl                 = 3600

  records = [module.host_a.expected_fqdn]

  tags = { managed_by = "network-team" }
}

module "ptr_admin" {
  source = "git::https://github.com/microsoftexpert/terraform-azurerm-role-assignments.git?ref=v1.0.0"

  scope = module.host_ptr.id

  role_assignments = {
    server_team = {
      role_definition_name = "Private DNS Zone Contributor"
      principal_id         = var.server_team_object_id
    }
  }
}

check "the_reverse_record_is_in_a_reverse_zone" {
  assert {
    condition     = module.host_ptr.is_in_a_reverse_lookup_zone
    error_message = "A PTR record outside in-addr.arpa or ip6.arpa answers no reverse lookup."
  }
}

check "the_forward_and_reverse_records_agree" {
  assert {
    condition     = contains(module.host_a.records, module.host_ptr.reverse_lookup_address)
    error_message = "The PTR record answers for an address the A record does not publish - the pair is inconsistent."
  }
}
```

> ✅ **The second `check` is the one worth copying.** It compares the address the A record publishes with the address this module *reconstructed* from the reverse zone and name — so a transposed octet is caught at plan time rather than by whoever later reads a log. Neither module could do that alone; only the composition has both halves.
>
> 💡 **The PTR consumes the A-record module's `expected_fqdn`, not its `fqdn`.** The provider's `fqdn` is computed and unknown until apply, which would make a first-run plan opaque.

</details>

---

## 📥 Inputs

**Required (5):** `name`, `zone_name`, `resource_group_name`, `records`, `ttl`. **Tail (2):** `tags`, `timeouts`.

<details><summary><strong>Full input schemas</strong></summary>

| Name | Type | Default | Notes |
|---|---|---|---|
| `name` | `string` | — | **Force-new.** Lower-case. In a reverse zone, **the address backwards** |
| `zone_name` | `string` | — | **Force-new.** A **name**; a Resource ID is rejected |
| `resource_group_name` | `string` | — | **Force-new.** Case-diff-suppressed by the provider |
| `records` | `set(string)` | — | **HOSTNAMES, at least one.** No cap. An address is rejected |
| `ttl` | `number` | — | **Required, no default.** `1`–`2147483647` — note the lower bound |
| `tags` | `map(string)` | `{}` | Updates in place. Genuinely `tags` here |
| `timeouts` | `object` | `null` | All four operations |

</details>

---

## 🧾 Outputs

| Output | Type | Notes |
|---|---|---|
| `id` | `string` | Resource ID. **First.** A valid RBAC scope |
| `name` / `zone_name` / `resource_group_name` | `string` | The force-new references |
| `fqdn` | `string` | Azure-computed — **unknown until apply** |
| `expected_fqdn` | `string` | The same value at **plan** time |
| `records` | `set(string)` | Hostnames, trimmed |
| `record_count` / `resolves_to_a_single_name` | `number` / `bool` | Derived |
| `is_apex` | `bool` | Unusual for a reverse zone |
| `is_in_a_reverse_lookup_zone` | `bool` | **Read this** — false means it answers nothing |
| `is_in_an_ipv4_reverse_zone` / `is_in_an_ipv6_reverse_zone` | `bool` | Separate, because only IPv4 reconstructs |
| `reverse_lookup_address` | `string` | **Read this** — the address, rebuilt |
| `address_is_reconstructable` | `bool` | False is not an error |
| `ttl` / `ttl_is_one` | `number` / `bool` | The floor here is 1 |
| `the_ttl_lower_bound_is_one_on_this_record_type` | `bool` | Constant `true` |
| `a_ptr_records_payload_is_a_hostname_and_its_name_is_the_address` | `bool` | Constant `true` — **read this** |
| `there_is_no_cap_on_this_record_set` | `bool` | Constant `true` |
| `an_empty_record_set_is_equivalent_to_deletion` | `bool` | Constant `true` |
| `a_write_replaces_the_whole_record_set` | `bool` | Constant `true` |
| `a_destroy_carries_no_etag_precondition` | `bool` | Constant `true` |
| `deleting_this_does_not_delete_the_zone` | `bool` | Constant `true` |
| `the_zone_module_counts_this_record` | `bool` | Constant `true` |
| `the_provider_documentation_describes_the_next_major_version` | `bool` | Constant `true` |
| `rbac_can_be_scoped_to_this_record_type_or_this_record_set` | `bool` | Constant `true` |
| `preventing_deletion_by_rbac_does_not_prevent_an_outage` | `bool` | Constant `true` |
| `has_no_location_of_its_own` | `bool` | Constant `true` |
| `only_the_name_and_zone_references_are_force_new` | `bool` | Constant `true` |
| `accepts_no_credential` | `bool` | Constant `true` |

Nothing here is sensitive.

---

## 🧠 Architecture Notes

**Every other record in this family takes a name and points it at a value. This one is inverted**: the address is encoded backwards as the record's *name* inside a reverse zone, and the *payload* is a hostname. The provider cannot catch a caller getting that round the wrong way — its only check on `records` is the set type — so an address in the payload applies cleanly and the reverse lookup answers with something no client can use. That single mistake is why the module rejects an address in `records` with a message stating which half goes where, and why `a_ptr_records_payload_is_a_hostname_and_its_name_is_the_address` is emitted as a constant.

**The address reconstruction is the derivation that makes a reverse record readable.** A plan shows `name = "4.0.20"` in zone `10.in-addr.arpa` and never mentions **10.20.0.4**. Rebuilding it needs one non-obvious fact: a reverse zone's own octets are *also* least-significant-first, so `0.20.10.in-addr.arpa` is the 10.20.0.0/24 block. The module therefore concatenates the name's octets with the zone's and reverses once — which makes a /8 zone with a three-label name and a /24 zone with a one-label name produce the same address and the same FQDN, as they should. `address_is_reconstructable` is emitted alongside it because three legitimate cases cannot be rebuilt: an `ip6.arpa` zone (nibble-reversed, so not reconstructed at all rather than reconstructed badly), an apex record, and a partial name that is a delegation point rather than a host.

**Zone correctness is reported, not enforced.** Reverse lookups query `in-addr.arpa` and `ip6.arpa`; a PTR record in a forward zone is valid DNS that nothing ever asks for. That is the commonest reason a correct-looking PTR record does nothing, and it is a report rather than a rejection because both the provider and Azure accept it and a caller may have a reason.

**Two provider asymmetries carry over from the rest of the family.** `ttl`'s floor here is **1**, where the CNAME record's is 0 and the A and AAAA records have no validator at all — three treatments of one field across seven types. And `records` has **no maximum**, exactly as on AAAA and unlike the A record's undocumented 20; no cap is invented here, because enforcing another resource's limit would reject input the platform accepts.

**Force-new versus in-place, and the unconditional delete.** `name`, `zone_name` and `resource_group_name` replace the record; `records`, `ttl` and `tags` update it. Neither the write nor the delete sends an ETag precondition, so a destroy removes whatever record set sits at that name — including one something else rewrote since the last refresh — and no plan distinguishes it from an ordinary destroy.

---

## 🧱 Design Principles

There is no security setting on this resource to default safely: no public-access toggle, no TLS floor, no encryption option, no credential. **The secure-by-default rule has nothing to act on**, so the discipline goes into catching the inversion and reporting what cannot be enforced.

| Concern | This module's position | Why |
|---|---|---|
| An address in `records` | **Rejected**, with a message naming both halves | The provider accepts it and the record then answers uselessly |
| An empty record set | **Rejected** | Microsoft: the same effect as deletion, with no error |
| Set size | **No cap invented** | This type has none; the A record's 20 is that resource's limit |
| `ttl` | Enforced `1`–`2147483647` | The provider's real bound on this record type |
| A Resource ID in `zone_name` | **Rejected**, with an error explaining the version split | The published documentation invites exactly this mistake |
| A forward zone | **Reported, not rejected** | Legal DNS that answers nothing; the caller may have a reason |
| A partial name | **Reported via `address_is_reconstructable`** | A delegation point is legitimate |
| IPv6 reverse zones | **Recognised, address not reconstructed** | Nibble-reversed; a wrong answer would be worse than none |
| Several hostnames | **Reported, not rejected** | Legal, and rarely as useful as it looks |
| Secrets | **None accepted or emitted** | `accepts_no_credential` is constant `true` |

---

## 🚀 Runbook

```bash
terraform init -backend=false
terraform validate
terraform fmt -check
```

Pin the module with `?ref=v1.0.0` — never a branch. This module is **plan-only** in this library: a human applies from CI.

---

## 🧪 Testing

What the offline gate covers:

- `terraform validate` — the configuration parses, types resolve, every reference exists.
- `terraform fmt -check` — canonical formatting.
- `terraform console` with a `.tfvars` file — **this is what exercises the 15 validation blocks.** `terraform validate` on a *calling* configuration does not fire a module's variable validations; a root-module console session does. Every block is reachable and was reached.
- **The address reconstruction is provable offline in both directions**: a /8 zone with a three-label name and a /24 zone with a one-label name both yield `10.20.0.4`, while an apex record, an `ip6.arpa` zone, a partial name and an out-of-range octet all yield `null`.

What only a real `plan` against Azure exercises:

- That the zone exists, is in that resource group, and has a virtual-network link.
- That no other PTR record set already occupies this name.
- The computed `fqdn`.

⚠️ **A short error list is not proof a check is missing.** Terraform skips a validation whose referenced variable has already failed, so fix the first fault and re-run before concluding a rule is absent.

---

## 💬 Example Output

```console
$ terraform output
id            = "/subscriptions/.../resourceGroups/rg-network-prod/providers/Microsoft.Network/privateDnsZones/10.in-addr.arpa/PTR/4.0.20"
name          = "4.0.20"
zone_name     = "10.in-addr.arpa"
fqdn          = "4.0.20.10.in-addr.arpa."
expected_fqdn = "4.0.20.10.in-addr.arpa."
records       = toset(["host1.internal.contoso.com"])
record_count  = 1
resolves_to_a_single_name = true
is_in_a_reverse_lookup_zone = true
is_in_an_ipv4_reverse_zone  = true
is_in_an_ipv6_reverse_zone  = false
reverse_lookup_address      = "10.20.0.4"
address_is_reconstructable  = true
ttl           = 3600
ttl_is_one    = false
accepts_no_credential = true
```

---

## 🔍 Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| The record applies and no reverse lookup returns it | The zone is not a reverse-lookup zone | Check `is_in_a_reverse_lookup_zone`; create the record in an `in-addr.arpa` or `ip6.arpa` zone |
| A reverse lookup returns an address instead of a name | `records` was filled with the address and `name` with the hostname | The two are inverted. See `a_ptr_records_payload_is_a_hostname_and_its_name_is_the_address` |
| `An entry in records is an IPv4 address` | The inversion above, caught at plan time | Put the hostname in `records` and the reversed address in `name` |
| `reverse_lookup_address` is `null` | An `ip6.arpa` zone, an apex record, a partial name, or an out-of-range octet | Not an error. Check `address_is_reconstructable` and read the zone and name together |
| The reconstructed address is not the host you meant | An octet is transposed in `name` | Compare against the forward A record — the end-to-end example shows the `check` |
| `Unsupported argument: private_dns_zone_id` | You followed the currently published documentation, which describes the next major version | Pass `zone_name` **and** `resource_group_name` |
| `ttl must be a whole number of seconds between 1 and 2147483647` | `ttl = 0`, which the CNAME module accepts | Use `1`. The lower bound genuinely differs by record type |
| Hostnames you did not touch disappeared | A write replaces the whole set | List every intended name. See `a_write_replaces_the_whole_record_set` |
| A 25-entry set was rejected by the A-record module and accepted here | The A record caps at 20; this type has no cap | Expected. See `there_is_no_cap_on_this_record_set` |
| The zone module's `number_of_record_sets` changed | Azure counts record sets | Expected, not drift |
| A capitalisation-only change to `resource_group_name` shows no diff | The provider suppresses case diffs on that field | Expected, not drift |

---

## 🔗 Related Docs

- [`azurerm_private_dns_ptr_record`](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs/resources/private_dns_ptr_record) — ⚠️ the published page describes the next major version's argument set
- [Azure Private DNS overview](https://learn.microsoft.com/azure/dns/private-dns-overview)
- [Overview of reverse DNS and support in Azure](https://learn.microsoft.com/azure/dns/dns-reverse-dns-overview)
- [RFC 1035 — Domain Names, Implementation and Specification](https://datatracker.ietf.org/doc/html/rfc1035)
- Sibling modules: `terraform-azurerm-private-dns-zone`, `terraform-azurerm-private-dns-a-record`, `terraform-azurerm-private-dns-aaaa-record`, `terraform-azurerm-private-dns-cname-record`, `terraform-azurerm-private-dns-mx-record`, `terraform-azurerm-private-dns-srv-record`, `terraform-azurerm-private-dns-txt-record`
- This module's [`SCOPE.md`](./SCOPE.md)

---

> 💙 *"Infrastructure as Code should be standardized, consistent, and secure."*
