#!/bin/bash
# ADMcgh Script - User Management Module
# Handles SSH/Dropbear user creation, deletion, and management

source "$(dirname "${BASH_SOURCE[0]}")/../lib/colors.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/ui.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/system.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../lib/helpers.sh"
source "$(dirname "${BASH_SOURCE[0]}")/../config/defaults.conf"

# Add new SSH user
add_user() {
    local username="$1"
    local password="$2"
    local expiry_days="${3:-$DEFAULT_USER_EXPIRY}"
    local connection_limit="${4:-$DEFAULT_CONNECTION_LIMIT}"

    if [[ -z "$username" ]] || [[ -z "$password" ]]; then
        log ERROR "Username and password are required"
        return 1
    fi

    if id "$username" &>/dev/null; then
        log ERROR "User already exists: $username"
        return 1
    fi

    log INFO "Creating user: $username"

    local expiry_date=$(date -d "+$expiry_days days" '+%Y-%m-%d')
    local encrypted_pass=$(echo "$password" | openssl passwd -1 -stdin)

    # Create user
    if useradd -M -s /bin/false -d "$DEFAULT_HOME" -e "$expiry_date" "$username" 2>/dev/null; then
        echo "$username:$encrypted_pass" | chpasswd -e
        log SUCCESS "User created: $username (expires: $expiry_date)"

        # Store user info
        ensure_exists "$USER_DIR" "dir"
        echo "password: $password" > "$USER_DIR/$username"
        echo "limit: $connection_limit" >> "$USER_DIR/$username"
        echo "expires: $expiry_date" >> "$USER_DIR/$username"

        return 0
    else
        log ERROR "Failed to create user: $username"
        return 1
    fi
}

# Delete user
delete_user() {
    local username="$1"

    if [[ -z "$username" ]]; then
        log ERROR "Username is required"
        return 1
    fi

    if ! id "$username" &>/dev/null; then
        log ERROR "User does not exist: $username"
        return 1
    fi

    log INFO "Deleting user: $username"

    if userdel -f "$username" 2>/dev/null; then
        log SUCCESS "User deleted: $username"

        # Clean up user data
        [[ -f "$USER_DIR/$username" ]] && rm "$USER_DIR/$username"

        # Kill active sessions
        pkill -u "$username" 2>/dev/null

        return 0
    else
        log ERROR "Failed to delete user: $username"
        return 1
    fi
}

# List all SSH users
list_users() {
    log INFO "Listing SSH users"

    local users=$(grep 'home' /etc/passwd | grep 'false' | grep -v 'syslog' | awk -F ':' '{print $1}')

    if [[ -z "$users" ]]; then
        echo "No SSH users found"
        return 0
    fi

    echo -e "${c_menu_header}Registered SSH Users:${c_default}\n"

    local count=1
    while IFS= read -r user; do
        local user_file="$USER_DIR/$user"
        local status="ACTIVE"
        local expiry="N/A"

        if [[ -f "$user_file" ]]; then
            expiry=$(grep "expires:" "$user_file" | awk '{print $2}')
        fi

        echo -e "${c_info}[$count]${c_default} ${c_menu_option}$user${c_default} (expires: $expiry)"
        ((count++))
    done <<< "$users"
}

# Renew user expiry date
renew_user() {
    local username="$1"
    local days="${2:-$DEFAULT_USER_EXPIRY}"

    if [[ -z "$username" ]]; then
        log ERROR "Username is required"
        return 1
    fi

    if ! id "$username" &>/dev/null; then
        log ERROR "User does not exist: $username"
        return 1
    fi

    log INFO "Renewing user: $username for $days days"

    local new_expiry=$(date -d "+$days days" '+%Y-%m-%d')

    if usermod -e "$new_expiry" "$username" 2>/dev/null; then
        log SUCCESS "User renewed: $username (new expiry: $new_expiry)"

        # Update user file
        if [[ -f "$USER_DIR/$username" ]]; then
            sed -i "s/expires:.*/expires: $new_expiry/" "$USER_DIR/$username"
        fi

        return 0
    else
        log ERROR "Failed to renew user: $username"
        return 1
    fi
}

# Change user password
change_password() {
    local username="$1"
    local new_password="$2"

    if [[ -z "$username" ]] || [[ -z "$new_password" ]]; then
        log ERROR "Username and password are required"
        return 1
    fi

    if ! id "$username" &>/dev/null; then
        log ERROR "User does not exist: $username"
        return 1
    fi

    log INFO "Changing password for user: $username"

    if echo "$username:$new_password" | chpasswd; then
        log SUCCESS "Password changed for user: $username"

        # Update user file
        if [[ -f "$USER_DIR/$username" ]]; then
            sed -i "s/password:.*/password: $new_password/" "$USER_DIR/$username"
        fi

        return 0
    else
        log ERROR "Failed to change password for user: $username"
        return 1
    fi
}

# Lock/unlock user account
lock_user() {
    local username="$1"
    local action="${2:-lock}"

    if [[ -z "$username" ]]; then
        log ERROR "Username is required"
        return 1
    fi

    if ! id "$username" &>/dev/null; then
        log ERROR "User does not exist: $username"
        return 1
    fi

    if [[ "$action" == "lock" ]]; then
        log INFO "Locking user: $username"
        if passwd -l "$username" &>/dev/null; then
            log SUCCESS "User locked: $username"
            return 0
        fi
    else
        log INFO "Unlocking user: $username"
        if passwd -u "$username" &>/dev/null; then
            log SUCCESS "User unlocked: $username"
            return 0
        fi
    fi

    log ERROR "Failed to $action user: $username"
    return 1
}

# Get user information
get_user_info() {
    local username="$1"

    if [[ -z "$username" ]]; then
        log ERROR "Username is required"
        return 1
    fi

    if ! id "$username" &>/dev/null; then
        log ERROR "User does not exist: $username"
        return 1
    fi

    local user_file="$USER_DIR/$username"
    local status="UNKNOWN"

    if passwd --status "$username" &>/dev/null; then
        local passwd_status=$(passwd --status "$username" | awk '{print $2}')
        [[ "$passwd_status" == "L" ]] && status="LOCKED" || status="ACTIVE"
    fi

    echo -e "${c_info}User Information:${c_default}"
    echo "Username: $username"
    echo "Status: $status"

    if [[ -f "$user_file" ]]; then
        cat "$user_file"
    fi
}

# Export users list
export_users() {
    local export_file="${1:-users_backup.txt}"

    log INFO "Exporting users to: $export_file"

    local users=$(grep 'home' /etc/passwd | grep 'false' | grep -v 'syslog' | awk -F ':' '{print $1}')

    echo "# ADMcgh User Backup - $(date)" > "$export_file"
    echo "# Export time: $(date)" >> "$export_file"
    echo "" >> "$export_file"

    while IFS= read -r user; do
        if [[ -f "$USER_DIR/$user" ]]; then
            echo "# User: $user" >> "$export_file"
            cat "$USER_DIR/$user" >> "$export_file"
            echo "" >> "$export_file"
        fi
    done <<< "$users"

    log SUCCESS "Users exported to: $export_file"
}
