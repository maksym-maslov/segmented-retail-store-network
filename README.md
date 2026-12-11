# Segmented Retail Store Network (MikroTik RouterOS / GNS3)

🇬🇧 English | 🇺🇦 [Українська версія](README.uk.md)

![MikroTik RouterOS](https://img.shields.io/badge/MikroTik-RouterOS-293239?style=flat-square)
![GNS3](https://img.shields.io/badge/Lab-GNS3-0078D4?style=flat-square)
![License: MIT](https://img.shields.io/badge/License-MIT-green?style=flat-square)

A practical project demonstrating the design, segmentation, security hardening, and troubleshooting of a retail store network based on **MikroTik RouterOS (CHR)** in **GNS3**. The architecture implements physical separation into four independent security zones (**Administrative Zone, Retail & POS Zone, Video Surveillance, Guest Zone**) with configured **Bridge, DHCP + Static Leases, local DNS, NAT (Masquerade), Stateful Firewall (`input`/`forward`), and QoS (`Simple Queues`)**.

The full business scenario and technical requirements are available in the specification: **[docs/technical-specification.md](docs/technical-specification.md)**.

## Network Topology

![Network Topology](images/retail-topology.png)

The network is built around a central **MikroTik CHR (`R1-Shop-Core`)** router connected to the upstream provider (`ISP-WAN` on `ether1`), handling routing and traffic filtering across four `/24` subnets:

- **Administrative Zone (`192.168.10.0/24`, `bridge-office` — `ether2`–`ether4`):** manager workstation (`Manager-PC`), accountant PC (`Accountant-PC`), and inventory server (`SRV-Inventory`).
- **Retail & POS Zone (`192.168.20.0/24`, `ether5` → `SW-POS`):** two point-of-sale terminals (`POS-1`, `POS-2`), fiscal printer (`Printer-Fiscal`), and label printer (`Printer-Labels`).
- **Video Surveillance (`192.168.30.0/24`, `ether6` → `SW-CCTV`):** network video recorder (`NVR-Security`) and three IP cameras (`Cam-Hall`, `Cam-POS`, `Cam-Storage`).
- **Guest Zone (`192.168.50.0/24`, `ether7` → `SW-Guest`):** isolated segment for visitor smartphones (`Guest-Phone-1`, `Guest-Phone-2`) with bandwidth limited to `5 Mbps`.

## IP Addressing Plan

| Device | Interface / Zone | IP Address | Mask | Default Gateway | DNS | Role |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **R1-Shop-Core** | `ether1` (WAN) | DHCP Client | — | ISP | ISP | Internet uplink (NAT) |
| **R1-Shop-Core** | `bridge-office` (`ether2`–`ether4`) | `192.168.10.1` | `/24` | — | — | Administrative zone gateway & DNS |
| **R1-Shop-Core** | `ether5` (Retail) | `192.168.20.1` | `/24` | — | — | Retail & POS zone gateway & DNS |
| **R1-Shop-Core** | `ether6` (CCTV) | `192.168.30.1` | `/24` | — | — | Video surveillance gateway & DNS |
| **R1-Shop-Core** | `ether7` (Guest) | `192.168.50.1` | `/24` | — | — | Guest zone gateway |
| **SRV-Inventory** | `bridge-office` (`ether4`) | `192.168.10.10` *(Static)* | `/24` | `192.168.10.1` | `192.168.10.1` | Inventory server (`inventory.shop.local`) |
| **Manager-PC** | `bridge-office` (`ether2`) | `192.168.10.20` *(Static)* | `/24` | `192.168.10.1` | `192.168.10.1` | Manager workstation (NVR & WinBox access) |
| **Accountant-PC** | `bridge-office` (`ether3`) | `192.168.10.50` *(DHCP)* | `/24` | `192.168.10.1` | `192.168.10.1` | Accountant workstation |
| **Printer-Fiscal** | `SW-POS` (`ether5`) | `192.168.20.10` *(Static)* | `/24` | `192.168.20.1` | `192.168.20.1` | Fiscal printer (`fiscal.shop.local`) |
| **Printer-Labels** | `SW-POS` (`ether5`) | `192.168.20.11` *(Static)* | `/24` | `192.168.20.1` | `192.168.20.1` | Label printer (`labels.shop.local`) |
| **POS-1 / POS-2** | `SW-POS` (`ether5`) | `192.168.20.21`–`.22` *(Static)* | `/24` | `192.168.20.1` | `192.168.20.1` | Point-of-sale terminals |
| **NVR-Security** | `SW-CCTV` (`ether6`) | `192.168.30.10` *(Static)* | `/24` | `192.168.30.1` | `192.168.30.1` | Network video recorder (`nvr.shop.local`) |
| **Cam-Hall / POS / Storage** | `SW-CCTV` (`ether6`) | `192.168.30.21`–`.23` *(Static)* | `/24` | `192.168.30.1` | `192.168.30.1` | IP surveillance cameras |
| **Guest-Phone-1 / 2** | `SW-Guest` (`ether7`) | `192.168.50.x` *(DHCP)* | `/24` | `192.168.50.1` | `1.1.1.1`, `8.8.8.8` | Visitor smartphones |

## Implemented Configuration

- **Segmentation & Addressing:** Physical zone isolation per interface (`ether5`, `ether6`, `ether7`), administrative zone ports combined into the `bridge-office` software bridge (`ether2`–`ether4`), and 4 independent DHCP servers with `Static Leases` for 10 critical hosts.
- **DNS & NAT:** Configured `srcnat` (`masquerade`) on `ether1`, enabled caching DNS (`Allow Remote Requests`) with local static records (`*.shop.local`) for internal zones; the guest network receives external public DNS (`1.1.1.1`, `8.8.8.8`) directly.
- **Security Policy (Stateful Firewall):**
  - *`forward` chain:* Allows `established/related` traffic; isolates guest and CCTV zones from all internal segments; restricts the POS zone (`SW-POS`) to `SRV-Inventory` (`192.168.10.10`) and the internet only; permits access to `NVR-Security` (`192.168.30.10`) exclusively from `Manager-PC` (`192.168.10.20`).
  - *`input` chain:* Protects the router itself — management (`WinBox`/`SSH`) is allowed only from `GNS3 Host` (`ether1`) and `Manager-PC`, DNS is permitted for internal zones, and inbound requests from `Guest` and `CCTV` are dropped.
- **Bandwidth Management (QoS):** Configured a `Simple Queue` (`guest-zone-limit`) for `192.168.50.0/24` with a `5M / 5M` (Upload / Download) limit.

> **Lab Security Note:** Management access via `ether1` is intentionally permitted to allow WinBox connections from the host PC within the GNS3 environment. In a production environment, inbound administrative traffic from the WAN interface is blocked, and management is performed via VPN or a dedicated management network.

## Network Verification

### 1. IP Address Assignment (DHCP Leases & `show ip`)
All 13 end devices successfully received their expected IP addresses, gateways, and DNS settings according to the specification (10 static leases and 3 dynamic leases).

![DHCP Leases](images/verification/dhcp-leases.png)
![VPCS Show IP](images/verification/vpcs-show-ip.png)

### 2. Inter-Segment Connectivity, DNS & Isolation (`ping`)
Verified local DNS resolution, internet access, granular allow rules (`POS-1 → SRV-Inventory`, `Manager-PC → NVR-Security`), and blocking of unauthorized paths (`Accountant-PC → NVR`, `POS-1 → NVR`, `Guest → LAN/Router`, `NVR → LAN/Router`).

![VPCS Ping Verification](images/verification/vpcs-ping.png)

### 3. Firewall Filter Rules (Packet Counters)
The `Filter Rules` table confirms active packet matching across both `accept` and `drop` rules in the `forward` and `input` chains.

![Firewall Filter Rules](images/verification/firewall-rules.png)

### 4. Guest Zone Bandwidth Limiting (`Simple Queue`)
Traffic generation from `Guest-Phone-1` confirms packets hitting the `guest-zone-limit` queue (`192.168.50.0/24`, `5M/5M` limit).

![Guest Simple Queue](images/verification/guest-simple-queue.png)

## Troubleshooting

Five common network incidents were simulated, diagnosed, and resolved as part of the project:

1. **Incident #1:** POS printing failure (`fiscal.shop.local`) — identified an IP address mismatch (`192.168.20.100` instead of `192.168.20.10`) caused by an incorrect static lease in `DHCP Leases`.
2. **Incident #2:** Loss of manager access to `NVR-Security` — identified firewall rule shadowing and moved the `accept` rule above the `drop` rule.
3. **Incident #3:** DNS resolution failure in the guest zone — `DHCP Networks` was issuing the local gateway `192.168.50.1` (blocked by the `input` chain); replaced with `1.1.1.1`, `8.8.8.8`.
4. **Incident #4:** Traffic leak from the guest zone to the administrative zone — fixed an incorrect `In. Interface` (`ether6` instead of `ether7`) in the firewall drop rule.
5. **Incident #5:** Administrative lockout from `R1-Shop-Core` via `WinBox` — performed Out-of-Band (OOB) console recovery and fixed the `Available From` restriction under `IP → Services`.

The full step-by-step report with diagnostic commands and verification results is available in **[docs/troubleshooting-report.md](docs/troubleshooting-report.md)**.

## How to Run the Lab

1. **Prerequisites:** [GNS3](https://www.gns3.com/), **MikroTik Cloud Hosted Router (CHR, RouterOS v7)** image, and **WinBox**.
2. **Deployment:**
   - Open `gns3/segmented-retail-store-network.gns3` in GNS3 and start all nodes.
   - Alternatively, import `configs/r1-shop-core-config.rsc` onto a clean MikroTik CHR instance.
3. **Credentials for `R1-Shop-Core`:**
   - **Username:** `netadmin`
   - **Password:** `ShopAdmin#2026!`
   - *(The default `admin` account is disabled for security reasons).*

## Repository Structure

```text
├── configs/
│   └── r1-shop-core-config.rsc
├── docs/
│   ├── technical-specification.md
│   ├── troubleshooting-report.md
│   └── uk/
│       ├── technical-specification.md
│       └── troubleshooting-report.md
├── gns3/
│   └── segmented-retail-store-network.gns3
├── images/
│   ├── retail-topology.png
│   └── verification/
│       ├── dhcp-leases.png
│       ├── firewall-rules.png
│       ├── guest-simple-queue.png
│       ├── vpcs-ping.png
│       └── vpcs-show-ip.png
├── LICENSE
├── README.md
└── README.uk.md
```