#!/usr/bin/env bash
set -euo pipefail

# ISP (ALT Linux)
echo "=== Текущие сетевые интерфейсы ==="
ip -br a
echo "=================================="

read -rp "Введите имя ВНЕШНЕГО интерфейса (смотрит в интернет, по умолчанию ens19): " EXT_IF
EXT_IF="${EXT_IF:-ens19}"

read -rp "Введите имя ВНУТРЕННЕГО интерфейса к HQ-RTR (по умолчанию ens20): " HQ_IF
HQ_IF="${HQ_IF:-ens20}"

read -rp "Введите имя ВНУТРЕННЕГО интерфейса к BR-RTR (по умолчанию ens21): " BR_IF
BR_IF="${BR_IF:-ens21}"

echo "[*] Выбраны интерфейсы: внешний=$EXT_IF, HQ=$HQ_IF, BR=$BR_IF"

echo "[*] Настройка Chrony (Stratum 5) на ISP..."
apt-get update
apt-get install -y chrony

cat > /etc/chrony.conf <<'EOF'
pool 0.pool.ntp.org iburst
pool 1.pool.ntp.org iburst
local stratum 5
allow 172.16.0.0/16
EOF

systemctl enable --now chronyd
systemctl restart chronyd

echo "[*] Проверка Chrony:"
chronyc sources
chronyc tracking
