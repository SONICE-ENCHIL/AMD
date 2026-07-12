#!/bin/bash
# ADMcgh Script - System Tools Module
# TCP optimization, BBR, Fail2Ban, and system hardening

source "$(dirname "${BASH_SOURCE[0]}")/../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"

# =============================================
# TCP OPTIMIZATION (BBR / BBRPlus)
# =============================================

# Install TCP BBR
install_tcp_bbr() {
    log INFO "Installing TCP BBR optimization"

    # Backup sysctl.conf
    backup_file /etc/sysctl.conf

    cat >> /etc/sysctl.conf << 'EOF'

# ADMcgh TCP BBR Optimization
net.core.default_qdisc=fq
net.ipv4.tcp_congestion_control=bbr
net.ipv4.tcp_fastopen=3
net.ipv4.tcp_slow_start_after_idle=0
net.ipv4.tcp_notsent_lowat=131072
net.ipv4.tcp_window_scaling=1
net.ipv4.tcp_timestamps=1
net.ipv4.tcp_sack=1
net.core.rmem_max=16777216
net.core.wmem_max=16777216
net.ipv4.tcp_rmem=4096 87380 16777216
net.ipv4.tcp_wmem=4096 65536 16777216
net.core.netdev_max_backlog=16384
net.ipv4.tcp_mtu_probing=1
EOF

    sysctl -p &>/dev/null

    log SUCCESS "TCP BBR optimization enabled"
}

# Remove TCP BBR (restore defaults)
remove_tcp_bbr() {
    log INFO "Removing TCP BBR optimization"

    sed -i '/# ADMcgh TCP BBR Optimization/,/net.ipv4.tcp_mtu_probing=1/d' /etc/sysctl.conf
    sysctl -p &>/dev/null

    log SUCCESS "TCP BBR optimization removed"
}

# Check BBR status
check_bbr_status() {
    local current=$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null)

    if [[ "$current" == "bbr" ]]; then
        msg_success "BBR is active (current: $current)"
        return 0
    else
        msg_warning "BBR is not active (current: $current)"
        return 1
    fi
}

# =============================================
# FAIL2BAN
# =============================================

# Install Fail2Ban
install_fail2ban() {
    log INFO "Installing Fail2Ban"

    apt-get update -qq
    apt-get install -y fail2ban 2>/dev/null

    log SUCCESS "Fail2Ban installed"
}

# Configure Fail2Ban for SSH
configure_fail2ban() {
    log INFO "Configuring Fail2Ban for SSH"

    mkdir -p /etc/fail2ban

    cat > /etc/fail2ban/jail.local << 'EOF'
[DEFAULT]
bantime = 3600
findtime = 600
maxretry = 5
banaction = iptables-multiport

[sshd]
enabled = true
port = ssh,22
filter = sshd
logpath = /var/log/auth.log
maxretry = 3
EOF

    systemctl enable fail2ban
    systemctl restart fail2ban

    log SUCCESS "Fail2Ban configured for SSH"
}

# Check Fail2Ban status
check_fail2ban_status() {
    if is_service_running "fail2ban" >/dev/null; then
        local banned=$(fail2ban-client status sshd 2>/dev/null | grep "Currently banned" | awk '{print $NF}')
        msg_success "Fail2Ban is running (${banned:-0} banned)"
        return 0
    else
        msg_error "Fail2Ban is not running"
        return 1
    fi
}

# =============================================
# SYSTEM OPTIMIZATION
# =============================================

# Optimize system resources
optimize_system() {
    log INFO "Optimizing system resources"

    # Clear caches
    sync
    echo 3 > /proc/sys/vm/drop_caches
    sysctl -w vm.drop_caches=3 &>/dev/null
    sysctl -w vm.drop_caches=0 &>/dev/null

    # Clear temp files
    rm -rf /tmp/*

    # Swap management
    swapoff -a && swapon -a

    # Kill hung processes
    killall kswapd0 2>/dev/null
    killall ksoftirqd 2>/dev/null

    log SUCCESS "System optimized"
}

# Create swap file
create_swap() {
    local size="${1:-2G}"

    log INFO "Creating swap file of size $size"

    if [[ -f /swapfile ]]; then
        log WARN "Swap file already exists"
        return 0
    fi

    # Prefer fallocate; fall back to dd with a size parsed to MB (handles G/M suffix)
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

    log SUCCESS "Swap file created: $size"
}

# =============================================
# FIX SSH
# =============================================

# Fix SSH configuration
fix_ssh() {
    log INFO "Fixing SSH configuration"

    local sshd_config="$SSHD_CONFIG"

    # Backup
    backup_file "$sshd_config"

    # Reset to clean config
    cat > "$sshd_config" << 'EOF'
Port 22
Protocol 2
PermitRootLogin yes
PasswordAuthentication yes
PubkeyAuthentication yes
PermitEmptyPasswords no
ChallengeResponseAuthentication no
X11Forwarding yes
UsePAM yes
PrintMotd no
TCPKeepAlive yes
EOF

    # Add to valid shells
    grep -q "/bin/false" /etc/shells || echo "/bin/false" >> /etc/shells
    grep -q "/usr/sbin/nologin" /etc/shells || echo "/usr/sbin/nologin" >> /etc/shells

    systemctl restart ssh

    log SUCCESS "SSH fixed"
}

# Fix root password (for cloud providers)
fix_root_password() {
    log INFO "Setting root password"

    local new_password="${1:-$(generate_password 12)}"

    echo "root:$new_password" | chpasswd

    echo "Root password set to: $new_password"
    log SUCCESS "Root password updated"
}
