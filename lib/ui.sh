#!/bin/bash
# ADMcgh Script - UI & Menu Utilities Library
# Provides menu rendering, dialogs, and interactive functions

source "$(dirname "${BASH_SOURCE[0]}")/../config/colors.conf"
source "$(dirname "${BASH_SOURCE[0]}")/colors.sh"

# Display menu with options
show_menu() {
    local title="$1"
    shift
    local options=("$@")

    msg_header "$title"

    local i=1
    for option in "${options[@]}"; do
        print_option "$i" "$option"
        ((i++))
    done

    msg_bar
    print_option "0" "BACK"
    msg_bar
}

# Get user selection from menu
get_selection() {
    local max="$1"
    local selection

    # Prompt goes to stderr so it displays but is not captured by $(get_selection ...)
    echo -ne "\n${c_info}Selection: ${c_default}" >&2
    read -r selection

    if [[ "$selection" =~ ^[0-9]+$ ]] && (( selection >= 0 && selection <= max )); then
        echo "$selection"
    else
        msg_error "Invalid selection. Please enter a number between 0 and $max" >&2
        return 1
    fi
}

# Display status with ON/OFF indicator
show_status() {
    local service="$1"
    local is_active="$2"

    if [[ "$is_active" == "true" ]]; then
        print_option "1" "$service" "${c_status_on}[ON]${c_default}"
    else
        print_option "1" "$service" "${c_status_off}[OFF]${c_default}"
    fi
}

# Confirmation dialog
confirm() {
    local message="$1"
    local default="${2:-n}"  # y or n

    local prompt
    if [[ "$default" == "y" ]]; then
        prompt="${c_warning}${message}${c_default} ${c_info}[Y/n]${c_default}: "
    else
        prompt="${c_warning}${message}${c_default} ${c_info}[y/N]${c_default}: "
    fi

    echo -ne "$prompt"
    read -r response

    if [[ -z "$response" ]]; then
        response="$default"
    fi

    [[ "$response" =~ ^[Yy]$ ]]
}

# Input dialog with optional default
input_dialog() {
    local prompt="$1"
    local default="${2:-}"
    local input

    if [[ -n "$default" ]]; then
        echo -ne "${c_info}${prompt}${c_default} [${c_success}${default}${c_default}]: " >&2
    else
        echo -ne "${c_info}${prompt}${c_default}: " >&2
    fi

    read -r input

    if [[ -z "$input" ]]; then
        echo "$default"
    else
        echo "$input"
    fi
}

# Selection list dialog
select_from_list() {
    local prompt="$1"
    shift
    local items=("$@")
    local index=1

    # Menu is drawn on stderr so only the chosen item is captured by callers
    msg_header "$prompt" >&2
    for item in "${items[@]}"; do
        print_option "$index" "$item" >&2
        ((index++))
    done
    msg_bar >&2

    local selection
    selection=$(get_selection "$((index - 1))")

    if [[ $? -eq 0 ]]; then
        echo "${items[$((selection - 1))]}"
    fi
}

# Progress notification
notify_progress() {
    local step="$1"
    local total="$2"
    local message="$3"

    local percent=$(( (step * 100) / total ))
    echo -ne "\r${c_info}[${percent}%]${c_default} $message                 "
}

# Loading spinner with message
loading() {
    local message="$1"
    local duration="${2:-5}"
    local frames=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
    local end=$((SECONDS + duration))

    while [[ $SECONDS -lt $end ]]; do
        for frame in "${frames[@]}"; do
            echo -ne "\r${c_info}${frame}${c_default} $message"
            sleep 0.1
        done
    done

    echo -ne "\r${c_success}✓${c_default} $message - Done!\n"
}

# Pause and wait for user
pause() {
    local message="${1:-Press ENTER to continue...}"
    echo -ne "${c_warning}${message}${c_default}"
    read -r
}

# Clear last N lines
clear_lines() {
    local count="${1:-1}"
    for ((i = 0; i < count; i++)); do
        tput cuu1 && tput dl1
    done
}

# Display warning box
show_warning() {
    local title="$1"
    local message="$2"

    msg_bar
    msg "${c_warning}" "  ⚠ WARNING: $title"
    msg_bar
    msg "${c_default}" "  $message"
    msg_bar
}

# Display error box
show_error() {
    local title="$1"
    local message="$2"

    msg_bar
    msg "${c_error}" "  ✗ ERROR: $title"
    msg_bar
    msg "${c_default}" "  $message"
    msg_bar
}

# Display info box
show_info() {
    local title="$1"
    local message="$2"

    msg_bar
    msg "${c_info}" "  ℹ $title"
    msg_bar
    msg "${c_default}" "  $message"
    msg_bar
}
