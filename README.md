# 🌐 Linux Universal DNS Changer (一键 DNS 修改脚本)

这是一个轻量级、智能化的 Linux DNS 修改脚本。它会自动检测系统环境，把 DNS 设置为 **Google (8.8.8.8)** 和 **Cloudflare (1.1.1.1)**，并尽量避免被 DHCP 覆盖。

## 🚀 快速使用 (Quick Start)

```bash
curl -fsSL https://raw.githubusercontent.com/ike666888/DNS/main/dns.sh | sudo bash
```

## ✨ 功能特点 (Features)

- ⚡ **极速配置**：一键将 DNS 设置为 8.8.8.8 和 1.1.1.1。
- 🧠 **智能识别环境**：
  - 检测到 `systemd-resolved` 时，写入 `/etc/systemd/resolved.conf.d/99-custom-dns.conf`，避免覆盖用户原有主配置。
  - 非 `systemd-resolved` 环境下直接写入 `/etc/resolv.conf`。
- 🔁 **更严格的幂等检查**：仅在两个目标 DNS 都已生效时才跳过执行。
- 💾 **自动备份**：修改前自动生成时间戳备份文件，便于回滚。
- 🔒 **防覆盖机制**：传统 `resolv.conf` 模式下使用 `chattr +i`（如果可用）锁定配置。
- 🌍 **广泛兼容**：Debian / Ubuntu / CentOS / Alpine / Fedora / Rocky Linux。

## 🛠️ 验证修改 (Verification)

```bash
cat /etc/resolv.conf
```

期望输出（前两行通常如下）：

```text
nameserver 8.8.8.8
nameserver 1.1.1.1
```

如果是 systemd-resolved 系统，也可以检查：

```bash
resolvectl dns
```

## 📝 脚本逻辑 (How it works)

1. 检查 Root 权限。
2. 判断是否运行在 `systemd-resolved` 模式。
3. 进行幂等检测（确认两个目标 DNS 是否都已配置）。
4. 写入配置并重启 `systemd-resolved`（若适用）。
5. 使用 `ping` 进行基础连通性检查。

## ⚠️ 免责声明

本脚本主要用于服务器网络环境优化。请在生产环境使用前先确认网络策略，并保留备份。
