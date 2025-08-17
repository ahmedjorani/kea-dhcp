# 🚀 Kea DHCPv4 Server Setup Script  

## 📌 Overview  
This script **automates the installation and configuration of the ISC Kea DHCPv4 server** on Debian-based Linux systems. It detects a suitable network interface with a private/local IP, generates a working Kea configuration, tests it, and starts the DHCP service.  

The script also ensures required tools (`curl`, `net-tools`, `gawk`) are installed and removes them afterward if they were not originally present.  

---

## ⚙️ Features  
- ✅ Installs **ISC Kea DHCPv4 Server** (latest version from ISC repo).  
- ✅ Detects a **valid private/local IP interface** automatically.  
- ✅ Generates a ready-to-use `kea-dhcp4.conf` with:  
  - Subnet: `192.168.0.0/24`  
  - DHCP Pool: `192.168.0.50 - 192.168.0.100`  
  - Default Gateway: `192.168.0.1`  
  - DNS: `8.8.8.8`  
  - Domain: `tshoot.local`  
  - Example static reservation (`192.168.0.99` for `bc:24:11:12:af:21`)  
- ✅ Validates configuration before starting the service.  
- ✅ Starts and verifies the Kea DHCPv4 service.  
- ✅ Cleans up temporary dependencies (`net-tools`, `gawk`, `curl`) if installed by the script.  

---

## 📋 Requirements  
- Debian-based Linux (Ubuntu, Debian, etc.)  
- `sudo` or root privileges  
- Internet connectivity  

---

## 🔧 Installation & Usage  

1. **Download the script**:
   ```bash
   wget https://github.com/ahmedjorani/setup-kea-dhcp.sh -O setup-kea-dhcp.sh
   ```
