#!/bin/bash
# ==========================================
# Universal DNS Changer for Linux
# Support: Debian/Ubuntu/CentOS/Alpine/Fedora
# DNS: 8.8.8.8, 1.1.1.1
# ==========================================

set -u

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
SKYBLUE='\033[0;36m'
PLAIN='\033[0m'

PRIMARY_DNS="8.8.8.8"
SECONDARY_DNS="1.1.1.1"

log_info() {
    echo -e "${SKYBLUE}$1${PLAIN}"
}

log_success() {
    echo -e "${GREEN}$1${PLAIN}"
}

log_warn() {
    echo -e "${YELLOW}$1${PLAIN}"
}

log_error() {
    echo -e "${RED}$1${PLAIN}"
}

backup_file() {
    local file_path="$1"
    if [ -f "$file_path" ]; then
        cp "$file_path" "${file_path}.bak.$(date +%s)" 2>/dev/null
    fi
}

is_resolved_active=false
if command -v systemctl >/dev/null 2>&1 && systemctl is-active --quiet systemd-resolved; then
    is_resolved_active=true
fi

has_target_dns_in_resolv_conf() {
    [ -f /etc/resolv.conf ] || return 1
    grep -E '^nameserver[[:space:]]+' /etc/resolv.conf | grep -q "$PRIMARY_DNS" \
        && grep -E '^nameserver[[:space:]]+' /etc/resolv.conf | grep -q "$SECONDARY_DNS"
}

has_target_dns_in_resolved() {
    if command -v resolvectl >/dev/null 2>&1; then
        local current_dns
        current_dns="$(resolvectl dns 2>/dev/null || true)"
        echo "$current_dns" | grep -q "$PRIMARY_DNS" && echo "$current_dns" | grep -q "$SECONDARY_DNS"
        return $?
    fi

    [ -f /etc/systemd/resolved.conf ] && grep -Eq "^DNS=.*${PRIMARY_DNS}.*${SECONDARY_DNS}|^DNS=.*${SECONDARY_DNS}.*${PRIMARY_DNS}" /etc/systemd/resolved.conf
}

write_resolved_dropin() {
    local dropin_dir="/etc/systemd/resolved.conf.d"
    local dropin_file="${dropin_dir}/99-custom-dns.conf"

    mkdir -p "$dropin_dir"
    backup_file "$dropin_file"

    cat > "$dropin_file" <<EOC
[Resolve]
DNS=${PRIMARY_DNS} ${SECONDARY_DNS}
Domains=~.
EOC
}

write_resolv_conf() {
    local resolv_conf="/etc/resolv.conf"

    if command -v lsattr >/dev/null 2>&1 && lsattr "$resolv_conf" 2>/dev/null | grep -q 'i'; then
        chattr -i "$resolv_conf"
    fi

    backup_file "$resolv_conf"
    rm -f "$resolv_conf"
    cat > "$resolv_conf" <<EOC
nameserver ${PRIMARY_DNS}
nameserver ${SECONDARY_DNS}
EOC

    if command -v chattr >/dev/null 2>&1; then
        chattr +i "$resolv_conf"
        log_success "File /etc/resolv.conf is now immutable (locked)."
    fi
}

# 1. 检查 Root 权限
if [ "$(id -u)" != "0" ]; then
    log_error "Error: You must be root to run this script."
    exit 1
fi

log_info "Checking current DNS configuration..."

# 2. 检测是否已经配置过 8.8.8.8 和 1.1.1.1
if [ "$is_resolved_active" = true ]; then
    if has_target_dns_in_resolved; then
        log_success "Detected: systemd-resolved is already configured with ${PRIMARY_DNS} and ${SECONDARY_DNS}."
        log_success "Skipping DNS modification."
        exit 0
    fi
else
    if has_target_dns_in_resolv_conf; then
        log_success "Detected: /etc/resolv.conf already contains ${PRIMARY_DNS} and ${SECONDARY_DNS}."
        log_success "Skipping DNS modification."
        exit 0
    fi
fi

# 3. 开始修改 DNS
log_warn "Starting DNS configuration..."

if [ "$is_resolved_active" = true ]; then
    log_success "System type: systemd-resolved"
    write_resolved_dropin
    systemctl restart systemd-resolved
    log_success "DNS updated via systemd-resolved drop-in config."
else
    log_success "System type: Legacy /etc/resolv.conf"
    write_resolv_conf
fi

# 4. 验证结果
log_warn "Verifying connectivity..."
if command -v ping >/dev/null 2>&1 && ping -c 1 -W 2 google.com >/dev/null 2>&1; then
    log_success "Success! Network is reachable."
else
    log_error "Warning: Network check failed, but DNS settings are applied."
fi

echo -e "-------------------------------------"
cat /etc/resolv.conf
echo -e "-------------------------------------"
