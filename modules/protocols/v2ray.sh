#!/bin/bash
# ADMcgh Script - V2Ray Protocol Module
# Installs and configures V2Ray/XRay proxy

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install V2Ray
install_v2ray() {
    log INFO "Installing V2Ray"

    bash <(curl -L https://raw.githubusercontent.com/v2fly/fhs-install-v2ray/master/install-release.sh) 2>/dev/null

    log SUCCESS "V2Ray installed"
}

# Configure V2Ray server
configure_v2ray() {
    local port="${1:-10086}"
    local protocol="${2:-vmess}"

    log INFO "Configuring V2Ray on port $port ($protocol)"

    mkdir -p /etc/v2ray

    # UUID for the client; fall back to /proc if uuidgen isn't installed
    local uuid
    if command -v uuidgen &>/dev/null; then
        uuid=$(uuidgen)
    else
        uuid=$(cat /proc/sys/kernel/random/uuid)
    fi

    cat > /etc/v2ray/config.json << EOF
{
  "inbounds": [
    {
      "port": $port,
      "protocol": "$protocol",
      "settings": {
        "clients": [
          {
            "id": "$uuid",
            "level": 1,
            "alterId": 64
          }
        ]
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "settings": {}
    },
    {
      "protocol": "blackhole",
      "settings": {},
      "tag": "blocked"
    }
  ],
  "routing": {
    "rules": [
      {
        "type": "field",
        "outboundTag": "blocked",
        "ip": [
          "geoip:private"
        ]
      }
    ]
  }
}
EOF

    systemctl enable v2ray
    systemctl restart v2ray

    log SUCCESS "V2Ray configured"
}

# Check V2Ray status
check_v2ray_status() {
    if is_service_running "v2ray" >/dev/null; then
        msg_success "V2Ray is running"
        return 0
    else
        msg_error "V2Ray is not running"
        return 1
    fi
}

# Uninstall V2Ray
uninstall_v2ray() {
    log INFO "Uninstalling V2Ray"

    systemctl stop v2ray 2>/dev/null
    systemctl disable v2ray 2>/dev/null
    bash <(curl -L https://raw.githubusercontent.com/v2fly/fhs-install-v2ray/master/install-release.sh) --remove 2>/dev/null

    log SUCCESS "V2Ray uninstalled"
}
