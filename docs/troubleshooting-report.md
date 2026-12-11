# Troubleshooting Report

---

## Incident #1: POS Printing Failure (`fiscal.shop.local`)

### Symptom
In the morning following an equipment reboot, both POS terminals (`POS-1`, `POS-2`) lost connectivity to the fiscal printer via its domain name (`fiscal.shop.local`). Access to the inventory server (`inventory.shop.local`) and internet connectivity on the POS terminals remained operational.

### Diagnostic Method
1. Since the issue affected both terminals, `POS-1` was selected for initial diagnostics.
2. Reachability to the printer was tested by hostname (`ping fiscal.shop.local -c 2`). The DNS server correctly resolved the hostname to `192.168.20.10`, but ICMP requests timed out (`timeout`). This confirmed DNS functionality and isolated the issue to IP addressing or connectivity with the printer.
3. According to the network documentation, `Printer-Fiscal` must receive a fixed IP address of `192.168.20.10` via a static DHCP lease.
4. Connected to `R1-Shop-Core` via WinBox and inspected `IP → DHCP Server → Leases` (`/ip dhcp-server lease print`).
5. Observed that `Printer-Fiscal` had received `192.168.20.100`, which did not match the static DNS record (`192.168.20.10`).

### Root Cause
IP address mismatch between the fiscal printer (`192.168.20.100`) and the static DNS record `fiscal.shop.local` (`192.168.20.10`) caused by an incorrect static lease entry in `DHCP Leases` after the equipment reboot.

### Resolution
1. Updated the static DHCP lease for `Printer-Fiscal` in WinBox (`IP → DHCP Server → Leases`) to the correct IP address `192.168.20.10` (CLI):
   ```routeros
   /ip dhcp-server lease set [find comment="Printer-Fiscal"] address=192.168.20.10 disabled=no
   ```
2. Forced a DHCP lease renewal (`ip dhcp`) on `Printer-Fiscal` to apply `192.168.20.10`.
3. **Verification:**
   - Running `show ip` on `Printer-Fiscal` confirmed the address `192.168.20.10/24` with gateway `192.168.20.1`.
   - Re-running `ping fiscal.shop.local -c 2` from `POS-1` successfully resolved the hostname to `192.168.20.10` and received replies (`0% loss`).

---

## Incident #2: Loss of Manager Access to NVR (`NVR-Security`)

### Symptom
The store manager on `Manager-PC` (`192.168.10.20`) cannot connect to the network video recorder `NVR-Security` (`192.168.30.10`). Meanwhile, the IP cameras communicate with the NVR within their subnet (`192.168.30.0/24`), and `Manager-PC` retains access to `SRV-Inventory` and the internet.

### Diagnostic Method
1. Since `Manager-PC` has internet access and reaches `SRV-Inventory`, and the cameras reach `NVR-Security`, IP addressing, default gateway, and basic routing issues on both hosts were ruled out.
2. Tested connectivity from `Manager-PC` by hostname (`ping nvr.shop.local -c 2`). DNS resolved the hostname to `192.168.30.10`, but ICMP packets timed out (`timeout`), confirming that traffic was being blocked by a security policy.
3. Connected to `R1-Shop-Core` via WinBox and opened `IP → Firewall → Filter Rules` (`/ip firewall filter print stats`), sorted by execution order (`#`).
4. Analysis of the `forward` chain revealed rule shadowing: the broad drop rule `Prohibit bridge-office to SW-CCTV` (`in-interface=bridge-office`, `out-interface=ether6`, `action=drop`) was positioned **above** the specific allow rule `Allow Manager-PC to NVR-Security` (`src-address=192.168.10.20`, `dst-address=192.168.30.10`, `action=accept`).
5. Packet counters confirmed that ICMP requests from `Manager-PC` were matched and dropped by the `drop` rule before reaching the exception rule below.

### Root Cause
Incorrect rule ordering in the `forward` chain on `R1-Shop-Core`: the broad rule denying traffic from `bridge-office` to the CCTV zone (`ether6`) shadowed the specific exception rule for `Manager-PC` (`192.168.10.20`).

### Resolution
1. Moved `Allow Manager-PC to NVR-Security` above `Prohibit bridge-office to SW-CCTV` in WinBox (`IP → Firewall → Filter Rules`) (CLI):
   ```routeros
   /ip firewall filter move [find comment="Allow Manager-PC to NVR-Security"] destination=[find comment="Prohibit bridge-office to SW-CCTV"]
   ```
2. **Verification:**
   - Re-running `ping nvr.shop.local -c 2` from `Manager-PC` succeeded (`0% loss`).
   - Packet counters in `Filter Rules` incremented on `Allow Manager-PC to NVR-Security` and `Allow established/related forward`.
   - A control test (`ping 192.168.30.10 -c 2`) from `Accountant-PC` (`192.168.10.50`) continued to time out, confirming isolation for the rest of the administrative zone.

---

## Incident #3: DNS Resolution Failure in the Guest Zone

### Symptom
Visitors in the guest zone (`192.168.50.0/24`) report that their smartphones connect to the network and receive IP addresses, but no websites load by domain name. Internet access in the POS and administrative zones works without interruption.

### Diagnostic Method
1. Since internet access worked in other segments, a global `ISP-WAN` outage was ruled out. `Guest-Phone-1` was selected for diagnostics.
2. Tested connectivity by domain name (`ping google.com -c 2`), which returned `Cannot resolve google.com`. However, `ping 8.8.8.8 -c 2` succeeded (`0% loss`), confirming functional NAT and routing while isolating the issue to DNS.
3. Running `show ip` on `Guest-Phone-1` revealed that the device had received the local gateway (`192.168.50.1`) as its DNS server.
4. Inspected `IP → DHCP Server → Networks` for `192.168.50.0/24` on `R1-Shop-Core` (`/ip dhcp-server network print`) and confirmed that `DNS Servers` was erroneously set to `192.168.50.1`.
5. Checking counters in `IP → Firewall → Filter Rules` showed incrementing dropped packets on `Drop input from Guest` (`chain=input`, `in-interface=ether7`, `action=drop`), which blocks all guest traffic destined for the router itself, including DNS queries.

### Root Cause
Misconfigured DNS server in the DHCP network settings for `192.168.50.0/24`: instead of public DNS servers (`1.1.1.1`, `8.8.8.8`), guest clients were assigned the local gateway (`192.168.50.1`), which is blocked by the `input` chain security policy.

### Resolution
1. Updated `DNS Servers` for `192.168.50.0/24` in WinBox (`IP → DHCP Server → Networks`) to `1.1.1.1` and `8.8.8.8` (CLI):
   ```routeros
   /ip dhcp-server network set [find address="192.168.50.0/24"] dns-server=1.1.1.1,8.8.8.8
   ```
2. Renewed the DHCP lease (`ip dhcp`) on `Guest-Phone-1` to apply the updated DNS settings.
3. **Verification:**
   - Running `show ip` on `Guest-Phone-1` confirmed `DNS: 1.1.1.1 8.8.8.8`.
   - Re-running `ping google.com -c 2` resolved the domain name and received replies (`0% loss`).
   - Control tests confirmed that `ping inventory.shop.local -c 2` returned `Cannot resolve` and `ping 192.168.50.1 -c 2` timed out, verifying guest zone isolation.

---

## Incident #4: Traffic Leak from the Guest Zone to the Administrative Zone

### Symptom
During a security audit, a guest client (`Guest-Phone-1`, `192.168.50.0/24`) successfully received ICMP replies from `Accountant-PC` (`192.168.10.50`) in the administrative zone, despite an active firewall drop rule.

### Diagnostic Method
1. Per the security policy, the guest zone (`ether7`) must be completely isolated from all internal segments and restricted to internet access (`ether1`) only.
2. Reproduced the issue from `Guest-Phone-1` (`ping 192.168.10.50 -c 2`) and tested reachability to `Manager-PC` (`ping 192.168.10.20 -c 2`). Both tests succeeded (`0% loss`), confirming a complete lack of guest isolation.
3. Opened `IP → Firewall → Filter Rules` on `R1-Shop-Core` (`/ip firewall filter print stats`).
4. Observed that the packet counter for `Prohibit SW-Guest to all except ISP-WAN` (`chain=forward`, `out-interface=!ether1`, `action=drop`) did not increment during traffic generation from `Guest-Phone-1`.
5. Inspecting the rule parameters revealed an error in `In. Interface`: `ether6` (the `SW-CCTV` interface) was configured instead of `ether7` (the guest zone interface).

### Root Cause
Incorrect incoming interface (`in-interface=ether6` instead of `ether7`) in the `Prohibit SW-Guest to all except ISP-WAN` rule within the `forward` chain, allowing guest traffic to bypass the filter and route into internal subnets.

### Resolution
1. Changed `In. Interface` from `ether6` to `ether7` on `Prohibit SW-Guest to all except ISP-WAN` in WinBox (`IP → Firewall → Filter Rules`) (CLI):
   ```routeros
   /ip firewall filter set [find comment="Prohibit SW-Guest to all except ISP-WAN"] in-interface=ether7
   ```
2. **Verification:**
   - Re-running `ping 192.168.10.50 -c 2` (`Accountant-PC`) and `ping 192.168.10.20 -c 2` (`Manager-PC`) from `Guest-Phone-1` timed out (`timeout`).
   - The packet counter on `Prohibit SW-Guest to all except ISP-WAN` began incrementing for blocked packets.
   - A control test (`ping google.com -c 2`) from `Guest-Phone-1` succeeded (`0% loss`), confirming uninterrupted guest internet access.

---

## Incident #5: Administrative Lockout from the Router (`WinBox`)

### Symptom
After hardening security rules on the router, the system administrator lost the ability to connect to `R1-Shop-Core` via `WinBox` (`ERROR: could not connect`). Internet access and all internal store services (POS, printers, CCTV) continued to operate normally.

### Diagnostic Method
1. Since transit traffic (`forward`) across all segments remained unaffected and only router management was blocked, the issue was isolated to the firewall `input` chain or system service restrictions (`IP → Services`).
2. Due to the lack of network access, established an Out-of-Band (OOB) connection to `R1-Shop-Core` via the serial console and authenticated.
3. Verified the `input` chain firewall rules:
   ```routeros
   /ip firewall filter print where chain=input
   ```
   All management allow rules (`Allow management from GNS3 Host`, `Allow management from Manager-PC`) were active and properly ordered above `Drop WinBox/SSH from others`.
4. Checked the status and address restrictions of management services:
   ```routeros
   /ip service print
   ```
5. Observed that the `winbox` service (port `8291`) was enabled, but `ADDRESS` (`Available From`) was restricted solely to `192.168.10.20/32` (`Manager-PC`). The administrative host subnet on `ether1` was omitted from the allowed list.

### Root Cause
Overly restrictive `Available From` (`address`) setting on the `winbox` service (`IP → Services`): connections were permitted only from `192.168.10.20/32`, blocking administrative access from the management host on `ether1`.

### Resolution
1. Removed the service-level address restriction on `winbox` via the `R1-Shop-Core` console, delegating access control to the firewall (alternatively, explicitly add the `ether1` management subnet):
   ```routeros
   /ip service set winbox address=""
   ```
2. **Verification:**
   - Running `/ip service print` confirmed the updated `ADDRESS` field for the `winbox` service.
   - Reconnecting to `R1-Shop-Core` via `WinBox` succeeded.
   - The firewall policy (`Drop WinBox/SSH from others`) continued to block unauthorized management attempts from untrusted zones.