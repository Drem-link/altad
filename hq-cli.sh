#!/usr/bin/env bash
set -euo pipefail

# HQ-CLI (ALT Linux)
echo "=== Текущие сетевые интерфейсы ==="
ip -br a
echo "=================================="

read -rp "Введите имя ВНУТРЕННЕГО интерфейса (VLAN 200, по умолчанию ens19): " INT_IF
INT_IF="${INT_IF:-ens19}"
echo "[*] Используется внутренний интерфейс: $INT_IF"

echo "[*] Установка пакетов (AD/SSSD, NFS-клиент, Chrony, sudo)..."
apt-get update
apt-get install -y task-auth-ad-sssd bind-utils sudo nfs-clients chrony

echo "[*] Настройка Chrony -> ISP (172.16.1.1)..."
cat > /etc/chrony.conf <<'EOF'
server 172.16.1.1 iburst prefer
EOF
systemctl enable --now chronyd
systemctl restart chronyd
chronyc sources

echo "[*] Настройка автомонтирования NFS (/mnt/nfs -> 172.16.100.2:/raid/nfs)..."
mkdir -p /mnt/nfs
grep -q "/mnt/nfs" /etc/fstab || echo "172.16.100.2:/raid/nfs /mnt/nfs nfs defaults,_netdev,x-systemd.automount 0 0" >> /etc/fstab
systemctl daemon-reload
systemctl enable --now mnt-nfs.automount
mount /mnt/nfs || true
df -h /mnt/nfs || true

echo "[*] Настройка sudo только для cat, grep, id для группы hq..."
cat > /etc/sudoers.d/hq <<'EOF'
%hq@au-team.irpo ALL=(root) /bin/cat, /bin/grep, /usr/bin/id
EOF
chmod 440 /etc/sudoers.d/hq
visudo -cf /etc/sudoers.d/hq

echo "[*] Установка Яндекс Браузера..."
apt-get install -y yandex-browser-stable || echo "[!] Если пакета нет в репо, скачайте .rpm с сайта Яндекса и поставьте через apt-get install -y ./yandex-browser-*.rpm"

echo "[*] Ввод в домен AU-TEAM.IRPO (потребуется пароль administrator)..."
read -rsp "Пароль администратора домена (administrator): " ADPASS; echo
system-auth write ad AU-TEAM.IRPO cli AU-TEAM administrator "$ADPASS"
unset ADPASS

echo "[!] Готово. Перезагрузите машину (reboot) и проверьте вход под hquser1@au-team.irpo и sudo -l."
