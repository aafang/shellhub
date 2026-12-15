#!/bin/bash
set -euo pipefail

# 用法: sudo bash install_zabbix_agent2.sh "<白名单列表>"
# 示例: sudo bash install_zabbix_agent2.sh "192.168.1.100,10.0.0.0/8,zabbix.example.com"

if [[ $# -ne 1 ]] || [[ -z "$1" ]]; then
    echo "用法: $0 \"<Server白名单列表>\""
    echo "示例: $0 \"192.168.1.100,10.0.0.0/8,zabbix.example.com\""
    exit 1
fi

SERVER_WHITELIST="$1"
CONF_FILE="/etc/zabbix/zabbix_agent2.conf"

# 1. 检查 root 权限
if [[ $EUID -ne 0 ]]; then
    echo "请使用 root 权限运行 (sudo)。"
    exit 1
fi

# 2. 检查 Debian 版本 (可选，但建议)
if [[ -f /etc/os-release ]]; then
    source /etc/os-release
    if [[ "$VERSION_ID" != "13" ]]; then
        echo "警告: 当前系统不是 Debian 13 (检测到 $VERSION_ID)，脚本仍会继续，但兼容性可能未经充分验证。"
    fi
fi

# 3. 下载并安装 Zabbix 仓库
echo "[1/5] 下载并安装 Zabbix 8.0 仓库..."
wget -q https://repo.zabbix.com/zabbix/8.0/release/debian/pool/main/z/zabbix-release/zabbix-release_latest_8.0+debian13_all.deb -O /tmp/zabbix-release.deb
dpkg -i /tmp/zabbix-release.deb
rm -f /tmp/zabbix-release.deb

# 4. 更新并安装 zabbix-agent2
echo "[2/5] 更新软件源并安装 zabbix-agent2..."
apt update -qq
apt install -y zabbix-agent2

# 5. 备份配置文件
if [[ -f "$CONF_FILE" ]]; then
    echo "[3/5] 备份现有配置到 ${CONF_FILE}.bak.$(date +%Y%m%d%H%M%S)..."
    cp "$CONF_FILE" "${CONF_FILE}.bak.$(date +%Y%m%d%H%M%S)"
fi

# 6. 配置 Server 白名单
echo "[4/5] 设置 Server 白名单为: $SERVER_WHITELIST"

# 如果已有以 Server= 开头的行，则替换；否则追加
if grep -qE '^\s*Server\s*=' "$CONF_FILE"; then
    sed -i -E "s|^\s*Server\s*=.*|Server=$SERVER_WHITELIST|" "$CONF_FILE"
else
    echo "Server=$SERVER_WHITELIST" >> "$CONF_FILE"
fi

# 7. 重启并启用服务
echo "[5/5] 重启并启用 zabbix-agent2 服务..."
systemctl restart zabbix-agent2
systemctl enable zabbix-agent2

# 8. 状态检查
echo "----------------------------------------"
echo "zabbix-agent2 服务状态:"
systemctl status zabbix-agent2 --no-pager -l

echo "----------------------------------------"
echo "当前生效的 Server 配置:"
grep -E '^\s*Server\s*=' "$CONF_FILE"

echo "----------------------------------------"
echo "安装与配置完成。"
