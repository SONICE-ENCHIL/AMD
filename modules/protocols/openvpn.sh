#!/bin/bash
# ADMcgh Script - OpenVPN Protocol Module
# Installs and configures OpenVPN

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install OpenVPN
install_openvpn() {
    log INFO "Installing OpenVPN"

    apt-get update -qq
    apt-get install -y openvpn easy-rsa 2>/dev/null

    log SUCCESS "OpenVPN installed"
}

# Configure OpenVPN server
configure_openvpn() {
    local port="${1:-$OPENVPN_PORT}"
    local protocol="${2:-udp}"

    log INFO "Configuring OpenVPN on port $port ($protocol)"

    # Set up an easy-rsa working directory
    if command -v make-cadir &>/dev/null; then
        rm -rf /etc/openvpn/easy-rsa
        make-cadir /etc/openvpn/easy-rsa &>/dev/null
    else
        cp -r /usr/share/easy-rsa /etc/openvpn/easy-rsa 2>/dev/null
    fi

    cd /etc/openvpn/easy-rsa 2>/dev/null || { log ERROR "easy-rsa not found - install first"; return 1; }

    # Build PKI: CA, DH params, server cert, and a TLS-auth key
    export EASYRSA_BATCH=1
    ./easyrsa init-pki &>/dev/null
    ./easyrsa build-ca nopass &>/dev/null
    ./easyrsa gen-dh &>/dev/null
    ./easyrsa build-server-full server nopass &>/dev/null
    openvpn --genkey --secret /etc/openvpn/ta.key 2>/dev/null || \
        openvpn --genkey secret /etc/openvpn/ta.key 2>/dev/null

    cp pki/ca.crt pki/dh.pem pki/issued/server.crt pki/private/server.key /etc/openvpn/ 2>/dev/null

    # Server config
    cat > /etc/openvpn/server.conf << EOF
port $port
proto $protocol
dev tun
ca ca.crt
cert server.crt
key server.key
dh dh.pem
tls-auth ta.key 0
topology subnet
server 10.8.0.0 255.255.255.0
push "redirect-gateway def1 bypass-dhcp"
push "dhcp-option DNS 8.8.8.8"
keepalive 10 120
cipher AES-256-GCM
persist-key
persist-tun
status /etc/openvpn/openvpn-status.log
verb 3
EOF

    # Client template consumed by create_ovpn_client (this was missing before)
    local ip=$(get_public_ip)
    cat > /etc/openvpn/client-common.txt << EOF
client
dev tun
proto $protocol
remote $ip $port
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
cipher AES-256-GCM
verb 3
EOF

    # Enable IP forwarding and NAT so clients can route out
    sysctl -w net.ipv4.ip_forward=1 &>/dev/null
    grep -q '^net.ipv4.ip_forward=1' /etc/sysctl.conf || echo 'net.ipv4.ip_forward=1' >> /etc/sysctl.conf
    local nic=$(ip route 2>/dev/null | awk '/default/{print $5; exit}')
    if [[ -n "$nic" ]]; then
        iptables -t nat -C POSTROUTING -s 10.8.0.0/24 -o "$nic" -j MASQUERADE 2>/dev/null || \
            iptables -t nat -A POSTROUTING -s 10.8.0.0/24 -o "$nic" -j MASQUERADE 2>/dev/null
    fi

    systemctl enable openvpn@server &>/dev/null
    systemctl restart openvpn@server

    log SUCCESS "OpenVPN configured on port $port ($protocol)"
}

# Create OpenVPN client certificate + inline .ovpn profile
create_ovpn_client() {
    local client_name="$1"

    if [[ -z "$client_name" ]]; then
        log ERROR "Client name is required"
        return 1
    fi

    if [[ ! -f /etc/openvpn/client-common.txt ]]; then
        log ERROR "OpenVPN is not configured - run configure first"
        return 1
    fi

    log INFO "Creating OpenVPN client: $client_name"

    cd /etc/openvpn/easy-rsa 2>/dev/null || { log ERROR "easy-rsa dir missing"; return 1; }
    export EASYRSA_BATCH=1
    ./easyrsa build-client-full "$client_name" nopass &>/dev/null

    # Assemble a self-contained .ovpn with certs/keys inlined
    local out="$HOME/${client_name}.ovpn"
    {
        cat /etc/openvpn/client-common.txt
        echo "<ca>";       cat pki/ca.crt;                        echo "</ca>"
        echo "<cert>";     cat "pki/issued/${client_name}.crt";   echo "</cert>"
        echo "<key>";      cat "pki/private/${client_name}.key";  echo "</key>"
        echo "<tls-auth>"; cat /etc/openvpn/ta.key;               echo "</tls-auth>"
        echo "key-direction 1"
    } > "$out"

    log SUCCESS "OpenVPN client created: $out"
}

# Check OpenVPN status
check_openvpn_status() {
    if is_service_running "openvpn@server" >/dev/null; then
        msg_success "OpenVPN is running"
        return 0
    else
        msg_error "OpenVPN is not running"
        return 1
    fi
}

# Uninstall OpenVPN
uninstall_openvpn() {
    log INFO "Uninstalling OpenVPN"

    systemctl stop openvpn@server 2>/dev/null
    systemctl disable openvpn@server 2>/dev/null
    apt-get remove -y openvpn easy-rsa 2>/dev/null

    log SUCCESS "OpenVPN uninstalled"
}
