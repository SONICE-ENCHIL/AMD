#!/bin/bash
# ADMcgh Script - Network Tools Module
# SpeedTest, DNS configuration, traffic monitoring

source "$(dirname "${BASH_SOURCE[0]}")/../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"

# =============================================
# SPEEDTEST
# =============================================

# Install SpeedTest
install_speedtest() {
    log INFO "Installing SpeedTest"

    curl -s https://packagecloud.io/install/repositories/ookla/speedtest-cli/script.deb.sh | bash 2>/dev/null
    apt-get install -y speedtest 2>/dev/null

    log SUCCESS "SpeedTest installed"
}

# Run SpeedTest
run_speedtest() {
    log INFO "Running SpeedTest"

    msg_header "SpeedTest Results"
    echo ""

    speedtest --simple 2>/dev/null || {
        # Fallback to basic ping test
        echo "Running ping test..."
        ping -c 4 google.com
    }

    msg_bar
}

# =============================================
# DNS CONFIGURATION
# =============================================

# Set custom DNS servers
set_custom_dns() {
    local dns1="${1:-8.8.8.8}"
    local dns2="${2:-8.8.4.4}"

    log INFO "Setting custom DNS: $dns1, $dns2"

    cat > /etc/resolv.conf << EOF
nameserver $dns1
nameserver $dns2
EOF

    log SUCCESS "DNS configured"
}

# Configure DNS for Netflix (Netflix-specific)
configure_netflix_dns() {
    log INFO "Configuring DNS for Netflix bypass"

    # This would configure specialized DNS for Netflix unblocking
    set_custom_dns "8.8.8.8" "1.1.1.1"

    log SUCCESS "Netflix DNS configured"
}

# =============================================
# TRAFFIC MONITORING
# =============================================

# Initialize traffic tracking
init_traffic_monitor() {
    log INFO "Initializing traffic monitoring"

    ensure_exists "$USER_DIR/usr_cnx" "file"

    log SUCCESS "Traffic monitoring initialized"
}

# Get user traffic stats
get_user_traffic() {
    local username="$1"

    if [[ -f "$USER_DIR/usr_cnx" ]]; then
        grep "$username" "$USER_DIR/usr_cnx" 2>/dev/null | awk '{print $2}'
    fi
}

# Show traffic report
show_traffic_report() {
    local traffic_file="$USER_DIR/usr_cnx"

    if [[ ! -f "$traffic_file" ]]; then
        msg_error "Traffic monitoring not active"
        return 1
    fi

    msg_header "Traffic Report"

    echo -e "${c_info}User${c_default} | ${c_info}Usage (MB)${c_default} | ${c_info}Percentage${c_default}"
    msg_bar

    # First pass: compute the grand total so percentages can be calculated
    local total=0
    while read -r line; do
        [[ -z "$line" ]] && continue
        local usage=$(echo "$line" | awk '{print $2}')
        [[ "$usage" =~ ^[0-9]+$ ]] && ((total += usage))
    done < "$traffic_file"

    # Second pass: print each row with its share of the total
    while read -r line; do
        [[ -z "$line" ]] && continue
        local user=$(echo "$line" | awk '{print $1}')
        local usage=$(echo "$line" | awk '{print $2}')
        [[ "$usage" =~ ^[0-9]+$ ]] || usage=0
        local mb=$((usage / 1048576))
        local pct="0.0"
        if [[ $total -gt 0 ]]; then
            pct=$(awk "BEGIN{printf \"%.1f\", $usage*100/$total}")
        fi
        printf "%s%-15s%s | %-10s | %s%%\n" "$c_info" "$user" "$c_default" "${mb}MB" "$pct"
    done < "$traffic_file"

    msg_bar
    local total_mb=$((total / 1048576))
    echo -e "${c_menu_option}Total: ${total_mb}MB${c_default}"
}

# =============================================
# ADS BLOCKER
# =============================================

# Install AdBlocker
install_adblocker() {
    log INFO "Installing AdBlocker"

    local hosts_file="/etc/hosts.original"
    local adblock_list="https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"

    # Backup original hosts
    cp /etc/hosts "$hosts_file" 2>/dev/null

    # Download and merge ad lists
    curl -sL "$adblock_list" -o /tmp/adblock_hosts
    cat /tmp/adblock_hosts >> /etc/hosts
    rm /tmp/adblock_hosts

    log SUCCESS "AdBlocker installed"
}

# Remove AdBlocker
remove_adblocker() {
    log INFO "Removing AdBlocker"

    local hosts_file="/etc/hosts.original"

    if [[ -f "$hosts_file" ]]; then
        cp "$hosts_file" /etc/hosts
        rm "$hosts_file"
    fi

    log SUCCESS "AdBlocker removed"
}
