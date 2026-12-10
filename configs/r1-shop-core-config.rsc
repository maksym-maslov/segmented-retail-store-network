# 2026-12-10 08:50:52 by RouterOS 7.24.6
# system id = ydLdc96zv7I
#
/interface bridge
add comment=bridge-office name=bridge-office
/interface ethernet
set [ find default-name=ether1 ] comment=ISP-WAN disable-running-check=no
set [ find default-name=ether2 ] comment=Manager-PC disable-running-check=no
set [ find default-name=ether3 ] comment=Accountant-PC disable-running-check=\
    no
set [ find default-name=ether4 ] comment=SRV-Inventory disable-running-check=\
    no
set [ find default-name=ether5 ] comment=SW-POS disable-running-check=no
set [ find default-name=ether6 ] comment=SW-CCTV disable-running-check=no
set [ find default-name=ether7 ] comment=SW-Guest disable-running-check=no
set [ find default-name=ether8 ] disable-running-check=no
/ip pool
add name=dhcp_pool0 ranges=192.168.10.2-192.168.10.50
add name=dhcp_pool1 ranges=192.168.10.30-192.168.10.50
add name=dhcp_pool2 ranges=192.168.20.30-192.168.20.50
add name=dhcp_pool3 ranges=192.168.30.30-192.168.30.50
add name=dhcp_pool4 ranges=192.168.50.10-192.168.50.100
/ip dhcp-server
add address-pool=dhcp_pool1 comment=bridge-office interface=bridge-office \
    name=dhcp1
add address-pool=dhcp_pool2 comment=SW-POS interface=ether5 name=dhcp2
add address-pool=dhcp_pool3 comment=SW-CCTV interface=ether6 name=dhcp3
add address-pool=dhcp_pool4 comment=SW-Guest interface=ether7 name=dhcp4
/queue simple
add comment="Guest zone limit" max-limit=5M/5M name=guest-zone-limit target=\
    192.168.50.0/24
/interface bridge port
add bridge=bridge-office comment=Manager-PC interface=ether2
add bridge=bridge-office comment=Accountant-PC interface=ether3
add bridge=bridge-office comment=SRV-Inventory interface=ether4
/ip address
add address=192.168.10.1/24 comment=bridge-office interface=bridge-office \
    network=192.168.10.0
add address=192.168.20.1/24 comment=SW-POS interface=ether5 network=\
    192.168.20.0
add address=192.168.30.1/24 comment=SW-CCTV interface=ether6 network=\
    192.168.30.0
add address=192.168.50.1/24 comment=SW-Guest interface=ether7 network=\
    192.168.50.0
/ip dhcp-client
add interface=ether1 name=client1
/ip dhcp-server lease
add address=192.168.10.20 comment=Manager-PC mac-address=00:50:79:66:68:00 \
    server=dhcp1
add address=192.168.10.10 comment=SRV-Inventory mac-address=00:50:79:66:68:02 \
    server=dhcp1
add address=192.168.20.21 comment=POS-1 mac-address=00:50:79:66:68:03 server=\
    dhcp2
add address=192.168.20.22 comment=POS-2 mac-address=00:50:79:66:68:04 server=\
    dhcp2
add address=192.168.20.10 comment=Printer-Fiscal mac-address=\
    00:50:79:66:68:05 server=dhcp2
add address=192.168.20.11 comment=Printer-Labels mac-address=\
    00:50:79:66:68:06 server=dhcp2
add address=192.168.30.10 comment=NVR-Security mac-address=00:50:79:66:68:07 \
    server=dhcp3
add address=192.168.30.21 comment=Cam-Hall mac-address=00:50:79:66:68:08 \
    server=dhcp3
add address=192.168.30.22 comment=Cam-POS mac-address=00:50:79:66:68:09 \
    server=dhcp3
add address=192.168.30.23 comment=Cam-Storage mac-address=00:50:79:66:68:0A \
    server=dhcp3
/ip dhcp-server network
add address=192.168.10.0/24 comment=bridge-office dns-server=192.168.10.1 \
    gateway=192.168.10.1
add address=192.168.20.0/24 comment=SW-POS dns-server=192.168.20.1 gateway=\
    192.168.20.1
add address=192.168.30.0/24 comment=SW-CCTV dns-server=192.168.30.1 gateway=\
    192.168.30.1
add address=192.168.50.0/24 comment=SW-Guest dns-server=1.1.1.1,8.8.8.8 \
    gateway=192.168.50.1
/ip dns
set allow-remote-requests=yes
/ip dns static
add address=192.168.10.10 comment=SRV-Inventory name=inventory.shop.local \
    type=A
add address=192.168.20.10 comment=Printer-Fiscal name=fiscal.shop.local type=\
    A
add address=192.168.20.11 comment=Printer-Labels name=labels.shop.local type=\
    A
add address=192.168.30.10 comment=NVR-Security name=nvr.shop.local type=A
/ip firewall filter
add action=accept chain=forward comment="Allow established/related forward" \
    connection-state=established,related
add action=drop chain=forward comment=\
    "Prohibit SW-Guest to all except ISP-WAN" in-interface=ether7 \
    out-interface=!ether1
add action=accept chain=forward comment="Allow SW-POS to SRV-Inventory" \
    dst-address=192.168.10.10 in-interface=ether5
add action=drop chain=forward comment="Prohibit SW-POS to all except ISP-WAN" \
    in-interface=ether5 out-interface=!ether1
add action=accept chain=forward comment="Allow Manager-PC to NVR-Security" \
    dst-address=192.168.30.10 src-address=192.168.10.20
add action=drop chain=forward comment="Prohibit bridge-office to SW-CCTV" \
    in-interface=bridge-office out-interface=ether6
add action=drop chain=forward comment=\
    "Prohibit SW-CCTV to all except ISP-WAN" in-interface=ether6 \
    out-interface=!ether1
add action=accept chain=input comment="Allow established/related input" \
    connection-state=established,related
add action=accept chain=input comment="Allow management from GNS3 Host" \
    in-interface=ether1
add action=accept chain=input comment="Allow management from Manager-PC" \
    src-address=192.168.10.20
add action=accept chain=input comment="Allow DNS for internal zones" \
    dst-port=53 in-interface=!ether7 protocol=udp
add action=drop chain=input comment="Drop input from Guest" in-interface=\
    ether7
add action=drop chain=input comment="Drop input from CCTV" in-interface=\
    ether6
add action=drop chain=input comment="Drop WinBox/SSH from others" dst-port=\
    8291,22 protocol=tcp
/ip firewall nat
add action=masquerade chain=srcnat comment=ISP-WAN out-interface=ether1
/ip service
set ftp disabled=yes
set telnet disabled=yes
set www disabled=yes
set reverse-proxy disabled=yes
set api disabled=yes
set api-ssl disabled=yes
/system identity
set name=R1-Shop-Core
