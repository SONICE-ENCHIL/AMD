#!/bin/bash
# ADMcgh Script - User Limits Module
# Manages connection limits and multilogin control

source "$(dirname "${BASH_SOURCE[0]}")/../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"

# Enable multilogin killer service
enable_multilogin_killer() {
    log INFO "Enabling multilogin killer service"

    local service_file="/etc/systemd/system/killadm.service"
    local killer_script="/bin/ejecutar/killadm.sh"

    # Resolve the project root so the daemon can reuse this module's functions
    local root="${ADMCGH_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"

    # Generate the killer daemon that the service runs (was previously missing,
    # which made killadm.service crash-loop on a non-existent script).
    mkdir -p "$(dirname "$killer_script")"
    cat > "$killer_script" << EOF
#!/bin/bash
# ADMcgh Multilogin Killer daemon - auto-generated; do not edit by hand.
ADMCGH_ROOT="$root"
source "\${ADMCGH_ROOT}/lib/colors.sh"
source "\${ADMCGH_ROOT}/lib/helpers.sh"
source "\${ADMCGH_ROOT}/lib/system.sh"
source "\${ADMCGH_ROOT}/config/defaults.conf"
source "\${ADMCGH_ROOT}/modules/user-limits.sh"

while true; do
    monitor_connections >/dev/null 2>&1
    sleep 30
done
EOF
    chmod +x "$killer_script"

    cat > "$service_file" << 'EOF'
[Unit]
Description=ADMcgh Multilogin Killer Service
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/env bash /bin/ejecutar/killadm.sh
Restart=always
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

    systemctl daemon-reload
    systemctl enable killadm.service
    systemctl start killadm.service

    log SUCCESS "Multilogin killer service enabled"
    return 0
}

# Disable multilogin killer service
disable_multilogin_killer() {
    log INFO "Disabling multilogin killer service"

    systemctl stop killadm.service 2>/dev/null
    systemctl disable killadm.service 2>/dev/null
    rm -f /etc/systemd/system/killadm.service
    rm -f /bin/ejecutar/killadm.sh

    systemctl daemon-reload

    log SUCCESS "Multilogin killer service disabled"
    return 0
}

# Set connection limit for user
set_connection_limit() {
    local username="$1"
    local limit="$2"

    if [[ -z "$username" ]] || [[ -z "$limit" ]]; then
        log ERROR "Username and limit are required"
        return 1
    fi

    local user_file="$USER_DIR/$username"

    if [[ ! -f "$user_file" ]]; then
        log ERROR "User file not found: $user_file"
        return 1
    fi

    log INFO "Setting connection limit for $username: $limit"

    sed -i "s/limit:.*/limit: $limit/" "$user_file"

    log SUCCESS "Connection limit set: $username -> $limit"
    return 0
}

# Get connection limit for user
get_connection_limit() {
    local username="$1"
    local user_file="$USER_DIR/$username"
    local limit=""

    if [[ -f "$user_file" ]]; then
        limit=$(grep "limit:" "$user_file" | awk '{print $2}')
    fi

    # Fall back to the default when missing or non-numeric (e.g. HWID/TOKEN users)
    if ! [[ "$limit" =~ ^[0-9]+$ ]]; then
        limit="$DEFAULT_CONNECTION_LIMIT"
    fi

    echo "$limit"
}

# Kill excess connections for user
kill_excess_connections() {
    local username="$1"
    local limit=$(get_connection_limit "$username")

    log INFO "Enforcing connection limit for $username: $limit"

    # Collect session PIDs (sshd/dropbear), newest last
    local pids=($(ps -u "$username" -o pid=,comm= 2>/dev/null | grep -E 'sshd|dropbear' | awk '{print $1}'))
    local active_connections=${#pids[@]}

    if [[ $active_connections -gt $limit ]]; then
        log WARN "User $username has $active_connections connections (limit: $limit), killing excess"
        # Kill only the connections beyond the limit, not every user process
        local excess=$(( active_connections - limit ))
        local i
        for (( i = 0; i < excess; i++ )); do
            kill -9 "${pids[$i]}" 2>/dev/null
        done
        return 0
    fi

    return 0
}

# Monitor and enforce connection limits
monitor_connections() {
    log INFO "Starting connection monitoring"

    local users=$(grep 'home' /etc/passwd | grep 'false' | grep -v 'syslog' | awk -F ':' '{print $1}')

    while IFS= read -r user; do
        kill_excess_connections "$user"
    done <<< "$users"

    log SUCCESS "Connection monitoring completed"
}

# Get active connections for user
get_active_connections() {
    local username="$1"

    if [[ -z "$username" ]]; then
        log ERROR "Username is required"
        return 1
    fi

    # Count only real session processes (sshd/dropbear), not every process the
    # user owns, and avoid the ps header line. grep -c gives an exact count.
    ps -u "$username" 2>/dev/null | grep -cE 'sshd|dropbear'
}

# Show connection statistics
show_connection_stats() {
    local users=$(grep 'home' /etc/passwd | grep 'false' | grep -v 'syslog' | awk -F ':' '{print $1}')

    msg_header "Connection Statistics"

    echo -e "${c_info}User${c_default} | ${c_info}Active${c_default} | ${c_info}Limit${c_default} | ${c_info}Status${c_default}"
    msg_bar

    while IFS= read -r user; do
        local active=$(get_active_connections "$user")
        local limit=$(get_connection_limit "$user")
        local status

        if [[ $active -gt $limit ]]; then
            status="${c_error}EXCEEDED${c_default}"
        else
            status="${c_success}OK${c_default}"
        fi

        printf "%s%-15s%s | %-6s | %-5s | %s\n" "$c_info" "$user" "$c_default" "$active" "$limit" "$status"
    done <<< "$users"

    msg_bar
}

# Enable CheckUser service
enable_checkuser() {
    log INFO "Enabling CheckUser service"

    ensure_exists "$USER_DIR" "dir"

    # Download CheckUser binary
    local arch=$(uname -m)
    local url

    if [[ "$arch" == "aarch64" ]]; then
        url="https://github.com/ChumoGH/ADMcgh/raw/refs/heads/main/BINARIOS/aarch64/checkuser.bin"
    else
        url="https://github.com/ChumoGH/ADMcgh/raw/refs/heads/main/BINARIOS/x86_64/checkuser.bin"
    fi

    log INFO "Downloading CheckUser for $arch"

    if wget -q --show-progress -O "/bin/checkuser" "$url"; then
        chmod +x "/bin/checkuser"
        log SUCCESS "CheckUser installed"
    else
        log ERROR "Failed to download CheckUser"
        return 1
    fi

    return 0
}

# Disable CheckUser service
disable_checkuser() {
    log INFO "Disabling CheckUser service"

    [[ -f "/bin/checkuser" ]] && rm "/bin/checkuser"

    log SUCCESS "CheckUser disabled"
    return 0
}
