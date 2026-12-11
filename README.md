[README.md](https://github.com/user-attachments/files/36195381/README.md)
# SOC home lab (VMware Workstation)

A self-contained security operations lab I built to practice detection and
analysis. Three VMs on an isolated network: a Security Onion sensor watching the
wire, a Kali attacker, and an Ubuntu victim running a deliberately vulnerable
version of Apache. I run attacks from Kali and confirm that Security Onion sees
them in Zeek, Suricata, and the Elastic stack.

Everything runs on one Windows host (64 GB RAM, 32 cores) in VMware Workstation
Pro.

## What's in the lab

| VM | Role | OS | IP | vCPU | RAM | Disk |
| --- | --- | --- | --- | --- | --- | --- |
| securityonion | Network monitoring (Standalone) | Security Onion 3.4 (Oracle Linux 9) | 10.0.50.10 (mgmt), sniffing NIC has no IP | 8 | 26 GB | 300 GB |
| victim-ubuntu | Target running Apache 2.4.49 | Ubuntu Server 24.04 | 10.0.50.20 | 2 | 4 GB | 40 GB |
| attacker-kali | Attacker | Kali Linux 2026.3 | 10.0.50.30 | 4 | 4 GB | 80 GB |

The three VMs use about 14 of 32 cores and 34 GB of 64 GB RAM, which leaves room
for the Windows host.

## Network design

All three VMs sit on one VMware NAT network, `VMnet1`, set to the subnet
`10.0.50.0/24`. On my host VMware had no `VMnet8`, so the lab uses `VMnet1`; each
VM's adapter is set to "Custom: Specific virtual network > VMnet1" rather than the
plain "NAT" option, which always points at `VMnet8`.

- `10.0.50.1` is the Windows host's own VMnet1 adapter. The browser reaches the
  Security Onion console from here.
- `10.0.50.2` is the VMware NAT device, used as gateway and DNS while the lab is
  online.
- Static addresses: `.10` Security Onion, `.20` victim, `.30` attacker.

Security Onion has two NICs on VMnet1: a management NIC at `10.0.50.10` and a
sniffing NIC with no IP that VMware mirrors all VMnet1 traffic to. The sniffing
NIC lands in the `bond0` interface during setup.

While I install and update software, the lab reaches the internet through the NAT
device. Once everything is in place, I switch `VMnet1` from NAT to Host-only,
which removes the internet path while the VMs keep talking to each other.

See [docs/architecture.md](docs/architecture.md) for the full layout.

## Build steps

### 1. Prepare the Windows host

- Confirm hardware virtualization is on (Task Manager > Performance > CPU >
  Virtualization: Enabled; AMD calls the BIOS setting SVM Mode).
- Install VMware Workstation Pro (free for personal use).
- Download the ISOs from their official sites and check each SHA256:
  Security Onion 3.4, Ubuntu Server 24.04, Kali Linux 2026.3 Installer (64-bit).

### 2. Configure the NAT network

In Edit > Virtual Network Editor > Change Settings, select the NAT network
(`VMnet1` on my host), set Subnet IP `10.0.50.0` and mask `255.255.255.0`, keep
the host virtual adapter and local DHCP service on, and confirm the NAT gateway is
`10.0.50.2`.

DNS note: the NAT device at `10.0.50.2` is meant to relay DNS, but on my host it
did not answer. Every VM ended up with DNS set to `8.8.8.8` instead. If a VM can
ping `8.8.8.8` but cannot resolve names, that is the fix.

### 3. Ubuntu victim with vulnerable Apache 2.4.49

Ubuntu's packaged Apache is patched, so I build 2.4.49 from source. The config
turns on the path-traversal conditions for CVE-2021-41773 (and the RCE variant
when CGI is enabled). This VM is never connected to any network but the lab.

Config files:
- [configs/httpd.conf.snippet](configs/httpd.conf.snippet) — the three edits
- [configs/apache2449.service](configs/apache2449.service) — systemd unit
- [configs/netplan-victim.yaml](configs/netplan-victim.yaml) — static IP

### 4. Kali attacker

Install Kali, set a static IP with `nmcli`
([configs/kali-static-ip.sh](configs/kali-static-ip.sh)), update, and confirm the
tools (`nmap`, `msfconsole`, `hydra`, `curl`). Kali ships with SSH and PostgreSQL
off; Metasploit's database needs `sudo msfdb init` once.

### 5. Security Onion

Create the VM with two VMnet1 adapters, run the ISO installer, then the setup
wizard: Standalone, static management IP `10.0.50.10/24`, gateway `10.0.50.2`,
monitor interface = the second NIC only, web access allowed from `10.0.50.1`.
Setup takes 20 to 45 minutes and ends at `https://10.0.50.10`.

Note: `so-firewall` was removed in Security Onion 3. Allow analyst hosts through
Administration > Configuration > firewall > hostgroups instead.

### 6. Verify

From Kali, confirm reachability and the vulnerable version:

```bash
ping -c 3 10.0.50.20
nmap -sV -p 80 10.0.50.20     # Apache httpd 2.4.49
```

On Security Onion, confirm the sniffing NIC sees the traffic:

```bash
sudo tcpdump -i bond0 -nn -c 20 host 10.0.50.30 and host 10.0.50.20
```

### 7. Isolate the lab

In the Virtual Network Editor, change `VMnet1` from NAT to Host-only, keeping the
subnet and the host virtual adapter. The VMs keep their static IPs and still reach
each other, the host still reaches them at `10.0.50.1`, and there is no path to
the internet. Switch back to NAT when you need updates.

## Detections tested

Full commands and expected results are in
[attacks/test-detections.md](attacks/test-detections.md). What I ran and
confirmed in Security Onion:

- Port and service scan with `nmap`.
- SSH brute force with `hydra` against a known username.
- Apache path traversal (CVE-2021-41773) with `curl`.
- ICMP between attacker and victim.

Each showed up in Dashboards and raised Suricata alerts. I also installed the
Elastic Agent on the victim through the SOC Downloads page, so endpoint logs (the
victim's auth log) arrive alongside the network data. That let me pivot from a
network alert to the actual failed SSH logins, which the NIDS can't read inside
the encrypted session.

## Notes from the build

A few things that cost me time and might save yours:

- Set every VM adapter to Custom > VMnet1, not plain NAT, when the host has no
  VMnet8. Plain NAT leaves the NIC with no carrier.
- If DNS fails but `ping 8.8.8.8` works, set the VM's DNS to `8.8.8.8`.
- Security Onion setup fails partway if it can't resolve its repo during the sync
  step. Fix DNS first, then rerun setup.

## Disclaimer

This lab runs intentionally vulnerable software for learning. Keep it on an
isolated network. Do not expose any of these VMs to the internet or to a network
you do not own. The attack commands are for use against the victim VM in this lab
only.
