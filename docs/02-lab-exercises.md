# Lab Exercises & Teaching Curriculum

## 📚 Module 1: Router Architecture & UCI Subsystem
1. **Explore the Filesystem:** Examine `/etc/config/` (UCI config system).
2. **Network Interfaces:** View and modify `/etc/config/network` to create custom VLANs and bridge interfaces.
3. **DNS & DHCP:** Configure `dnsmasq` in `/etc/config/dhcp` to assign static leases and custom domain names.

## 🛡️ Module 2: Firewall & Security Policy
1. **Traffic Filtering:** Configure `/etc/config/firewall` to block specific outgoing ports and subnets.
2. **Port Forwarding (DNAT):** Map incoming WAN ports to internal host services.
3. **DMZ Configuration:** Build an isolated subnet for exposed services.

## 🔒 Module 3: Virtual Private Networks (VPNs)
1. **WireGuard Server Setup:** Generate keys, create `/etc/config/wireguard`, and connect simulated student client machines.
2. **Site-to-Site Tunnels:** Connect two virtual router instances together across a simulated WAN network.

## 🔬 Module 4: Firmware Internals & Reverse Engineering
1. **Firmware Anatomy:** Unpack SquashFS partitions with `unsquashfs` and `binwalk`.
2. **Service Investigation:** Inspect startup scripts in `/etc/init.d/` and how daemons are spawned.
3. **Vulnerability Assessment:** Analyze exposed daemons and web interfaces.
