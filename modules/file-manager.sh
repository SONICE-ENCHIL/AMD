#!/bin/bash
# ADMcgh Script - File Manager Module
# Handles Apache/Nginx web hosting and FileBrowser

source "$(dirname "${BASH_SOURCE[0]}")/../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"

# =============================================
# APACHE / NGINX WEB SERVER
# =============================================

# Install Apache
install_apache() {
    local port="${1:-81}"

    log INFO "Installing Apache on port $port"

    apt-get update -qq
    apt-get install -y apache2 2>/dev/null

    mkdir -p /var/www/html

    # Configure port
    cat > /etc/apache2/ports.conf << EOF
Listen $port
EOF

    systemctl restart apache2

    log SUCCESS "Apache installed on port $port"
}

# Install Nginx (replacement for Apache)
install_nginx() {
    local port="${1:-81}"

    log INFO "Installing Nginx on port $port"

    systemctl stop apache2 2>/dev/null
    apt-get remove -y apache2 2>/dev/null

    apt-get install -y nginx 2>/dev/null

    cat > /etc/nginx/sites-available/default << EOF
server {
    listen $port default_server;
    listen [::]:$port default_server;

    root /var/www/html;
    index index.html index.htm;

    server_name _;

    location / {
        try_files \$uri \$uri/ =404;
    }
}
EOF

    systemctl restart nginx

    log SUCCESS "Nginx installed on port $port"
}

# Upload file to web server
upload_file() {
    local file="$1"

    if [[ ! -f "$file" ]]; then
        log ERROR "File not found: $file"
        return 1
    fi

    log INFO "Uploading file: $file"

    mkdir -p /var/www/html
    cp "$file" "/var/www/html/$(basename "$file")"

    local ip=$(get_public_ip)
    local port=81
    local filename=$(basename "$file")

    log SUCCESS "File uploaded: http://$ip:$port/$filename"
}

# Remove file from web server
remove_file() {
    local filename="$1"

    log INFO "Removing file: $filename"

    rm -f "/var/www/html/$filename"

    log SUCCESS "File removed"
}

# List uploaded files
list_files() {
    log INFO "Listing uploaded files"

    msg_header "Uploaded Files"

    local count=1
    for file in /var/www/html/*; do
        if [[ -f "$file" ]] && [[ "$(basename "$file")" != "index.html" ]]; then
            local filename=$(basename "$file")
            local ip=$(get_public_ip)
            echo -e "${c_info}[$count]${c_default} $filename"
            echo -e "    ${c_success}http://$ip:81/$filename${c_default}"
            ((count++))
        fi
    done

    msg_bar
}

# =============================================
# FILEBROWSER
# =============================================

# Install FileBrowser
install_filebrowser() {
    log INFO "Installing FileBrowser"

    curl -fsSL https://raw.githubusercontent.com/filebrowser/get/master/get.sh | bash 2>/dev/null

    log SUCCESS "FileBrowser installed"
}

# Start FileBrowser
start_filebrowser() {
    local port="${1:-8080}"

    log INFO "Starting FileBrowser on port $port"

    nohup filebrowser -a 0.0.0.0 -b / -p "$port" -r /root/ > /var/log/filebrowser.log 2>&1 &

    local ip=$(get_public_ip)
    log SUCCESS "FileBrowser running at http://$ip:$port"
    log INFO "Default credentials: admin / admin"
}

# Stop FileBrowser
stop_filebrowser() {
    log INFO "Stopping FileBrowser"

    pkill -f filebrowser

    log SUCCESS "FileBrowser stopped"
}
