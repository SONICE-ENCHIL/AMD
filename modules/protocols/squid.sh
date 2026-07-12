#!/bin/bash
# ADMcgh Script - Squid Proxy Module
# Installs and configures Squid caching proxy

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

SQUID_CONF="/etc/squid/squid.conf"
SQUID_CONF_ALT="/etc/squid3/squid.conf"

# Detect squid config location
get_squid_config() {
    if [[ -f "$SQUID_CONF" ]]; then
        echo "$SQUID_CONF"
    elif [[ -f "$SQUID_CONF_ALT" ]]; then
        echo "$SQUID_CONF_ALT"
    fi
}

# Install Squid
install_squid() {
    log INFO "Installing Squid proxy"

    apt-get update -qq
    apt-get install -y squid 2>/dev/null || apt-get install -y squid3 2>/dev/null

    log SUCCESS "Squid installed"
}

# Configure Squid with custom ports
configure_squid() {
    local ports="${1:-$SQUID_PORTS}"
    local ip="${2:-$(get_local_ip)}"

    log INFO "Configuring Squid on ports: $ports"

    local squid_conf=$(get_squid_config)
    backup_file "$squid_conf"

    # Create custom config
    cat > "$squid_conf" << EOF
acl localhost src 127.0.0.1/32 ::1
acl to_localhost dst 127.0.0.0/8 0.0.0.0/32 ::1
acl SSL_ports port 443
acl Safe_ports port 80 21 443 70 210 1025-65535
acl CONNECT method CONNECT

http_access deny !Safe_ports
http_access deny CONNECT !SSL_ports
http_access allow localhost
http_access deny all

icp_access allow localhost
icp_access deny all

# ADMcgh Ports
EOF

    for port in $ports; do
        echo "http_port $port" >> "$squid_conf"
    done

    cat >> "$squid_conf" << 'EOF'

visible_hostname localhost
cache_dir ufs /var/spool/squid 100 16 256
access_log /var/log/squid/access.log squid
cache_log /var/log/squid/cache.log
logfile_rotate 10

refresh_pattern ^ftp: 1440 20% 10080
refresh_pattern ^gopher: 1440 0% 1440
refresh_pattern -i (/cgi-bin/|\?) 0 0% 0
refresh_pattern . 0 20% 4320

shutdown_lifetime 30 seconds
EOF

    enable_service "squid"
    restart_service "squid"

    log SUCCESS "Squid configured"
}

# Add Squid port
add_squid_port() {
    local port="$1"

    if ! is_valid_port "$port"; then
        log ERROR "Invalid port: $port"
        return 1
    fi

    log INFO "Adding Squid port: $port"

    local squid_conf=$(get_squid_config)
    if [[ -f "$squid_conf" ]]; then
        echo "http_port $port" >> "$squid_conf"
        restart_service "squid"
        log SUCCESS "Squid port added: $port"
    fi
}

# Enable Squid cache
enable_squid_cache() {
    log INFO "Enabling Squid cache"

    local squid_conf=$(get_squid_config)

    # Idempotent: the marker line signals cache directives are already present
    if grep -q '^#CACHE DO SQUID' "$squid_conf"; then
        log WARN "Squid cache already enabled"
        return 0
    fi

    backup_file "$squid_conf" 2>/dev/null

    cat >> "$squid_conf" << 'EOF'

#CACHE DO SQUID
cache_dir ufs /var/spool/squid 1024 16 256
cache_mem 128 MB
maximum_object_size 4 MB
EOF

    # Initialize cache directories before restart
    squid -z 2>/dev/null

    restart_service "squid"
    log SUCCESS "Squid cache enabled"
}

# Check Squid status
check_squid_status() {
    if is_service_running "squid" >/dev/null; then
        msg_success "Squid is running"
        return 0
    else
        msg_error "Squid is not running"
        return 1
    fi
}

# Uninstall Squid
uninstall_squid() {
    log INFO "Uninstalling Squid"

    systemctl stop squid 2>/dev/null
    systemctl disable squid 2>/dev/null
    apt-get remove -y squid squid3 2>/dev/null

    log SUCCESS "Squid uninstalled"
}
