#!/bin/bash
# ADMcgh Script - System Utilities Library
# Provides system information, port detection, IP management

source "$(dirname "${BASH_SOURCE[0]}")/../config/colors.conf"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"
source "$(dirname "${BASH_SOURCE[0]}")/colors.sh"

# Detect public IP address
get_public_ip() {
    local ip_file="/bin/ejecutar/IPcgh"

    if [[ -f "$ip_file" ]]; then
        cat "$ip_file"
    else
        mkdir -p "$(dirname "$ip_file")"

        # Try multiple methods
        local ip
        ip=$(curl -s ipv4.icanhazip.com 2>/dev/null) || \
        ip=$(curl -s ifconfig.me 2>/dev/null) || \
        ip=$(wget -qO- ipv4.icanhazip.com 2>/dev/null) || \
        ip="0.0.0.0"

        echo "$ip" > "$ip_file"
        echo "$ip"
    fi
}

# Get local IP address
get_local_ip() {
    ip addr | grep 'inet' | grep -v inet6 | \
        grep -vE '127\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}' | \
        grep -o -E '[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}\.[0-9]{1,3}' | head -1
}

# Get system information
get_system_info() {
    local os=$(cat /etc/issue | cut -d " " -f 1,2 | head -1 | tr a-z A-Z)
    local arch=$(uname -m)
    local kernel=$(uname -r)
    local cpu_cores=$(grep -c processor /proc/cpuinfo)
    local cpu_model=$(grep -m1 "model name" /proc/cpuinfo | awk -F': ' '{print $2}')

    echo "OS: $os"
    echo "Architecture: $arch"
    echo "Kernel: $kernel"
    echo "CPU Cores: $cpu_cores"
    echo "CPU Model: $cpu_model"
}

# Get memory information
get_memory_info() {
    # NOTE: `-h` and `--mega` are mutually exclusive in GNU free; use -h alone
    local total=$(free -h | awk 'NR==2{print $2}')
    local used=$(free -h | awk 'NR==2{print $3}')
    local free=$(free -h | awk 'NR==2{print $4}')
    local percent=$(free | awk 'NR==2{printf "%.2f%%", $3*100/$2}')

    echo "Total: $total | Used: $used ($percent) | Free: $free"
}

# Get CPU usage
get_cpu_usage() {
    top -b -n1 | grep 'Cpu(s)' | awk '{print $2 + $4}' | sed 's/,/./g'
}

# Check if service is running.
# Echoes "true"/"false" (for $() callers) AND returns a matching exit code
# (so `if is_service_running x; then` also works — redirect stdout there).
is_service_running() {
    local service="$1"
    if systemctl is-active --quiet "$service"; then
        echo "true"
        return 0
    else
        echo "false"
        return 1
    fi
}

# Check if port is open/listening
is_port_listening() {
    local port="$1"
    netstat -tlpn 2>/dev/null | grep -q ":$port " && echo "true" || echo "false"
}

# Get listening ports and services
get_listening_ports() {
    lsof -V -i tcp -P -n 2>/dev/null | grep -v "ESTABLISHED" | grep -v "COMMAND" | grep "LISTEN" | \
        awk '{print $9, $1}' | awk -F':' '{print $2, $1}' | sort -u
}

# Check if binary/command exists
command_exists() {
    command -v "$1" &>/dev/null && echo "true" || echo "false"
}

# Get uptime
get_uptime() {
    uptime -p 2>/dev/null || uptime | awk '{print $3, $4, $5}' | sed 's/,//g'
}

# Get disk usage
get_disk_usage() {
    df -h / | awk 'NR==2{print "Total: "$2" | Used: "$3" | Free: "$4" | Usage: "$5}'
}

# Check if running as root
is_root() {
    [[ $EUID -eq 0 ]] && echo "true" || echo "false"
}

# Get current user
get_current_user() {
    whoami
}

# Get hostname
get_hostname() {
    hostname
}

# Validate IP address format
is_valid_ip() {
    local ip="$1"
    local re='^([0-9]{1,3}\.){3}[0-9]{1,3}$'

    if [[ $ip =~ $re ]]; then
        for i in {0..3}; do
            local octet=$(echo "$ip" | cut -d'.' -f$((i+1)))
            [[ $octet -gt 255 ]] && return 1
        done
        return 0
    fi
    return 1
}

# Validate port number
is_valid_port() {
    local port="$1"
    [[ "$port" =~ ^[0-9]+$ ]] && [[ $port -ge 1 ]] && [[ $port -le 65535 ]] && echo "true" || echo "false"
}

# Get geolocation info
get_geolocation() {
    curl -s ipinfo.io | grep -E "country|region|city" | awk '{print $2}' | sed -e 's/[^a-zA-Z0-9 -]//g' | tr '\n' ' '
}
