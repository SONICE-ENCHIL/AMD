# ADMcgh Script

**Advanced VPS & Linux Server Administration Script**
Powered by [@ChumoGH](https://github.com/ChumoGH) — *Never stop learning.*

ADMcgh is a modular Bash administration panel for VPS and Linux servers. It
bundles user management, connection limiting, tunnelling/proxy protocol
installers, system hardening and network utilities behind a single interactive
menu.

> This is a refactored, modular rewrite of the original monolithic `admcgh`
> script. Functionality is split into a configuration layer, a shared library
> layer and self-contained feature modules, all driven by the `admcgh.sh`
> launcher.

---

## Features

| Area | Highlights |
|------|-----------|
| **User Management** | Create / delete / list / renew users, change passwords, lock/unlock, per-user info, export |
| **Connection Limits** | Multilogin killer, per-user connection limits, live connection stats, online counter (CheckUser) |
| **Protocols** | OpenSSH, Dropbear, Squid, SSL/Stunnel, OpenVPN, V2Ray, Trojan, Shadowsocks, SOCKS5 |
| **Extra Tunnels** | SlowDNS, BadVPN, UDP Custom, Chisel, Brook |
| **System Tools** | TCP BBR acceleration, Fail2ban, RAM/cache optimization, swap creation, SSH & root-password fixes |
| **Network Tools** | Speedtest, custom DNS, Netflix DNS, traffic reports, ad-blocker |
| **File Manager** | Apache / Nginx hosting, FileBrowser, file upload/list/remove |
| **Login Banner** | Default / custom HTML banners synced to SSH & Dropbear |
| **Beta Tools** | Experimental optimizations, payload creator, timezone/Go installers |

---

## Requirements

- A Debian/Ubuntu-based Linux server (uses `apt`, `systemctl`, `iproute2`).
- **Root privileges** — every administrative action needs them.
- Common utilities: `curl`, `wget`, `bash` (4+), `openssl`, `lsof`, `netstat`.

---

## Installation

```bash
# Clone or copy the project to the server
git clone https://github.com/ChumoGH/ADMcgh.git
cd ADMcgh

# Make the launcher executable
chmod +x admcgh.sh
```

## Usage

Run the launcher as root:

```bash
sudo bash admcgh.sh
```

Optionally, install a shortcut command:

```bash
sudo ln -sf "$(pwd)/admcgh.sh" /usr/local/bin/cgh
sudo cgh          # launch from anywhere
```

Navigate with the number keys shown in each menu; `0` goes **BACK** (or
**EXIT** from the main menu).

---

## Project Structure

```
admcgh_script/
├── admcgh.sh                 # Main launcher & menu system (entry point)
├── config/
│   ├── colors.conf           # ANSI color palette
│   └── defaults.conf         # Paths, ports, versions, global constants
├── lib/                      # Shared libraries
│   ├── colors.sh             # msg helpers, headers, spinners, progress bars
│   ├── helpers.sh            # logging, service control, backups, utils
│   ├── ui.sh                 # menus, dialogs, prompts, confirmations
│   └── system.sh             # IP/system/port/service detection & validation
└── modules/                  # Feature modules
    ├── banner.sh
    ├── user-management.sh
    ├── user-limits.sh
    ├── system-tools.sh
    ├── network-tools.sh
    ├── file-manager.sh
    ├── beta-tools.sh
    └── protocols/
        ├── ssh.sh        dropbear.sh   squid.sh
        ├── ssl-stunnel.sh  openvpn.sh   v2ray.sh
        ├── trojan.sh     shadowsocks.sh socks.sh
        └── extras.sh
```

### How it fits together

1. **`admcgh.sh`** resolves its own directory (`ADMCGH_ROOT`), then sources —
   in order — the configuration, the libraries, and every module.
2. **Libraries** provide reusable primitives (`msg_*`, `print_option`,
   `get_selection`, `input_dialog`, `confirm`, `log`, `is_valid_port`, …).
3. **Modules** expose focused functions (`add_user`, `install_v2ray`,
   `set_custom_dns`, …). They contain no top-level menu logic — the launcher's
   submenus prompt for input and call these functions.

> **Note on sourcing:** every file locates its dependencies with
> `${BASH_SOURCE[0]}` rather than `$0`, so modules resolve correctly whether they
> are executed directly *or* sourced by `admcgh.sh`.

---

## Configuration

Global settings live in `config/defaults.conf` and can be edited before first
run:

| Key | Purpose | Default |
|-----|---------|---------|
| `DATA_DIR` | Runtime data directory | `/etc/adm-lite` |
| `LOG_DIR` | Log directory | `/var/log/admcgh` |
| `DEFAULT_USER_EXPIRY` | Default account lifetime (days) | `30` |
| `DEFAULT_CONNECTION_LIMIT` | Default simultaneous connections | `5` |
| `SSH_PORT` / `DROPBEAR_PORTS` / `SQUID_PORTS` | Default listen ports | `22` / `143 80 443` / `3128 8080` |

Colors are defined in `config/colors.conf`.

---

## Development

- **Add a feature:** drop a new `modules/<name>.sh` file exposing plain
  functions, `source` it near the top of `admcgh.sh`, and add a submenu.
- **Style:** follow the existing module layout — a header comment, the standard
  library `source` block, then one function per action using `log`, `msg_*` and
  the `ui.sh` helpers.
- **Syntax check** before committing:

  ```bash
  for f in admcgh.sh lib/*.sh modules/*.sh modules/protocols/*.sh; do
      bash -n "$f" || echo "Syntax error in $f"
  done
  ```

---

## Disclaimer

This tool performs privileged system administration (user accounts, firewall,
services, networking). Use it only on servers you own or are authorized to
manage. Review the module you are about to run if you are unsure what it does.

## Credits

Original script and concept by **@ChumoGH**.
