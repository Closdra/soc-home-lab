# Architecture

## Diagram

```
                Windows host
         (browser + VMnet1 adapter 10.0.50.1)
                      |
        VMnet1 NAT network 10.0.50.0/24
        (NAT device 10.0.50.2: gateway + DNS,
         switched to Host-only once installs are done)
                      |
   -------------------------------------------------
   |                  |                            |
 securityonion     victim-ubuntu              attacker-kali
 mgmt 10.0.50.10   10.0.50.20                 10.0.50.30
 sniff NIC (bond0) Apache 2.4.49              Kali 2026.3
 no IP, sees all   (CVE-2021-41773)           nmap/hydra/msf
```

Attack traffic from the attacker to the victim crosses VMnet1, where the Security
Onion sniffing NIC sees it.

## Addresses

| Address | What |
| --- | --- |
| 10.0.50.1 | Windows host VMnet1 adapter |
| 10.0.50.2 | VMware NAT device (gateway, DNS) |
| 10.0.50.10 | Security Onion management NIC |
| 10.0.50.20 | Ubuntu victim |
| 10.0.50.30 | Kali attacker |
| 10.0.50.128-254 | DHCP pool (unused; all VMs are static) |

## Interfaces by VM

- securityonion: `ens160` management (10.0.50.10), `ens192` sniffing (no IP, in
  `bond0`).
- victim-ubuntu: `ens33` (10.0.50.20).
- attacker-kali: `eth0` (10.0.50.30).

Interface names vary by install; match the NICs by MAC address during Security
Onion setup rather than assuming the names.

## Isolation

Online state: `VMnet1` is NAT, VMs reach the internet through `10.0.50.2`.

Isolated state: `VMnet1` is Host-only. No internet path. VMs still reach each
other and the host still reaches them at `10.0.50.1`, so the Security Onion
console at `https://10.0.50.10` keeps working.
