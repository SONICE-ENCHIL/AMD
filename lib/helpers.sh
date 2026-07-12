#!/bin/bash
# ADMcgh Script - Helper Utilities Library
# General purpose utility functions

source "$(dirname "${BASH_SOURCE[0]}")/../config/colors.conf"
source "$(dirname "${BASH_SOURCE[0]}")/colors.sh"

# Log message to file and console
log() {
    local level="$1"
    shift
    local message="$@"
    local timestamp=$(date '+%Y-%m-%d %H:%M:%S')
    local log_file="${LOG_DIR}/admcgh.log"

    mkdir -p "${LOG_DIR}" 2>/dev/null

    case "$level" in
        INFO)
            echo -e "${c_info}[INFO]${c_default} $message" | tee -a "$log_file"
            ;;
        WARN)
            echo -e "${c_warning}[WARN]${c_default} $message" | tee -a "$log_file"
            ;;
        ERROR)
            echo -e "${c_error}[ERROR]${c_default} $message" | tee -a "$log_file"
            ;;
        SUCCESS)
            echo -e "${c_success}[SUCCESS]${c_default} $message" | tee -a "$log_file"
            ;;
        *)
            echo -e "[${level}] $message" | tee -a "$log_file"
            ;;
    esac

    echo "[$timestamp] [$level] $message" >> "$log_file"
}

# Execute command and log result
run_command() {
    local cmd="$1"
    local description="${2:-Executing: $cmd}"

    log INFO "$description"

    if output=$(eval "$cmd" 2>&1); then
        log SUCCESS "$description completed successfully"
        echo "$output"
        return 0
    else
        log ERROR "$description failed"
        echo "$output"
        return 1
    fi
}

# Wait for process to complete with timeout
wait_for_process() {
    local process_name="$1"
    local timeout="${2:-300}"  # 5 minutes default
    local elapsed=0

    while pgrep -f "$process_name" > /dev/null; do
        if [[ $elapsed -ge $timeout ]]; then
            log ERROR "Process $process_name timed out after ${timeout}s"
            return 1
        fi
        sleep 1
        ((elapsed++))
    done

    log SUCCESS "Process $process_name completed"
    return 0
}

# Backup a file
backup_file() {
    local file="$1"
    local backup_dir="${BACKUP_DIR}"

    if [[ ! -f "$file" ]]; then
        log ERROR "File not found: $file"
        return 1
    fi

    mkdir -p "$backup_dir"
    local timestamp=$(date '+%Y%m%d_%H%M%S')
    local filename=$(basename "$file")
    local backup_path="${backup_dir}/${filename}.${timestamp}.bak"

    cp "$file" "$backup_path"
    log SUCCESS "Backup created: $backup_path"
    echo "$backup_path"
}

# Restore a file from backup
restore_file() {
    local backup_path="$1"
    local original_path="$2"

    if [[ ! -f "$backup_path" ]]; then
        log ERROR "Backup file not found: $backup_path"
        return 1
    fi

    cp "$backup_path" "$original_path"
    log SUCCESS "File restored from backup: $original_path"
}

# Check if user is root
require_root() {
    if [[ $EUID -ne 0 ]]; then
        log ERROR "This operation requires root privileges"
        echo "Please run with sudo or as root user"
        exit 1
    fi
}

# Check if file/directory exists
ensure_exists() {
    local path="$1"
    local type="${2:-file}"  # file or dir

    if [[ "$type" == "dir" ]]; then
        if [[ ! -d "$path" ]]; then
            log INFO "Creating directory: $path"
            mkdir -p "$path"
        fi
    else
        if [[ ! -f "$path" ]]; then
            log ERROR "Required file not found: $path"
            return 1
        fi
    fi
}

# Reload service
reload_service() {
    local service="$1"

    log INFO "Reloading service: $service"

    if systemctl reload "$service" 2>/dev/null; then
        log SUCCESS "Service reloaded: $service"
        return 0
    else
        log ERROR "Failed to reload service: $service"
        return 1
    fi
}

# Restart service
restart_service() {
    local service="$1"

    log INFO "Restarting service: $service"

    if systemctl restart "$service" 2>/dev/null; then
        log SUCCESS "Service restarted: $service"
        return 0
    else
        log ERROR "Failed to restart service: $service"
        return 1
    fi
}

# Stop service
stop_service() {
    local service="$1"

    log INFO "Stopping service: $service"

    if systemctl stop "$service" 2>/dev/null; then
        log SUCCESS "Service stopped: $service"
        return 0
    else
        log ERROR "Failed to stop service: $service"
        return 1
    fi
}

# Start service
start_service() {
    local service="$1"

    log INFO "Starting service: $service"

    if systemctl start "$service" 2>/dev/null; then
        log SUCCESS "Service started: $service"
        return 0
    else
        log ERROR "Failed to start service: $service"
        return 1
    fi
}

# Enable service on boot
enable_service() {
    local service="$1"

    log INFO "Enabling service on boot: $service"

    if systemctl enable "$service" 2>/dev/null; then
        log SUCCESS "Service enabled: $service"
        return 0
    else
        log ERROR "Failed to enable service: $service"
        return 1
    fi
}

# Disable service on boot
disable_service() {
    local service="$1"

    log INFO "Disabling service on boot: $service"

    if systemctl disable "$service" 2>/dev/null; then
        log SUCCESS "Service disabled: $service"
        return 0
    else
        log ERROR "Failed to disable service: $service"
        return 1
    fi
}

# Generate random password
generate_password() {
    local length="${1:-16}"
    openssl rand -base64 "$length" | tr -d "=+/" | cut -c1-"$length"
}

# Format bytes to human readable
format_bytes() {
    local bytes="$1"
    local sizes=("B" "KB" "MB" "GB" "TB")
    local size_index=0

    while [[ $bytes -ge 1024 && $size_index -lt 4 ]]; do
        bytes=$((bytes / 1024))
        ((size_index++))
    done

    echo "${bytes}${sizes[$size_index]}"
}

# Obfuscate/encode string
obfuscate() {
    local string="$1"
    echo "$string" | sed 's/../\\x&/g;s/$/ /' | rev
}
