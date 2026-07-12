#!/bin/bash
# ADMcgh Script - OpenSSH Protocol Module
# Installs and configures OpenSSH server

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install OpenSSH
install_openssh() {
    log INFO "Installing OpenSSH"

    if ! command_exists "sshd"; then
        apt-get update -qq
        apt-get install -y openssh-server 2>/dev/null
    fi

    log SUCCESS "OpenSSH installed"
    enable_service "ssh"
}

# Configure SSH
configure_openssh() {
    log INFO "Configuring OpenSSH"

    backup_file "$SSHD_CONFIG"

    # Apply standard SSH configuration
    cat >> "$SSHD_CONFIG" << 'EOF'

# ADMcgh Configuration
Port 22
Protocol 2
PermitRootLogin yes
PasswordAuthentication yes
PubkeyAuthentication yes
PermitEmptyPasswords no
X11Forwarding yes
UsePAM yes
Banner /etc/bannerssh
EOF

    restart_service "ssh"
    log SUCCESS "OpenSSH configured"
}

# Add SSH port
add_ssh_port() {
    local port="$1"

    if ! is_valid_port "$port"; then
        log ERROR "Invalid port: $port"
        return 1
    fi

    log INFO "Adding SSH port: $port"

    if is_port_listening "$port"; then
        log WARN "Port already in use: $port"
        return 1
    fi

    # This would require SSLH or similar multiplexer
    log INFO "Note: Multiple SSH ports require multiplexer like SSLH"
    return 0
}

# Check SSH status
check_openssh_status() {
    local status=$(is_service_running "ssh")
    local port=$(grep "^Port" "$SSHD_CONFIG" 2>/dev/null | awk '{print $2}' || echo "22")

    if [[ "$status" == "true" ]]; then
        msg_success "OpenSSH is running on port $port"
        return 0
    else
        msg_error "OpenSSH is not running"
        return 1
    fi
}

# Uninstall OpenSSH
uninstall_openssh() {
    log INFO "Uninstalling OpenSSH"

    apt-get remove -y openssh-server 2>/dev/null
    apt-get purge -y openssh-server 2>/dev/null

    log SUCCESS "OpenSSH uninstalled"
}
