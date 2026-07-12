#!/bin/bash
# ADMcgh Script - Color & Styling Utilities Library
# Provides color functions and text formatting

source "$(dirname "${BASH_SOURCE[0]}")/../config/colors.conf"

# Print colored message with prefix
msg() {
    local color="$1"
    local message="$2"
    echo -e "${color}${message}${c_default}"
}

# Print success message (green)
msg_success() {
    msg "${c_success}" "✓ $1"
}

# Print error message (red)
msg_error() {
    msg "${c_error}" "✗ $1"
}

# Print warning message (yellow)
msg_warning() {
    msg "${c_warning}" "⚠ $1"
}

# Print info message (cyan)
msg_info() {
    msg "${c_info}" "ℹ $1"
}

# Print horizontal bar
msg_bar() {
    echo -e "${c_menu_header}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${c_default}"
}

# Print section header
msg_header() {
    echo ""
    msg_bar
    msg "${c_menu_header}" "  $1"
    msg_bar
}

# Print colored option number
print_option() {
    local num="$1"
    local text="$2"
    local status="${3:-}"

    if [[ -z "$status" ]]; then
        echo -e "${c_menu_bracket}[${c_info}${num}${c_menu_bracket}]${c_menu_arrow} ➮ ${c_menu_option}${text}${c_default}"
    else
        echo -e "${c_menu_bracket}[${c_info}${num}${c_menu_bracket}]${c_menu_arrow} ➮ ${c_menu_option}${text}${c_default} ${status}"
    fi
}

# Center text on screen
print_center() {
    local text="$1"
    local color="${2:-$c_menu_option}"
    local width=$(tput cols)
    local text_length=${#text}
    local padding=$(( ($width - $text_length) / 2 ))

    printf "%${padding}s" ""
    msg "${color}" "$text"
}

# Animated spinner
start_spinner() {
    local frames=('⠋' '⠙' '⠹' '⠸' '⠼' '⠴' '⠦' '⠧' '⠇' '⠏')
    local i=0

    setterm -cursor off 2>/dev/null

    while true; do
        echo -ne "\r${c_info}${frames[$i]}${c_default} Processing..."
        i=$(( (i + 1) % ${#frames[@]} ))
        sleep 0.1
    done &

    export SPINNER_PID=$!
}

stop_spinner() {
    if [[ -n "$SPINNER_PID" ]]; then
        kill $SPINNER_PID 2>/dev/null
        setterm -cursor on 2>/dev/null
        echo -ne "\r"
    fi
}

# Progress bar
progress_bar() {
    local current="$1"
    local total="$2"
    local width=30

    local percentage=$(( (current * 100) / total ))
    local filled=$(( (width * current) / total ))
    local empty=$(( width - filled ))

    echo -ne "\r${c_info}["
    printf "%${filled}s" | tr ' ' '█'
    printf "%${empty}s" | tr ' ' '░'
    echo -ne "]${c_default} ${percentage}%"
}
