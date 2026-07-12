#!/bin/bash
# ADMcgh Script - Extra Protocols Module
# Handles SlowDNS, BadVPN, UDP, Chisel and other tunneling protocols

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# =============================================
# SLOWDNS
# =============================================

# Install SlowDNS
install_slowdns() {
    log INFO "Installing SlowDNS (dns-tunnel server)"

    apt-get update -qq
    apt-get install -y wget 2>/dev/null

    local arch=$(uname -m)
    local url
    if [[ "$arch" == "aarch64" ]]; then
        url="https://raw.githubusercontent.com/ChumoGH/ADMcgh/main/BINARIOS/aarch64/sldns-server"
    else
        url="https://raw.githubusercontent.com/ChumoGH/ADMcgh/main/BINARIOS/x86_64/sldns-server"
    fi

    mkdir -p /etc/slowdns
    wget -q -O /usr/local/bin/sldns-server "$url" 2>/dev/null

    if [[ ! -s /usr/local/bin/sldns-server ]]; then
        log ERROR "Failed to download SlowDNS binary"
        return 1
    fi

    chmod +x /usr/local/bin/sldns-server
    log SUCCESS "SlowDNS installed"
}

# Configure SlowDNS
configure_slowdns() {
    local domain="$1"
    local port="${2:-5300}"

    if [[ -z "$domain" ]]; then
        log ERROR "A nameserver domain (NS) is required to configure SlowDNS"
        return 1
    fi

    if [[ ! -x /usr/local/bin/sldns-server ]]; then
        log ERROR "SlowDNS is not installed - run install first"
        return 1
    fi

    log INFO "Configuring SlowDNS for $domain on port $port"

    mkdir -p /etc/slowdns

    # Generate the server keypair if missing
    if [[ ! -f /etc/slowdns/server.key ]]; then
        /usr/local/bin/sldns-server -gen-key \
            -privkey-file /etc/slowdns/server.key \
            -pubkey-file /etc/slowdns/server.pub 2>/dev/null
    fi

    # Real systemd unit (was previously started with no unit file)
    cat > /etc/systemd/system/slowdns.service << EOF
[Unit]
Description=SlowDNS Server
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/sldns-server -udp :$port -privkey-file /etc/slowdns/server.key $domain 127.0.0.1:22
Restart=always

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable slowdns 2>/dev/null
    systemctl restart slowdns 2>/dev/null

    if is_service_running slowdns | grep -q true; then
        log SUCCESS "SlowDNS configured and running (pubkey: /etc/slowdns/server.pub)"
    else
        log WARN "SlowDNS configured but service is not active - check: journalctl -u slowdns"
    fi
}

# =============================================
# BADVPN
# =============================================

# Install BadVPN
install_badvpn() {
    log INFO "Installing BadVPN UDP Gateway"

    local arch=$(uname -m)
    local url

    if [[ "$arch" == "aarch64" ]]; then
        url="https://raw.githubusercontent.com/ChumoGH/ADMcgh/main/BINARIOS/aarch64/badvpn-udpgw"
    else
        url="https://raw.githubusercontent.com/ChumoGH/ADMcgh/main/BINARIOS/x86_64/badvpn-udpgw"
    fi

    wget -q --show-progress -O /usr/bin/badvpn-udpgw "$url" 2>/dev/null
    chmod +x /usr/bin/badvpn-udpgw

    log SUCCESS "BadVPN installed"
}

# Configure BadVPN
configure_badvpn() {
    local port="${1:-7300}"

    log INFO "Configuring BadVPN on port $port"

    # Create systemd service
    cat > /etc/systemd/system/badvpn.service << EOF
[Unit]
Description=BadVPN UDP Gateway
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/badvpn-udpgw --listen-addr 127.0.0.1:$port
Restart=always

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable badvpn
    systemctl restart badvpn

    log SUCCESS "BadVPN configured on port $port"
}

# =============================================
# UDP CUSTOM
# =============================================

# Install UDP Custom
install_udp_custom() {
    log INFO "Installing UDP Custom"

    wget -q -O /usr/local/udp-server "https://raw.githubusercontent.com/ChumoGH/ADMcgh/main/Plugins/UDP-Custom/udp-server" 2>/dev/null
    chmod +x /usr/local/udp-server

    log SUCCESS "UDP Custom installed"
}

# Configure UDP Custom
configure_udp_custom() {
    local port="${1:-1-65535}"

    log INFO "Configuring UDP Custom on port $port"

    # Create systemd service
    cat > /etc/systemd/system/udp-custom.service << EOF
[Unit]
Description=UDP Custom Server
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/udp-server $port
Restart=always

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable udp-custom
    systemctl restart udp-custom

    log SUCCESS "UDP Custom configured"
}

# =============================================
# CHISEL
# =============================================

# Install Chisel
install_chisel() {
    log INFO "Installing Chisel"

    wget -q -O /usr/local/bin/chisel "https://github.com/jpillora/chisel/releases/latest/download/chisel_linux_amd64" 2>/dev/null
    chmod +x /usr/local/bin/chisel

    log SUCCESS "Chisel installed"
}

# Configure Chisel
configure_chisel() {
    local port="${1:-8080}"
    local auth="${2:-admin:password}"

    log INFO "Configuring Chisel on port $port"

    cat > /etc/systemd/system/chisel.service << EOF
[Unit]
Description=Chisel Tunnel Server
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/chisel server --port $port --auth $auth
Restart=always

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable chisel
    systemctl restart chisel

    log SUCCESS "Chisel configured on port $port"
}

# =============================================
# BROOK
# =============================================

# Install Brook
install_brook() {
    log INFO "Installing Brook"

    wget -q -O /usr/local/bin/brook "https://github.com/txthinking/brook/releases/latest/download/brook_linux_amd64" 2>/dev/null
    chmod +x /usr/local/bin/brook

    log SUCCESS "Brook installed"
}

# Configure Brook
configure_brook() {
    local port="${1:-9999}"

    log INFO "Configuring Brook on port $port"

    cat > /etc/systemd/system/brook.service << EOF
[Unit]
Description=Brook Proxy Server
After=network.target

[Service]
Type=simple
ExecStart=/usr/local/bin/brook server --listen :$port
Restart=always

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable brook
    systemctl restart brook

    log SUCCESS "Brook configured on port $port"
}

# =============================================
# CHECK STATUS
# =============================================

# Get status of all extra protocols
get_extra_protocols_status() {
    echo -e "${c_info}Extra Protocols Status:${c_default}"
    echo ""

    local protocols=("badvpn-udpgw" "udp-custom" "chisel" "brook")

    for proto in "${protocols[@]}"; do
        if is_service_running "$proto" >/dev/null 2>&1; then
            print_option "  ${c_success}✓" "$proto" "${c_status_on}[ON]${c_default}"
        else
            print_option "  ${c_error}✗" "$proto" "${c_status_off}[OFF]${c_default}"
        fi
    done
}
