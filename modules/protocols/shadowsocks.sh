#!/bin/bash
# ADMcgh Script - ShadowSocks Protocol Module
# Installs and configures ShadowSocks and SSR

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install ShadowSocks
install_shadowsocks() {
    log INFO "Installing ShadowSocks"

    apt-get update -qq
    apt-get install -y shadowsocks-libev 2>/dev/null

    log SUCCESS "ShadowSocks installed"
}

# Configure ShadowSocks server
configure_shadowsocks() {
    local port="${1:-8388}"
    local password="${2:-$(generate_password)}"
    local method="${3:-aes-256-gcm}"

    log INFO "Configuring ShadowSocks on port $port"

    mkdir -p /etc/shadowsocks-libev

    cat > /etc/shadowsocks-libev/config.json << EOF
{
    "server": "0.0.0.0",
    "server_port": $port,
    "local_port": 1080,
    "password": "$password",
    "timeout": 600,
    "method": "$method",
    "mode": "tcp_and_udp"
}
EOF

    systemctl enable shadowsocks-libev
    systemctl restart shadowsocks-libev

    log SUCCESS "ShadowSocks configured"
    echo "Password: $password"
}

# Check ShadowSocks status
check_shadowsocks_status() {
    if is_service_running "shadowsocks-libev" >/dev/null; then
        msg_success "ShadowSocks is running"
        return 0
    else
        msg_error "ShadowSocks is not running"
        return 1
    fi
}

# Uninstall ShadowSocks
uninstall_shadowsocks() {
    log INFO "Uninstalling ShadowSocks"

    systemctl stop shadowsocks-libev 2>/dev/null
    systemctl disable shadowsocks-libev 2>/dev/null
    apt-get remove -y shadowsocks-libev 2>/dev/null

    log SUCCESS "ShadowSocks uninstalled"
}
