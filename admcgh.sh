#!/bin/bash
# =============================================================================
# ADMcgh Script - Main Entry Point
# Advanced VPS & Linux Server Administration Script
# Powered by @ChumoGH  |  NEVER STOP LEARNING
# =============================================================================
#
# This is the main launcher. It loads the configuration, the shared libraries
# and every feature module, then presents the interactive administration menu.
#
# Usage:  sudo bash admcgh.sh
# =============================================================================

# Resolve the directory this script lives in (works when run directly or via a
# symlink such as /bin/cgh -> admcgh.sh).
ADMCGH_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export ADMCGH_ROOT

# -----------------------------------------------------------------------------
# Load configuration
# -----------------------------------------------------------------------------
source "${ADMCGH_ROOT}/config/defaults.conf"
source "${ADMCGH_ROOT}/config/colors.conf"

# -----------------------------------------------------------------------------
# Load shared libraries (order matters: colors -> helpers -> ui -> system)
# -----------------------------------------------------------------------------
source "${ADMCGH_ROOT}/lib/colors.sh"
source "${ADMCGH_ROOT}/lib/helpers.sh"
source "${ADMCGH_ROOT}/lib/ui.sh"
source "${ADMCGH_ROOT}/lib/system.sh"

# -----------------------------------------------------------------------------
# Load feature modules
# -----------------------------------------------------------------------------
source "${ADMCGH_ROOT}/modules/banner.sh"
source "${ADMCGH_ROOT}/modules/user-management.sh"
source "${ADMCGH_ROOT}/modules/user-limits.sh"
source "${ADMCGH_ROOT}/modules/system-tools.sh"
source "${ADMCGH_ROOT}/modules/network-tools.sh"
source "${ADMCGH_ROOT}/modules/file-manager.sh"
source "${ADMCGH_ROOT}/modules/beta-tools.sh"

# Protocol modules
source "${ADMCGH_ROOT}/modules/protocols/ssh.sh"
source "${ADMCGH_ROOT}/modules/protocols/dropbear.sh"
source "${ADMCGH_ROOT}/modules/protocols/squid.sh"
source "${ADMCGH_ROOT}/modules/protocols/ssl-stunnel.sh"
source "${ADMCGH_ROOT}/modules/protocols/openvpn.sh"
source "${ADMCGH_ROOT}/modules/protocols/v2ray.sh"
source "${ADMCGH_ROOT}/modules/protocols/trojan.sh"
source "${ADMCGH_ROOT}/modules/protocols/shadowsocks.sh"
source "${ADMCGH_ROOT}/modules/protocols/socks.sh"
source "${ADMCGH_ROOT}/modules/protocols/extras.sh"

# =============================================================================
# STARTUP CHECKS
# =============================================================================

# Ensure the script is running as root - every administrative action needs it.
require_root_or_exit() {
    if [[ $EUID -ne 0 ]]; then
        clear
        msg_bar
        msg "${c_error}" "        ⛑  Fatal Error!  ⛑"
        msg_bar
        msg "${c_warning}" "  This script must be run as root."
        echo ""
        msg "${c_info}" "  How to fix it - run one of:"
        msg "${c_menu_option}" "      sudo -i"
        msg "${c_menu_option}" "      sudo su"
        msg_bar
        exit 1
    fi
}

# =============================================================================
# DASHBOARD HEADER
# =============================================================================

# Render an ON/OFF badge for a boolean-ish value.
status_badge() {
    if [[ "$1" == "true" || "$1" == "on" || "$1" == "ON" ]]; then
        echo -e "${c_status_on}${STATUS_ON}${c_default}"
    else
        echo -e "${c_status_off}${STATUS_OFF}${c_default}"
    fi
}

# Draw the top information panel shown above the main menu.
show_dashboard() {
    clear

    local ip os arch cpu_cores
    ip="$(get_public_ip)"
    os="$(cat /etc/issue 2>/dev/null | cut -d ' ' -f 1,2 | head -1 | tr a-z A-Z)"
    [[ -z "$os" ]] && os="$(uname -s)"
    arch="$(uname -m)"
    cpu_cores="$(grep -c processor /proc/cpuinfo 2>/dev/null || echo '?')"

    msg_bar
    print_center "🐲  ${SCRIPT_NAME}  ${SCRIPT_VERSION}  🐲" "${c_highlight}"
    print_center "VPS Admin Panel  -  ${SCRIPT_AUTHOR}" "${c_info}"
    msg_bar

    echo -e "${c_menu_bracket} ∘ ${c_info}S.O:${c_menu_option} ${os}${c_menu_bracket}  ∘ ${c_info}Base:${c_menu_option} ${arch}${c_menu_bracket}  ∘ ${c_info}CPU:${c_menu_option} ${cpu_cores}"
    echo -e "${c_menu_bracket} ∘ ${c_info}IP:${c_menu_option} ${ip}${c_menu_bracket}  ∘ ${c_info}DATE:${c_menu_option} $(date +'%d/%m/%Y - %H:%M')"
    msg_bar

    # Live resource line (best-effort; skips silently if tools are missing)
    local mem_line
    mem_line="$(get_memory_info 2>/dev/null)"
    [[ -n "$mem_line" ]] && echo -e "${c_menu_bracket} ∘ ${c_info}RAM: ${c_menu_option}${mem_line}"
    local disk_line
    disk_line="$(get_disk_usage 2>/dev/null)"
    [[ -n "$disk_line" ]] && echo -e "${c_menu_bracket} ∘ ${c_info}DISK: ${c_menu_option}${disk_line}"
    msg_bar
}

# =============================================================================
# SUBMENU: USER MANAGEMENT
# =============================================================================
menu_user_management() {
    while true; do
        msg_header "USER MANAGEMENT"
        print_option "1" "Create user"
        print_option "2" "Delete user"
        print_option "3" "List users"
        print_option "4" "Renew user (extend expiry)"
        print_option "5" "Change password"
        print_option "6" "Lock / Unlock user"
        print_option "7" "Show user info"
        print_option "8" "Export users to file"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 8) || { pause; continue; }
        case "$sel" in
            1)
                local u p d l
                u=$(input_dialog "Username")
                p=$(input_dialog "Password" "$(generate_password 12)")
                d=$(input_dialog "Expiry in days" "$DEFAULT_USER_EXPIRY")
                l=$(input_dialog "Connection limit" "$DEFAULT_CONNECTION_LIMIT")
                add_user "$u" "$p" "$d" "$l"
                ;;
            2)
                local u; u=$(input_dialog "Username to delete")
                confirm "Delete user '$u'?" && delete_user "$u"
                ;;
            3) list_users ;;
            4)
                local u d
                u=$(input_dialog "Username to renew")
                d=$(input_dialog "Add days" "$DEFAULT_USER_EXPIRY")
                renew_user "$u" "$d"
                ;;
            5)
                local u p
                u=$(input_dialog "Username")
                p=$(input_dialog "New password" "$(generate_password 12)")
                change_password "$u" "$p"
                ;;
            6)
                local u a
                u=$(input_dialog "Username")
                a=$(input_dialog "Action (lock/unlock)" "lock")
                lock_user "$u" "$a"
                ;;
            7)
                local u; u=$(input_dialog "Username")
                get_user_info "$u"
                ;;
            8) export_users ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================================================
# SUBMENU: CONNECTION LIMITS / ONLINE CONTROL
# =============================================================================
menu_user_limits() {
    while true; do
        msg_header "CONNECTION LIMITS & ONLINE CONTROL"
        print_option "1" "Enable multilogin killer"
        print_option "2" "Disable multilogin killer"
        print_option "3" "Set per-user connection limit"
        print_option "4" "Show connection statistics"
        print_option "5" "List active connections"
        print_option "6" "Kill excess connections now"
        print_option "7" "Enable CheckUser (online counter)"
        print_option "8" "Disable CheckUser"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 8) || { pause; continue; }
        case "$sel" in
            1) enable_multilogin_killer ;;
            2) disable_multilogin_killer ;;
            3)
                local u l
                u=$(input_dialog "Username")
                l=$(input_dialog "Max simultaneous connections" "$DEFAULT_CONNECTION_LIMIT")
                set_connection_limit "$u" "$l"
                ;;
            4) show_connection_stats ;;
            5) get_active_connections ;;
            6) kill_excess_connections ;;
            7) enable_checkuser ;;
            8) disable_checkuser ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================================================
# SUBMENU: PROTOCOL INSTALLER
# =============================================================================
menu_protocols() {
    while true; do
        msg_header "PROTOCOL INSTALLER"
        print_option "1"  "OpenSSH"
        print_option "2"  "Dropbear"
        print_option "3"  "Squid Proxy"
        print_option "4"  "SSL / Stunnel"
        print_option "5"  "OpenVPN"
        print_option "6"  "V2Ray"
        print_option "7"  "Trojan"
        print_option "8"  "Shadowsocks"
        print_option "9"  "SOCKS5 Proxy"
        print_option "10" "Extra tunnels (SlowDNS / BadVPN / UDP / Chisel / Brook)"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 10) || { pause; continue; }
        case "$sel" in
            1)  protocol_actions "OpenSSH"      install_openssh    configure_openssh    check_openssh_status    uninstall_openssh ;;
            2)  protocol_actions "Dropbear"     install_dropbear   configure_dropbear   check_dropbear_status   uninstall_dropbear ;;
            3)  protocol_actions "Squid"        install_squid      configure_squid      check_squid_status      uninstall_squid ;;
            4)  protocol_actions "Stunnel"      install_stunnel    configure_stunnel    check_stunnel_status    uninstall_stunnel ;;
            5)  protocol_actions "OpenVPN"      install_openvpn    configure_openvpn    check_openvpn_status    uninstall_openvpn ;;
            6)  protocol_actions "V2Ray"        install_v2ray      configure_v2ray      check_v2ray_status      uninstall_v2ray ;;
            7)  protocol_actions "Trojan"       install_trojan     configure_trojan     check_trojan_status     uninstall_trojan ;;
            8)  protocol_actions "Shadowsocks"  install_shadowsocks configure_shadowsocks check_shadowsocks_status uninstall_shadowsocks ;;
            9)  menu_socks5 ;;
            10) menu_extras ;;
            0)  return 0 ;;
        esac
    done
}

# Generic install/configure/status/uninstall submenu for a protocol.
# Args: label install_fn configure_fn status_fn uninstall_fn
protocol_actions() {
    local label="$1" fn_install="$2" fn_config="$3" fn_status="$4" fn_uninstall="$5"
    while true; do
        msg_header "$label"
        print_option "1" "Install"
        print_option "2" "Configure"
        print_option "3" "Status"
        print_option "4" "Uninstall"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 4) || { pause; continue; }
        case "$sel" in
            1) "$fn_install" ;;
            2) "$fn_config" ;;
            3) "$fn_status" ;;
            4) confirm "Uninstall $label?" && "$fn_uninstall" ;;
            0) return 0 ;;
        esac
        pause
    done
}

menu_socks5() {
    while true; do
        msg_header "SOCKS5 PROXY"
        print_option "1" "Install"
        print_option "2" "Configure"
        print_option "3" "Start"
        print_option "4" "Stop"
        print_option "5" "Uninstall"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 5) || { pause; continue; }
        case "$sel" in
            1) install_socks5 ;;
            2) configure_socks5 ;;
            3) start_socks5 ;;
            4) stop_socks5 ;;
            5) confirm "Uninstall SOCKS5?" && uninstall_socks5 ;;
            0) return 0 ;;
        esac
        pause
    done
}

menu_extras() {
    while true; do
        msg_header "EXTRA TUNNELS"
        print_option "1" "SlowDNS  (install + configure)"
        print_option "2" "BadVPN   (install + configure)"
        print_option "3" "UDP Custom (install + configure)"
        print_option "4" "Chisel   (install + configure)"
        print_option "5" "Brook    (install + configure)"
        print_option "6" "Show extra protocols status"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 6) || { pause; continue; }
        case "$sel" in
            1)
                local ns
                ns=$(input_dialog "SlowDNS nameserver (NS domain, e.g. dns.example.com)")
                install_slowdns && configure_slowdns "$ns"
                ;;
            2) install_badvpn && configure_badvpn ;;
            3) install_udp_custom && configure_udp_custom ;;
            4) install_chisel && configure_chisel ;;
            5) install_brook && configure_brook ;;
            6) get_extra_protocols_status ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================================================
# SUBMENU: SYSTEM TOOLS
# =============================================================================
menu_system_tools() {
    while true; do
        msg_header "SYSTEM TOOLS"
        print_option "1" "Install TCP BBR acceleration"
        print_option "2" "Remove TCP BBR"
        print_option "3" "Check BBR status"
        print_option "4" "Install & configure Fail2ban"
        print_option "5" "Check Fail2ban status"
        print_option "6" "Optimize system (RAM/cache/swap)"
        print_option "7" "Create swap file"
        print_option "8" "Fix SSH service"
        print_option "9" "Fix root password (cloud VPS)"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 9) || { pause; continue; }
        case "$sel" in
            1) install_tcp_bbr ;;
            2) remove_tcp_bbr ;;
            3) check_bbr_status ;;
            4) install_fail2ban && configure_fail2ban ;;
            5) check_fail2ban_status ;;
            6) optimize_system ;;
            7)
                local s; s=$(input_dialog "Swap size (e.g. 1G, 2G, 4G)" "2G")
                create_swap "$s"
                ;;
            8) fix_ssh ;;
            9) fix_root_password ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================================================
# SUBMENU: NETWORK TOOLS
# =============================================================================
menu_network_tools() {
    while true; do
        msg_header "NETWORK TOOLS"
        print_option "1" "Install Speedtest"
        print_option "2" "Run Speedtest"
        print_option "3" "Set custom DNS"
        print_option "4" "Configure Netflix DNS"
        print_option "5" "Traffic report"
        print_option "6" "Install ad-blocker"
        print_option "7" "Remove ad-blocker"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 7) || { pause; continue; }
        case "$sel" in
            1) install_speedtest ;;
            2) run_speedtest ;;
            3)
                local d1 d2
                d1=$(input_dialog "Primary DNS" "8.8.8.8")
                d2=$(input_dialog "Secondary DNS" "8.8.4.4")
                set_custom_dns "$d1" "$d2"
                ;;
            4) configure_netflix_dns ;;
            5) show_traffic_report ;;
            6) install_adblocker ;;
            7) remove_adblocker ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================================================
# SUBMENU: FILE MANAGER
# =============================================================================
menu_file_manager() {
    while true; do
        msg_header "FILE MANAGER & WEB HOSTING"
        print_option "1" "Install Apache"
        print_option "2" "Install Nginx"
        print_option "3" "Upload / place a file"
        print_option "4" "Remove a file"
        print_option "5" "List hosted files"
        print_option "6" "Install FileBrowser"
        print_option "7" "Start FileBrowser"
        print_option "8" "Stop FileBrowser"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 8) || { pause; continue; }
        case "$sel" in
            1) install_apache ;;
            2) install_nginx ;;
            3)
                local src; src=$(input_dialog "Path of file to host")
                upload_file "$src"
                ;;
            4)
                local f; f=$(input_dialog "File name to remove")
                remove_file "$f"
                ;;
            5) list_files ;;
            6) install_filebrowser ;;
            7) start_filebrowser ;;
            8) stop_filebrowser ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================================================
# SUBMENU: BANNER
# =============================================================================
menu_banner() {
    while true; do
        msg_header "LOGIN BANNER"
        print_option "1" "Create default banner"
        print_option "2" "Create custom banner"
        print_option "3" "Show current banner"
        print_option "4" "Delete banner"
        print_option "5" "Re-sync banner to services"
        msg_bar
        print_option "0" "BACK"
        msg_bar

        local sel
        sel=$(get_selection 5) || { pause; continue; }
        case "$sel" in
            1) create_default_banner ;;
            2)
                local t m c
                t=$(input_dialog "Banner title" "ChumoGH")
                m=$(input_dialog "Banner message" "VPS Admin Panel")
                c=$(input_dialog "Title color (hex)" "#FF00FF")
                create_custom_banner "$t" "$m" "$c"
                ;;
            3) show_banner ;;
            4) confirm "Delete the current banner?" && delete_banner ;;
            5) sync_banner_to_services ;;
            0) return 0 ;;
        esac
        pause
    done
}

# =============================================================================
# MAIN MENU
# =============================================================================
main_menu() {
    while true; do
        show_dashboard

        print_option "1" "USER MANAGEMENT (SSH / SSL / VMESS)"
        print_option "2" "CONNECTION LIMITS & ONLINE CONTROL"
        print_option "3" "PROTOCOL INSTALLER"
        print_option "4" "SYSTEM TOOLS (BBR / Fail2ban / Optimize)"
        print_option "5" "NETWORK TOOLS (DNS / Speedtest / Traffic)"
        print_option "6" "FILE MANAGER & WEB HOSTING"
        print_option "7" "LOGIN BANNER"
        print_option "8" "BETA TOOLS (#EXPERIMENTAL)"
        msg_bar
        print_option "0" "EXIT"
        msg_bar

        local sel
        sel=$(get_selection 8) || { pause; continue; }
        case "$sel" in
            1) menu_user_management ;;
            2) menu_user_limits ;;
            3) menu_protocols ;;
            4) menu_system_tools ;;
            5) menu_network_tools ;;
            6) menu_file_manager ;;
            7) menu_banner ;;
            8) handle_beta_tools ;;
            0)
                clear
                msg_success "Goodbye! - ${SCRIPT_NAME} ${SCRIPT_VERSION}"
                exit 0
                ;;
        esac
    done
}

# =============================================================================
# ENTRY POINT
# =============================================================================
main() {
    require_root_or_exit
    ensure_exists "$DATA_DIR" dir
    ensure_exists "$LOG_DIR" dir
    main_menu
}

main "$@"
