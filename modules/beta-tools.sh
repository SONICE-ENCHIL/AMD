#!/bin/bash
# ADMcgh Script - Beta/Experimental Tools Module
# Contains experimental features and utilities

source "$(dirname "${BASH_SOURCE[0]}")/../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"

# Enable root SSH access (password + key login for root)
# Distinct from fix_root_password: this toggles sshd to permit root login.
enable_root_access() {
    log INFO "Enabling root SSH access"

    local cfg="${SSHD_CONFIG:-/etc/ssh/sshd_config}"
    backup_file "$cfg" 2>/dev/null

    # PermitRootLogin yes
    if grep -qE '^\s*#?\s*PermitRootLogin' "$cfg"; then
        sed -i 's|^\s*#\?\s*PermitRootLogin.*|PermitRootLogin yes|' "$cfg"
    else
        echo "PermitRootLogin yes" >> "$cfg"
    fi

    # PasswordAuthentication yes
    if grep -qE '^\s*#?\s*PasswordAuthentication' "$cfg"; then
        sed -i 's|^\s*#\?\s*PasswordAuthentication.*|PasswordAuthentication yes|' "$cfg"
    else
        echo "PasswordAuthentication yes" >> "$cfg"
    fi

    systemctl restart ssh 2>/dev/null || systemctl restart sshd 2>/dev/null

    log SUCCESS "Root SSH access enabled (PermitRootLogin + PasswordAuthentication)"
    return 0
}

# Protocol management submenu (restart / show status of installed services)
protocol_management_menu() {
    local services="ssh dropbear squid stunnel4 openvpn v2ray trojan shadowsocks"
    while true; do
        msg_header "PROTOCOL MANAGEMENT"
        print_option "1" "Restart a service"
        print_option "2" "Stop a service"
        print_option "3" "Show service status"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel svc
        sel=$(get_selection 3) || { pause; continue; }
        case "$sel" in
            1)
                svc=$(input_dialog "Service name ($services)")
                [[ -n "$svc" ]] && restart_service "$svc"
                ;;
            2)
                svc=$(input_dialog "Service name ($services)")
                [[ -n "$svc" ]] && stop_service "$svc"
                ;;
            3)
                msg_header "SERVICE STATUS"
                local s
                for s in $services; do
                    printf "  %-14s : %s\n" "$s" "$(is_service_running "$s")"
                done
                msg_bar
                ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================
# TLS 1.3 SUPPORT
# =============================================

# Enable TLS 1.3
enable_tls13() {
    log INFO "Enabling TLS 1.3 support"

    # Check if OpenSSL supports TLS 1.3
    if openssl ciphers -v 2>/dev/null | grep -q "TLSv1.3"; then
        log SUCCESS "TLS 1.3 is already supported"
    else
        log WARN "Your OpenSSL version may not support TLS 1.3"
        log INFO "Upgrading OpenSSL..."
        apt-get update -qq
        apt-get upgrade -y openssl 2>/dev/null
    fi

    log SUCCESS "TLS 1.3 configured"
}

# =============================================
# SWAP MANAGEMENT
# =============================================

# Create swap partition
create_swap_partition() {
    local size="${1:-2G}"

    log INFO "Creating swap partition: $size"

    # Check if swap already exists
    if [[ $(swapon --show | wc -l) -gt 1 ]]; then
        log WARN "Swap is already active"
        swapon --show
        return 0
    fi

    # Create swap file (prefer fallocate; dd fallback uses a size parsed to MB)
    if ! fallocate -l "$size" /swapfile 2>/dev/null; then
        local mb
        case "$size" in
            *G|*g) mb=$(( ${size%[Gg]} * 1024 )) ;;
            *M|*m) mb=${size%[Mm]} ;;
            *)      mb=$(( size * 1024 )) ;;   # bare number = GB
        esac
        dd if=/dev/zero of=/swapfile bs=1M count="$mb"
    fi
    chmod 600 /swapfile
    mkswap /swapfile
    swapon /swapfile

    # Make persistent
    if ! grep -q '/swapfile' /etc/fstab; then
        echo '/swapfile none swap sw 0 0' >> /etc/fstab
    fi

    # Optimize swappiness
    sysctl vm.swappiness=10 &>/dev/null
    echo 'vm.swappiness=10' >> /etc/sysctl.conf 2>/dev/null

    log SUCCESS "Swap partition created: $size"
    swapon --show
}

# =============================================
# TIMEZONE CONFIGURATION
# =============================================

# Configure timezone
configure_timezone() {
    local timezone="${1:-UTC}"

    log INFO "Configuring timezone: $timezone"

    timedatectl set-timezone "$timezone" 2>/dev/null

    log SUCCESS "Timezone set to: $timezone"
    timedatectl
}

# =============================================
# GO LANGUAGE INSTALLER
# =============================================

# Install Go Language
install_golang() {
    log INFO "Installing Go Language"

    local version="${1:-1.21.0}"
    local arch

    case "$(uname -m)" in
        x86_64) arch="amd64" ;;
        aarch64) arch="arm64" ;;
        armv7l) arch="armv6l" ;;
        *) log ERROR "Unsupported architecture"; return 1 ;;
    esac

    wget -q "https://go.dev/dl/go${version}.linux-${arch}.tar.gz" -O /tmp/go.tar.gz
    rm -rf /usr/local/go
    tar -C /usr/local -xzf /tmp/go.tar.gz
    rm /tmp/go.tar.gz

    # Add to PATH
    echo 'export PATH=$PATH:/usr/local/go/bin:$HOME/go/bin' >> /etc/profile

    export PATH=$PATH:/usr/local/go/bin:$HOME/go/bin

    log SUCCESS "Go Language installed: $(go version 2>/dev/null || echo 'restart shell')"
}

# =============================================
# TIMEZONE SYNC (chrony)
# =============================================

# Install and configure chrony for time sync
configure_time_sync() {
    log INFO "Configuring time synchronization"

    apt-get update -qq
    apt-get install -y chrony 2>/dev/null

    systemctl enable chrony
    systemctl restart chrony

    log SUCCESS "Time synchronization configured"
}

# =============================================
# TEST FUNCTIONS
# =============================================

# Run connectivity test
run_connectivity_test() {
    log INFO "Running connectivity tests"

    msg_header "Connectivity Test Results"

    echo -e "${c_info}Testing internet connection...${c_default}"
    if ping -c 3 8.8.8.8 &>/dev/null; then
        echo -e "${c_success}✓ Internet connection: OK${c_default}"
    else
        echo -e "${c_error}✗ Internet connection: FAILED${c_default}"
    fi

    echo -e "${c_info}Testing DNS resolution...${c_default}"
    if host google.com &>/dev/null; then
        echo -e "${c_success}✓ DNS resolution: OK${c_default}"
    else
        echo -e "${c_error}✗ DNS resolution: FAILED${c_default}"
    fi

    echo -e "${c_info}Testing HTTP access...${c_default}"
    if curl -s -o /dev/null -w "%{http_code}" http://google.com | grep -q "301\|200"; then
        echo -e "${c_success}✓ HTTP access: OK${c_default}"
    else
        echo -e "${c_error}✗ HTTP access: FAILED${c_default}"
    fi

    msg_bar
}

# =============================================
# PAYLOAD CREATOR
# =============================================

# Create custom payload for HTTP Injector
create_payload() {
    local type="${1:-ssh}"

    log INFO "Creating custom payload"

    msg_header "Payload Creator"

    case "$type" in
        ssh)
            cat << 'PAYLOAD'
[proxy]
server = SERVER_IP
port = SERVER_PORT
user = USERNAME
password = PASSWORD
proxy-host = PROXY_IP
proxy-port = PROXY_PORT
proxy-type = http
[Payload]
GET / HTTP/1.1[crlf]Host: SNI_HOST[crlf]Proxy-Connection: Keep-Alive[crlf][crlf]
PAYLOAD
            ;;
        ssl)
            cat << 'PAYLOAD'
[proxy]
server = SERVER_IP
port = SERVER_PORT
user = USERNAME
password = PASSWORD
proxy-type = ssl
SSL_SNI = SNI_HOST
[Payload]
GET / HTTP/1.1[crlf]Host: SNI_HOST[crlf]X-Forwarded-For: 127.0.0.1[crlf]Connection: Keep-Alive[crlf][crlf]
PAYLOAD
            ;;
    esac

    log SUCCESS "Payload template created"
}

# =============================================
# SHOW BETA MENU
# =============================================

# Display beta tools menu
show_beta_tools_menu() {
    msg_header "BETA TOOLS MENU ( EXPERIMENTAL)"

    print_option "1"  "RESTART/REMOVE PROTOCOLS MENU"
    print_option "2"  "AUTO OPTIMIZATIONS"
    print_option "3"  "ENABLE ROOT KEY/ACCESS"
    print_option "4"  "TLS 1.3 Support (#EXPERIMENTAL)"
    print_option "5"  "SWAP Partition Memory (#BETA)"
    print_option "6"  "KILL MULTILOGIN (#BETA)"
    print_option "7"  "FIX SSH SERVICE (repair sshd config)"
    print_option "8"  "TROJAN Script (direct)"
    print_option "9"  "FIX ROOT PASSWORD ON AMAZON & GG CLOUD"
    print_option "10" "Show Total VPS Traffic"
    print_option "11" "CONFIGURE TIMEZONE"
    print_option "12" "Install Go Lang"
    print_option "13" "Payload Creator (#BETA)"
    print_option "14" "TCP Acceleration (BBR/Plus)"
    print_option "15" "TEST FUNCTIONS (#BETA)"

    msg_bar
    print_option "0" "BACK"
    msg_bar
}

# Handle beta tools selection
handle_beta_tools() {
    while true; do
        show_beta_tools_menu
        local selection=$(get_selection 15)

        case "$selection" in
            1)  protocol_management_menu ;;
            2)  optimize_system ;;
            3)  enable_root_access ;;
            4)  enable_tls13 ;;
            5)  create_swap_partition ;;
            6)  source "$(dirname "${BASH_SOURCE[0]}")/user-limits.sh" && enable_multilogin_killer ;;
            7)  fix_ssh ;;
            8)  source "$(dirname "${BASH_SOURCE[0]}")/protocols/trojan.sh" && install_trojan ;;
            9)  fix_root_password ;;
            10) show_traffic_report ;;
            11) configure_timezone ;;
            12) install_golang ;;
            13) create_payload ;;
            14) source "$(dirname "${BASH_SOURCE[0]}")/system-tools.sh" && install_tcp_bbr ;;
            15) run_connectivity_test ;;
            0)  return 0 ;;
        esac

        pause
    done
}
