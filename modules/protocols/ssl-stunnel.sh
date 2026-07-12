#!/bin/bash
# ADMcgh Script - SSL/TLS Stunnel Module
# Installs and configures Stunnel for SSL wrapping

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install Stunnel
install_stunnel() {
    local version="${1:-4}"  # 4 or 5

    log INFO "Installing Stunnel v$version"

    apt-get update -qq

    if [[ "$version" == "5" ]]; then
        apt-get install -y stunnel4 2>/dev/null
    else
        apt-get install -y stunnel4 2>/dev/null
    fi

    log SUCCESS "Stunnel v$version installed"
}

# Configure Stunnel for SSH wrapping
configure_stunnel() {
    local listen_port="${1:-$STUNNEL_PORT}"
    local target_port="${2:-22}"
    local cert_file="${3:-/etc/stunnel/stunnel.pem}"

    log INFO "Configuring Stunnel: $listen_port -> localhost:$target_port"

    mkdir -p /etc/stunnel

    # Generate self-signed certificate if needed
    if [[ ! -f "$cert_file" ]]; then
        openssl req -new -x509 -days 365 -nodes \
            -out "$cert_file" -keyout "$cert_file" \
            -subj "/C=EC/ST=State/L=City/O=Org/CN=localhost" 2>/dev/null
    fi

    # Create stunnel config.
    # Global options come first; accept/connect MUST live under a [service]
    # section or stunnel aborts with a fatal config error.
    cat > /etc/stunnel/stunnel.conf << EOF
pid = /var/run/stunnel4.pid
cert = $cert_file
client = no
socket = a:SO_REUSEADDR=1

[ssh]
accept = $listen_port
connect = 127.0.0.1:$target_port
TIMEOUTconnect = 5
TIMEOUTclose = 5
EOF

    # Debian's stunnel4 init wrapper requires this to be enabled
    [[ -f /etc/default/stunnel4 ]] && sed -i 's/^ENABLED=.*/ENABLED=1/' /etc/default/stunnel4

    systemctl enable stunnel4
    systemctl restart stunnel4

    log SUCCESS "Stunnel configured"
}

# Add Stunnel port
add_stunnel_port() {
    local listen_port="$1"
    local target_port="${2:-22}"

    log INFO "Adding Stunnel port: $listen_port -> $target_port"

    # Append a new [service] section (accept/connect are invalid outside one)
    cat >> /etc/stunnel/stunnel.conf << EOF

[svc-$listen_port]
accept = $listen_port
connect = 127.0.0.1:$target_port
TIMEOUTconnect = 5
TIMEOUTclose = 5
EOF

    systemctl restart stunnel4

    log SUCCESS "Stunnel port added"
}

# Check Stunnel status
check_stunnel_status() {
    if is_service_running "stunnel4" >/dev/null; then
        msg_success "Stunnel is running"
        return 0
    else
        msg_error "Stunnel is not running"
        return 1
    fi
}

# Uninstall Stunnel
uninstall_stunnel() {
    log INFO "Uninstalling Stunnel"

    systemctl stop stunnel4 2>/dev/null
    systemctl disable stunnel4 2>/dev/null
    apt-get remove -y stunnel4 2>/dev/null

    log SUCCESS "Stunnel uninstalled"
}
