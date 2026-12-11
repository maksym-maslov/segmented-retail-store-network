# Technical Specification: Design and Configuration of a Segmented Retail Store Network Based on MikroTik

## 1. General Information
- **Project Name:** Segmented Retail Store Network.
- **Implementation Environment:** GNS3 and MikroTik CHR.
- **Objective:** Design, build, configure, and test a resilient and secure retail store network featuring physical segmentation into 4 zones, core network services (DHCP, static leases, DNS, NAT), firewall security policies, and bandwidth limiting.

## 2. Business Scenario
A retail store is transitioning to a centralized network infrastructure based on MikroTik. The primary business requirements are uninterrupted operation of the point-of-sale (POS) and video surveillance systems, complete isolation of guest traffic from the commercial network, and stable internet access even during peak loads.

The network must be physically segmented into 4 independent zones:
- **Administrative Zone:** Workstations for management and accounting, along with a local inventory server.
- **Retail & POS Zone:** Point-of-sale terminals and network printers (fiscal printer and label printer).
- **Video Surveillance (CCTV):** An isolated segment for the network video recorder (NVR) and IP cameras.
- **Guest Zone:** A dedicated segment for store visitors with internet-only access and bandwidth throttling.

The router must be protected against unauthorized access, with administrative management restricted exclusively to trusted addresses.

## 3. Topology and Equipment Requirements

### 3.1. Logical Structure
The central node is the `R1-Shop-Core` router, connected to the external network via a `Cloud` node. The router divides the local infrastructure into 4 independent Layer 3 segments:
1. **Administrative Zone:** Implemented via a software bridge combining ports for direct connection of the manager's PC, accountant's PC, and inventory server.
2. **Retail & POS Zone:** Connected via an unmanaged switch (`SW-POS`) aggregating POS terminals and printers.
3. **Video Surveillance:** Connected via an unmanaged switch (`SW-CCTV`) aggregating the NVR and IP cameras.
4. **Guest Zone:** Connected via an unmanaged switch (`SW-Guest`) serving visitor client devices.

### 3.2. Equipment List
**Network Equipment and External Link:**
- MikroTik CHR Router (`R1-Shop-Core`).
- GNS3 External Network Node `Cloud` (`ISP-WAN`).
- GNS3 Unmanaged `Ethernet switch` nodes (`SW-POS`, `SW-CCTV`, `SW-Guest`).

**End Devices:**
- Administrative Zone: `Manager-PC`, `Accountant-PC`, `SRV-Inventory`.
- Retail & POS Zone: `POS-1`, `POS-2`, `Printer-Fiscal`, `Printer-Labels`.
- Video Surveillance: `NVR-Security`, `Cam-Hall`, `Cam-POS`, `Cam-Storage`.
- Guest Zone: `Guest-Phone-1`, `Guest-Phone-2`.

## 4. IP Addressing Plan
All local segments use a `/24` (`255.255.255.0`) subnet mask:
- **WAN (`ether1`):** Dynamic IP address assigned by `ISP-WAN`.
- **Administrative Zone (`bridge-office`):** `192.168.10.0/24`
- **Retail & POS Zone (`ether5`):** `192.168.20.0/24`
- **Video Surveillance (`ether6`):** `192.168.30.0/24`
- **Guest Zone (`ether7`):** `192.168.50.0/24`

| Device | Segment / Interface | Addressing Type | IPv4 Address | Subnet Mask | Default Gateway | DNS Server |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| `R1-Shop-Core` | WAN (`ether1`) | DHCP Client | Auto (ISP) | Auto | Auto | `8.8.8.8`, `1.1.1.1` |
| `R1-Shop-Core` | Administrative Zone (`bridge-office`) | Static | `192.168.10.1` | `255.255.255.0` | — | — |
| `R1-Shop-Core` | Retail & POS Zone (`ether5`) | Static | `192.168.20.1` | `255.255.255.0` | — | — |
| `R1-Shop-Core` | Video Surveillance (`ether6`) | Static | `192.168.30.1` | `255.255.255.0` | — | — |
| `R1-Shop-Core` | Guest Zone (`ether7`) | Static | `192.168.50.1` | `255.255.255.0` | — | — |
| `SRV-Inventory` | Administrative Zone (`ether4`) | Static (DHCP) | `192.168.10.10` | `255.255.255.0` | `192.168.10.1` | `192.168.10.1` |
| `Manager-PC` | Administrative Zone (`ether2`) | Static (DHCP) | `192.168.10.20` | `255.255.255.0` | `192.168.10.1` | `192.168.10.1` |
| `Accountant-PC` | Administrative Zone (`ether3`) | Dynamic (DHCP) | `192.168.10.30`–`.50` | `255.255.255.0` | `192.168.10.1` | `192.168.10.1` |
| `Printer-Fiscal` | Retail & POS Zone (`SW-POS`) | Static (DHCP) | `192.168.20.10` | `255.255.255.0` | `192.168.20.1` | `192.168.20.1` |
| `Printer-Labels` | Retail & POS Zone (`SW-POS`) | Static (DHCP) | `192.168.20.11` | `255.255.255.0` | `192.168.20.1` | `192.168.20.1` |
| `POS-1`, `POS-2` | Retail & POS Zone (`SW-POS`) | Static (DHCP) | `192.168.20.21`, `.22` | `255.255.255.0` | `192.168.20.1` | `192.168.20.1` |
| `NVR-Security` | Video Surveillance (`SW-CCTV`) | Static (DHCP) | `192.168.30.10` | `255.255.255.0` | `192.168.30.1` | `192.168.30.1` |
| `Cam-Hall`, `POS`, `Storage` | Video Surveillance (`SW-CCTV`) | Static (DHCP) | `192.168.30.21`–`.23` | `255.255.255.0` | `192.168.30.1` | `192.168.30.1` |
| `Guest-Phone-1..2` | Guest Zone (`SW-Guest`) | Dynamic (DHCP) | `192.168.50.10`–`.100` | `255.255.255.0` | `192.168.50.1` | `8.8.8.8`, `1.1.1.1` |

## 5. Functional Requirements

### 5.1. Basic MikroTik RouterOS Configuration (`R1-Shop-Core`)
- Set the system identity to `R1-Shop-Core`.
- Add descriptive comments to all physical and logical interfaces according to their roles.
- Create the `bridge-office` software bridge.

### 5.2. Network Services (DHCP, DNS, NAT)
- **DHCP Servers:** Configure 4 separate DHCP servers—one per subnet—with corresponding address pools.
- **Static DHCP Leases:** Bind permanent IP addresses to MAC addresses for all critical equipment as specified in Section 4 (`SRV-Inventory`, `Manager-PC`, both POS terminals, both printers, `NVR-Security`, and all IP cameras).
- **NAT:** Configure network address translation to provide internet access for local segments.
- **Local DNS:** Enable remote DNS request handling, configure upstream servers (`8.8.8.8`, `1.1.1.1`), and create the following static records:
  - `inventory.shop.local` → `192.168.10.10`
  - `fiscal.shop.local` → `192.168.20.10`
  - `labels.shop.local` → `192.168.20.11`
  - `nvr.shop.local` → `192.168.30.10`
- Configure the guest DHCP server to distribute external DNS servers (`8.8.8.8`, `1.1.1.1`) directly to prevent disclosure of internal domain names.

### 5.3. Security Policy and Firewall
- **Accounts and Services:**
  - Create a new administrator account (`netadmin`) with a strong password and full privileges; disable the default `admin` account.
  - Disable insecure or unnecessary services (`telnet`, `ftp`, `www`, `api`, `api-ssl`), leaving only `winbox` and `ssh` enabled.
- **Inter-Segment Access Matrix (`forward` chain):**
  - **Guest Zone:** Deny access to all internal subnets. Allow internet access only.
  - **Retail & POS Zone:** Allow access to `SRV-Inventory` and the internet; deny access to the video surveillance segment and other administrative workstations.
  - **Video Surveillance:** Allow access from `Manager-PC` to `NVR-Security`; deny traffic initiated from the camera segment to the administrative and POS zones.
- **Router Protection (`input` chain):**
  - Deny access to the router itself (WinBox, SSH, ICMP) from the guest and video surveillance zones.
  - Allow router management from `Manager-PC` and the host management subnet.

### 5.4. Traffic Management (QoS)
- Configure a bandwidth limit for the guest subnet of **5 Mbps upload and 5 Mbps download** to ensure guest traffic does not impact POS terminals or administrative operations.

## 6. Acceptance Criteria and Verification
The project is considered complete when all of the following criteria are verified:
- **IP Configuration:** All clients receive the correct IP addresses, gateways, and DNS settings according to Section 4; critical devices hold active static leases.
- **Local and External DNS:** `POS-1` successfully verifies ICMP reachability for `fiscal.shop.local`, `inventory.shop.local`, and `google.com`. `Guest-Phone-1` can reach `google.com`, while `inventory.shop.local` fails to resolve.
- **Isolation Verification (Firewall):**
  - `Guest-Phone-1` has internet access (`8.8.8.8`) but receives no ICMP replies from `192.168.10.10`, `192.168.20.21`, `192.168.30.10`, or `192.168.50.1`.
  - `POS-1` can reach `192.168.10.10` (`SRV-Inventory`) but cannot reach `192.168.30.10` (`NVR-Security`).
  - `Manager-PC` successfully verifies reachability to `nvr.shop.local` (`192.168.30.10`), whereas `Accountant-PC` is denied access to `NVR-Security`.
- **Security and Monitoring:** Login via the `admin` account is disabled; login via `netadmin` succeeds; packet counters on firewall rules and bandwidth queues actively record traffic.

## 7. Troubleshooting Scenarios
After deploying the network, 5 faults must be independently simulated, diagnosed, and resolved (documented in the format: *Symptom → Diagnostic Method → Root Cause → Resolution*):
1. **Incident #1 (POS Printing Failure):** In the morning following an equipment reboot, both POS terminals lose connectivity to the fiscal printer via `fiscal.shop.local`, while `inventory.shop.local` and internet access remain operational.
2. **Incident #2 (Loss of Camera Access):** The store manager on `Manager-PC` cannot connect to `NVR-Security`, even though the IP cameras communicate with the NVR within their subnet and the manager retains access to the inventory server and the internet.
3. **Incident #3 (Guest Zone Connectivity Issue):** Visitors report that their smartphones receive IP addresses on the guest network, but no websites load by domain name. Internet access in the POS and administrative zones works normally.
4. **Incident #4 (Inter-Zone Traffic Leak):** During a security audit, a guest smartphone (`Guest-Phone-1`) successfully receives ICMP replies from `Accountant-PC` in the administrative zone, despite a drop rule being present in the firewall.
5. **Incident #5 (Administrative Lockout):** After hardening the router's security rules, the system administrator loses the ability to connect to `R1-Shop-Core` via WinBox, while internet access and all internal store services continue to operate normally.

## 8. Project Scope Limitations
The following features are intentionally out of scope for this project:
- Logical segmentation using 802.1Q VLANs and trunk ports;
- IPv6 addressing and routing;
- Dynamic routing protocols (OSPF, BGP) and WAN failover (Dual-WAN);
- VPN tunnels (WireGuard, IPsec) for remote office access;
- Configuration of physical wireless modules / CAPsMAN (the wireless guest zone is emulated using a switch and VPCS).

## 9. Deliverables
- GNS3 project file.
- Screenshot of the completed topology with labeled zones, interfaces, and subnets.
- Full configuration export of the MikroTik router.
- Verification screenshots: DHCP lease table, firewall filter rules with packet counters, bandwidth queue settings, and reachability / IP configuration outputs from end nodes across each zone.
- Troubleshooting report detailing all 5 diagnostic and resolution scenarios.