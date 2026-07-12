#!/bin/bash
# ADMcgh Script - Dropbear Protocol Module
# Installs and configures Dropbear SSH server

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install Dropbear
install_dropbear() {
    log INFO "Installing Dropbear SSH"

    if ! command_exists "dropbear"; then
        apt-get update -qq
        apt-get install -y dropbear 2>/dev/null
    fi

    log SUCCESS "Dropbear installed"
}

# Configure Dropbear with custom ports
configure_dropbear() {
    local ports="${1:-$DROPBEAR_PORTS}"

    log INFO "Configuring Dropbear with ports: $ports"

    # Generate host keys if missing
    mkdir -p /etc/dropbear
    [[ ! -f /etc/dropbear/dropbear_rsa_host_key ]] && dropbearkey -t rsa -f /etc/dropbear/dropbear_rsa_host_key 2>/dev/null
    [[ ! -f /etc/dropbear/dropbear_ecdsa_host_key ]] && dropbearkey -t ecdsa -f /etc/dropbear/dropbear_ecdsa_host_key 2>/dev/null

    # Create systemd override
    mkdir -p /etc/systemd/system/dropbear.service.d

    local dropbear_args=""
    for port in $ports; do
        dropbear_args="$dropbear_args -p $port"
    done

    # Only pass the banner flag if a banner file actually exists, otherwise
    # dropbear fails to start on a missing -b path.
    local banner_arg=""
    [[ -f /etc/dropbear/banner ]] && banner_arg=" -b /etc/dropbear/banner"

    cat > /etc/systemd/system/dropbear.service.d/override.conf << EOF
[Unit]
After=network.target ssh.service

[Service]
Type=simple
ExecStart=
ExecStart=/usr/sbin/dropbear $dropbear_args -F$banner_arg
EOF

    systemctl daemon-reload
    systemctl enable dropbear
    systemctl restart dropbear

    log SUCCESS "Dropbear configured"
}

# Add Dropbear port
add_dropbear_port() {
    local port="$1"

    if ! is_valid_port "$port"; then
        log ERROR "Invalid port: $port"
        return 1
    fi

    log INFO "Adding Dropbear port: $port"

    if is_port_listening "$port"; then
        log WARN "Port already in use: $port"
        return 1
    fi

    # Update systemd config
    local override_file="/etc/systemd/system/dropbear.service.d/override.conf"
    if [[ -f "$override_file" ]]; then
        sed -i "s/-p \([0-9 ]*\)/-p \1 -p $port/" "$override_file"
        systemctl daemon-reload
        systemctl restart dropbear
        log SUCCESS "Dropbear port added: $port"
    else
        log ERROR "Dropbear configuration not found"
        return 1
    fi
}

# Remove Dropbear port
remove_dropbear_port() {
    local port="$1"

    if ! is_valid_port "$port"; then
        log ERROR "Invalid port: $port"
        return 1
    fi

    log INFO "Removing Dropbear port: $port"

    local override_file="/etc/systemd/system/dropbear.service.d/override.conf"
    if [[ -f "$override_file" ]]; then
        sed -i "s/ -p $port//" "$override_file"
        systemctl daemon-reload
        systemctl restart dropbear
        log SUCCESS "Dropbear port removed: $port"
    else
        log ERROR "Dropbear configuration not found"
        return 1
    fi
}

# Check Dropbear status
check_dropbear_status() {
    local status=$(is_service_running "dropbear")

    if [[ "$status" == "true" ]]; then
        local ports=$(netstat -tlpn 2>/dev/null | grep dropbear | awk -F':' '{print $2}' | awk '{print $1}' | sort -u)
        msg_success "Dropbear is running on ports: $ports"
        return 0
    else
        msg_error "Dropbear is not running"
        return 1
    fi
}

# Uninstall Dropbear
uninstall_dropbear() {
    log INFO "Uninstalling Dropbear"

    systemctl stop dropbear 2>/dev/null
    systemctl disable dropbear 2>/dev/null
    apt-get remove -y dropbear 2>/dev/null
    apt-get purge -y dropbear 2>/dev/null

    log SUCCESS "Dropbear uninstalled"
}
