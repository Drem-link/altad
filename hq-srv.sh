#!/usr/bin/env bash
set -euo pipefail

# HQ-SRV (ALT Linux)
echo "=== Текущие сетевые интерфейсы ==="
ip -br a
echo "=================================="

read -rp "Введите имя ВНУТРЕННЕГО интерфейса (VLAN 100, по умолчанию ens19): " INT_IF
INT_IF="${INT_IF:-ens19}"
echo "[*] Используется внутренний интерфейс: $INT_IF"

echo "=== Текущие блочные устройства ==="
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINTS
echo "=================================="

read -rp "Введите первый диск 1 ГБ для RAID 0 (по умолчанию /dev/vdb): " DISK1
DISK1="${DISK1:-/dev/vdb}"

read -rp "Введите второй диск 1 ГБ для RAID 0 (по умолчанию /dev/vdc): " DISK2
DISK2="${DISK2:-/dev/vdc}"

echo "[*] Установка пакетов (RAID, NFS, Chrony, Apache, PHP, MariaDB)..."
apt-get update
apt-get install -y mdadm parted e2fsprogs nfs-server nfs-utils chrony \
    apache2 apache2-mod_php8.2 php8.2 php8.2-mysqli mariadb-server

echo "[*] Создание RAID 0 (/dev/md0) из $DISK1 и $DISK2..."
mdadm --create --verbose /dev/md0 --level=0 --raid-devices=2 "$DISK1" "$DISK2"
mkdir -p /etc/mdadm
mdadm --detail --scan | tee /etc/mdadm.conf
parted -s /dev/md0 mklabel gpt mkpart primary ext4 1MiB 100%
partprobe /dev/md0 || true
sleep 2
mkfs.ext4 -F /dev/md0p1

mkdir -p /raid
RAID_UUID=$(blkid -s UUID -o value /dev/md0p1)
grep -q "$RAID_UUID" /etc/fstab || echo "UUID=$RAID_UUID /raid ext4 defaults,nofail 0 0" >> /etc/fstab
mount -a
df -h /raid

echo "[*] Настройка NFS (/raid/nfs только для HQ-CLI 172.16.200.0/28)..."
mkdir -p /raid/nfs
chmod 777 /raid/nfs
grep -q "^/raid/nfs " /etc/exports || echo "/raid/nfs 172.16.200.0/28(rw,sync,no_subtree_check)" >> /etc/exports
exportfs -ra
systemctl enable --now nfs-server
exportfs -v

echo "[*] Настройка клиента Chrony -> ISP (172.16.1.1)..."
cat > /etc/chrony.conf <<'EOF'
server 172.16.1.1 iburst prefer
EOF
systemctl enable --now chronyd
systemctl restart chronyd
chronyc sources

echo "[*] Развёртывание веб-приложения и БД webdb..."
mkdir -p /mnt/additional
mount /dev/sr0 /mnt/additional || true

systemctl enable --now httpd2 mysqld

mariadb -e "CREATE DATABASE IF NOT EXISTS webdb CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;"
mariadb -e "CREATE USER IF NOT EXISTS 'web'@'localhost' IDENTIFIED BY 'P@ssw0rd';"
mariadb -e "GRANT ALL PRIVILEGES ON webdb.* TO 'web'@'localhost'; FLUSH PRIVILEGES;"

if file /mnt/additional/web/dump.sql | grep -qi "UTF-16"; then
    iconv -f UTF-16LE -t UTF-8 /mnt/additional/web/dump.sql -o /tmp/dump.sql
else
    cp /mnt/additional/web/dump.sql /tmp/dump.sql
fi
mariadb webdb < /tmp/dump.sql

cp /mnt/additional/web/index.php /var/www/html/index.php
cp /mnt/additional/web/logo.png /var/www/html/logo.png
rm -f /var/www/html/index.html
chown -R apache2:apache2 /var/www/html

echo "[!] ВНИМАНИЕ: проверьте учётные данные подключения к БД (web / P@ssw0rd / webdb) в /var/www/html/index.php!"
grep -nE 'host|user|password|dbname|db' /var/www/html/index.php || true

systemctl restart mysqld httpd2
curl -I http://127.0.0.1/ || true
