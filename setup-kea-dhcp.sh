#!/bin/bash

#####################################################################
#                                                                   #
# Script Name: setup-kea-dhcp.sh                                    #
#                                                                   #
# Description:                                                      #
# This script installs and configures ISC Kea DHCPv4 server on a    #
# Debian-based Linux system. It detects a suitable network          #
# interface with a local IP address, configures Kea DHCP server     #
# accordingly, and starts the server.                               #
#                                                                   #
# Requirements:                                                     #
# - Requires 'net-tools' and 'gawk' packages for interface and      #
#   IP address detection.                                           #
# - Must be run with sudo or as root for package installation and   #
#   system service management.                                      #
#                                                                   #
# Author: Ahmed Aljorani                                            #
# Date: June 2024                                                   #
#                                                                   #
# Copyright (c) 2024 Ahmed Aljorani                                 #
# This script is licensed under the MIT License.                    #
# For more details, see: https://opensource.org/licenses/MIT        #
#                                                                   #
# Contact:                                                          #
# For questions or issues, contact:                                 #
# Email: ahmed@jorani.me                                 			      #
#                                                                   #
#####################################################################


# Variables to track if tools were installed
INSTALL_NET_TOOLS=false
INSTALL_GAWK=false
INSTALL_CURL=false

# ANSI color codes
GREEN='\033[0;32m'
RED='\033[0;31m'
NC='\033[0m' # No Color


# Function to check if a command exists
command_exists() {
    command -v "$1" >/dev/null 2>&1
}

# Function to print messages in green color
print_success() {
    echo -e "${GREEN}$1${NC}"
}

# Function to print messages in red color
print_error() {
    echo -e "${RED}$1${NC}"
}

# Check if curl command exists, install if not
if ! command_exists curl; then
    echo "Installing curl..."
    apt update
    apt install -y curl
    if ! command_exists curl; then
        print_error "Error: Unable to install curl. Please install curl manually and run the script again."
        exit 1
    else
        INSTALL_CURL=true
        print_success "curl installed successfully."
    fi
fi

# Check if ifconfig command exists, install net-tools if not
if ! command_exists ifconfig; then
	echo "Installing (ifconfig)..."
    apt update
    apt install -y net-tools
    if command_exists ifconfig; then
	    INSTALL_NET_TOOLS=true
	    print_success "net-tools (ifconfig) installed successfully."
	else
	    print_error "Error: Required tool 'ifconfig' is not installed or not found."
	    print_error "This script requires 'net-tools' package to be installed."
	    print_error "Please install 'net-tools' and run the script again."
	    exit 1
	fi
fi

# Check if awk command exists, install if not
if ! command_exists awk; then
	echo "Installing (awk)..."
    apt update
    apt install -y gawk
    if command_exists awk; then
	    INSTALL_GAWK=true
	    print_success "gawk installed successfully."
	else
	    print_error "Error: Required tool 'awk' is not installed or not found."
	    print_error "Please install 'gawk' and run the script again."
	    exit 1
	fi
fi

# Install the latest version of isc-kea-dhcp4-server
echo "Installing isc-kea-dhcp4-server..."
apt update
curl -1sLf 'https://dl.cloudsmith.io/public/isc/kea-2-6/setup.deb.sh' | bash
apt install -y isc-kea-common
apt install -y isc-kea-dhcp4-server

# Check if isc-kea-dhcp4-server installation was successful
if command_exists kea-dhcp4; then
    print_success "isc-kea-dhcp4-server installed successfully."
else
    print_error "Error: isc-kea-dhcp4-server installation failed."
    exit 1
fi

# Backup the default configuration file if it exists
if [ -f /etc/kea/kea-dhcp4.conf ]; then
    cp /etc/kea/kea-dhcp4.conf /etc/kea/kea-dhcp4.conf.bak
fi

# Function to check if an IP address is a private/local IP
is_private_ip() {
    local ip="$1"
    case "$ip" in
        10.*|192.168.*|172.1[6-9].*|172.2[0-9].*|172.3[0-1].*|fe80:*|fc00:*)
            return 0 # IP is private/local
            ;;
        *)
            return 1 # IP is not private/local
            ;;
    esac
}

# Find the network interface name using ifconfig, excluding loopback and non-private IP interfaces
interface=$(ifconfig | grep -oE '^[^ ]+' | tr -d ':' | while read -r iface; do
    if [ "$iface" != "lo" ]; then
        ip=$(ifconfig "$iface" | awk '$1 == "inet" { print $2 }')
        if [ -n "$ip" ] && is_private_ip "$ip"; then
            echo "$iface"
            break
        fi
    fi
done)

if [ -z "$interface" ]; then
    print_error "Error: Unable to find suitable network interface with a local IP."
    print_error "Ensure that a network interface with a private/local IP is configured."
    exit 1
fi

# Write a new configuration file dhcp4-kea.conf
tee /etc/kea/kea-dhcp4.conf >/dev/null <<EOF
{
    "Dhcp4": {
        "interfaces-config": {
            "interfaces": [ "$interface" ],
            "dhcp-socket-type": "raw"
        },
        "valid-lifetime": 3600,
        "renew-timer": 900,
        "rebind-timer": 1800,
        "lease-database":
                {
                "type": "memfile",
                "lfc-interval": 3600,
                "name": "/var/lib/kea/dhcp4.csv"
                },

        "subnet4": [
                {
                "id": 1,
                "subnet": "192.168.0.0/24",
                "pools": [ { "pool": "192.168.0.50-192.168.0.100" } ],
                "option-data": [
                        {
                        "name": "routers",
                        "data": "192.168.0.1"},

                        {
                        "name": "domain-name-servers",
                        "data": "8.8.8.8"},

                        {
                        "name": "domain-search",
                        "data": "tshoot.local"
                        }
                        ],
                "reservations": [
                        {
                        "hw-address": "bc:24:11:12:af:21",
                        "ip-address": "192.168.0.99"
                        }
                ]
                }
        ]

        }

}
EOF

# Run kea-dhcp4 -t and capture output
output=$(kea-dhcp4 -t /etc/kea/kea-dhcp4.conf 2>&1)

# Check for ERROR within [WARN/ERROR] brackets
if echo "$output" | grep -q "\[ERROR\]"; then
    error_message=$(echo "$output" | grep "\[ERROR\]")
    print_error "Error: Configuration test failed. Details:"
    print_error "$error_message"
    exit 1
else
    print_success "Configuration test successful."
fi

# Start the server silently
/etc/init.d/isc-kea-dhcp4-server start > /dev/null 2>&1

# Check status of the server and provide an appropriate message
if /etc/init.d/isc-kea-dhcp4-server status | grep -q "is running"; then
    print_success "Kea DHCPv4 server is loaded and active."
else
    print_error "Failed to start Kea DHCPv4 server."
    exit 1
fi

# Clean up - Remove temporarily installed packages if they were installed
if [ "$INSTALL_NET_TOOLS" = true ]; then
    apt remove -y net-tools
fi

if [ "$INSTALL_GAWK" = true ]; then
    apt remove -y gawk
fi

if [ "$INSTALL_CURL" = true ]; then
    apt remove -y curl
fi

# Autoremove any dependencies that are no longer required
apt autoremove -y
