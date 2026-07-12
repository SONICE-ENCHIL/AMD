#!/bin/bash
# ADMcgh Script - Banner Management Module
# Handles SSH/Dropbear login banners and messages

source "$(dirname "${BASH_SOURCE[0]}")/../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"

# Create default banner
create_default_banner() {
    log INFO "Creating default banner"

    local banner_file="$BANNER_FILE"
    mkdir -p "$(dirname "$banner_file")"

    cat > "$banner_file" << 'EOF'
<p style="text-align: center;">
  <big><big><big><big><big><big>🐲</big></big></big></big></big></big>
</p>
<p style="text-align: center;">
  <strong><span style="color: #FF00FF;">ChumoGH&reg;</span> |&nbsp;</strong>
  <span style="color: #483D8B;"><strong>VPS Admin Panel</strong></span>
</p>
EOF

    log SUCCESS "Default banner created"
    sync_banner_to_services
}

# Sync banner to SSH and Dropbear
sync_banner_to_services() {
    log INFO "Syncing banner to SSH and Dropbear"

    local banner_file="$BANNER_FILE"

    if [[ ! -f "$banner_file" ]]; then
        log ERROR "Banner file not found: $banner_file"
        return 1
    fi

    # Update SSH config
    if grep -q "^Banner" "$SSHD_CONFIG" 2>/dev/null; then
        sed -i "s|^Banner.*|Banner $banner_file|g" "$SSHD_CONFIG"
    elif grep -q "^#Banner" "$SSHD_CONFIG" 2>/dev/null; then
        sed -i "s|^#Banner.*|Banner $banner_file|g" "$SSHD_CONFIG"
    else
        echo "Banner $banner_file" >> "$SSHD_CONFIG"
    fi

    # Sync to Dropbear
    mkdir -p /etc/dropbear
    cp "$banner_file" /etc/dropbear/banner

    # Restart services
    systemctl restart ssh 2>/dev/null
    systemctl restart dropbear 2>/dev/null

    log SUCCESS "Banner synced to services"
    return 0
}

# Create custom HTML banner
create_custom_banner() {
    local title="$1"
    local message="$2"
    local color="${3:-#FF00FF}"

    log INFO "Creating custom banner"

    cat > "$BANNER_FILE" << EOF
<p style="text-align: center;">
  <big><big><big><big><big><big>🐲</big></big></big></big></big></big>
</p>
<p style="text-align: center;">
  <strong><span style="color: $color;">$title</span></strong>
</p>
<p style="text-align: center;">
  <span style="color: #483D8B;">$message</span>
</p>
EOF

    log SUCCESS "Custom banner created"
    sync_banner_to_services
}

# Delete banner
delete_banner() {
    log INFO "Deleting banner"

    [[ -f "$BANNER_FILE" ]] && rm "$BANNER_FILE"
    [[ -f "/etc/dropbear/banner" ]] && echo "" > /etc/dropbear/banner

    systemctl restart ssh 2>/dev/null
    systemctl restart dropbear 2>/dev/null

    log SUCCESS "Banner deleted"
    return 0
}

# Show banner preview
show_banner() {
    if [[ -f "$BANNER_FILE" ]]; then
        msg_header "Current Banner"
        cat "$BANNER_FILE"
        msg_bar
    else
        log WARN "No banner configured"
    fi
}
