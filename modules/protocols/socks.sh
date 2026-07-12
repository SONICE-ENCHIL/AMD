#!/bin/bash
# ADMcgh Script - SOCKS Protocol Module
# Installs and configures SOCKS5 proxy and Python SOCKS server

source "$(dirname "${BASH_SOURCE[0]}")/../../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../../config/defaults.conf"

# Install SOCKS5 server
install_socks5() {
    log INFO "Installing SOCKS5 server"

    apt-get update -qq
    apt-get install -y python3 python3-pip 2>/dev/null
    pip3 install pysocks 2>/dev/null

    log SUCCESS "SOCKS5 server installed"
}

# Configure SOCKS5 server
configure_socks5() {
    local port="${1:-1080}"
    local bind_ip="${2:-0.0.0.0}"

    log INFO "Configuring SOCKS5 on $bind_ip:$port"

    mkdir -p /usr/local/socks5

    cat > /usr/local/socks5/server.py << 'EOF'
#!/usr/bin/env python3
import socket
import threading
import sys
from struct import unpack, pack

def handle_client(client_socket, addr):
    remote = None
    try:
        # SOCKS5 negotiation
        data = client_socket.recv(256)
        if not data or data[0] != 5:
            return

        # Send auth response
        client_socket.send(b'\x05\x00')

        # Receive request
        data = client_socket.recv(256)
        if len(data) < 4 or data[1] != 1:  # CONNECT
            return

        # Parse destination
        if data[3] == 1:  # IPv4
            dest_addr = '.'.join(map(str, data[4:8]))
            dest_port = unpack('>H', data[8:10])[0]
        elif data[3] == 3:  # Domain
            domain_len = data[4]
            dest_addr = data[5:5+domain_len].decode()
            dest_port = unpack('>H', data[5+domain_len:7+domain_len])[0]
        else:  # Unsupported address type (e.g. IPv6) - reject and stop
            client_socket.send(b'\x05\x08\x00\x01\x00\x00\x00\x00\x00\x00')
            return

        # Connect to destination
        remote = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
        remote.connect((dest_addr, dest_port))

        # Send success response
        client_socket.send(b'\x05\x00\x00\x01\x00\x00\x00\x00\x00\x00')

        # Relay data
        while True:
            data = client_socket.recv(4096)
            if not data:
                break
            remote.send(data)
            response = remote.recv(4096)
            if not response:
                break
            client_socket.send(response)
    finally:
        client_socket.close()
        if remote is not None:
            remote.close()

if __name__ == '__main__':
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 1080
    server = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    server.bind(('0.0.0.0', port))
    server.listen(5)

    print(f"SOCKS5 server listening on port {port}")

    while True:
        client, addr = server.accept()
        thread = threading.Thread(target=handle_client, args=(client, addr))
        thread.daemon = True
        thread.start()
EOF

    chmod +x /usr/local/socks5/server.py

    log SUCCESS "SOCKS5 server configured"
}

# Start SOCKS5 server
start_socks5() {
    local port="${1:-1080}"

    log INFO "Starting SOCKS5 server on port $port"

    nohup python3 /usr/local/socks5/server.py "$port" > /var/log/socks5.log 2>&1 &

    log SUCCESS "SOCKS5 server started"
}

# Stop SOCKS5 server
stop_socks5() {
    log INFO "Stopping SOCKS5 server"

    pkill -f "python3 /usr/local/socks5/server.py"

    log SUCCESS "SOCKS5 server stopped"
}

# Uninstall SOCKS5
uninstall_socks5() {
    log INFO "Uninstalling SOCKS5"

    stop_socks5
    rm -rf /usr/local/socks5

    log SUCCESS "SOCKS5 uninstalled"
}
