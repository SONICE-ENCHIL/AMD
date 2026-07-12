#!/bin/bash
# ADMcgh Script - Trojan Protocol Module
# Installs and configures Trojan-GO proxy

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install Trojan-GO
install_trojan() {
    log INFO "Installing Trojan-GO"

    bash <(curl -sL https://git.io/trojan-install) 2>/dev/null

    log SUCCESS "Trojan-GO installed"
}

# Configure Trojan-GO server
configure_trojan() {
    local port="${1:-443}"
    local password="${2:-$(generate_password)}"

    log INFO "Configuring Trojan-GO on port $port"

    mkdir -p /usr/local/etc/trojan

    # Generate a self-signed cert in the config dir (was referencing
    # /etc/trojan/*.crt which was never created, so the service failed to start)
    local cert="/usr/local/etc/trojan/server.crt"
    local key="/usr/local/etc/trojan/server.key"
    if [[ ! -f "$cert" ]]; then
        openssl req -new -x509 -days 365 -nodes \
            -out "$cert" -keyout "$key" \
            -subj "/C=US/ST=State/L=City/O=Org/CN=localhost" 2>/dev/null
    fi

    cat > /usr/local/etc/trojan/config.json << EOF
{
  "run_type": "server",
  "local_addr": "0.0.0.0",
  "local_port": $port,
  "remote_addr": "127.0.0.1",
  "remote_port": 80,
  "password": ["$password"],
  "log_level": 1,
  "ssl": {
    "cert": "$cert",
    "key": "$key",
    "sni": "example.com"
  }
}
EOF

    systemctl enable trojan
    systemctl restart trojan

    log SUCCESS "Trojan-GO configured"
    echo "Password: $password"
}

# Check Trojan status
check_trojan_status() {
    if is_service_running "trojan" >/dev/null; then
        msg_success "Trojan-GO is running"
        return 0
    else
        msg_error "Trojan-GO is not running"
        return 1
    fi
}

# Uninstall Trojan
uninstall_trojan() {
    log INFO "Uninstalling Trojan-GO"

    systemctl stop trojan 2>/dev/null
    systemctl disable trojan 2>/dev/null
    bash <(curl -sL https://git.io/trojan-install) --remove 2>/dev/null

    log SUCCESS "Trojan-GO uninstalled"
}
