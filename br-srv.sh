#!/usr/bin/env bash
set -euo pipefail

# BR-SRV (ALT Linux)
echo "=== Текущие сетевые интерфейсы ==="
ip -br a
echo "=================================="

read -rp "Введите имя ВНУТРЕННЕГО интерфейса (смотрит на BR-FW, по умолчанию ens19): " INT_IF
INT_IF="${INT_IF:-ens19}"
echo "[*] Используется внутренний интерфейс: $INT_IF"

read -rsp "Введите пароль для новых пользователей hquser1..5 (по умолчанию P@ssw0rd123): " USER_PASS; echo
USER_PASS="${USER_PASS:-P@ssw0rd123}"

echo "[*] Проверка Samba DC и настройка политики паролей..."
samba-tool domain info 127.0.0.1
samba-tool domain passwordsettings set --min-pwd-length=8 --account-lockout-threshold=5

echo "[*] Создание пользователей hquser1..hquser5 и группы hq..."
for i in 1 2 3 4 5; do
    samba-tool user create "hquser${i}" "$USER_PASS" --must-change-at-next-login=no || true
done

samba-tool group add hq || true
samba-tool group addmembers hq hquser1,hquser2,hquser3,hquser4,hquser5
samba-tool group show hq

echo "[*] Настройка клиента Chrony -> ISP (172.16.2.1)..."
apt-get update
apt-get install -y chrony
cat > /etc/chrony.conf <<'EOF'
server 172.16.2.1 iburst prefer
EOF
systemctl enable --now chronyd
systemctl restart chronyd
chronyc sources

echo "[*] Настройка Ansible в /etc/ansible..."
apt-get install -y ansible sshpass python3-module-pip
ansible-galaxy collection install ansible.netcommon cisco.ios || true
pip3 install ansible-pylibssh || true

mkdir -p /etc/ansible
cat > /etc/ansible/ansible.cfg <<'EOF'
[defaults]
inventory = /etc/ansible/hosts
host_key_checking = False
interpreter_python = auto_silent
EOF

cat > /etc/ansible/hosts <<'EOF'
[linux]
HQ-SRV ansible_host=172.16.100.2 ansible_user=sshuser ansible_port=2027
HQ-CLI ansible_host=172.16.200.2 ansible_user=sshuser ansible_port=2027

[routers]
HQ-RTR ansible_host=172.16.1.2 ansible_user=net_admin ansible_connection=ansible.netcommon.network_cli ansible_network_os=cisco.ios.ios
BR-RTR ansible_host=172.16.2.2 ansible_user=net_admin ansible_connection=ansible.netcommon.network_cli ansible_network_os=cisco.ios.ios
EOF
chmod 600 /etc/ansible/hosts

echo "[*] Развёртывание Docker-стека testapp (порт 8080)..."
mkdir -p /mnt/additional
mount /dev/sr0 /mnt/additional || true

apt-get install -y docker-engine docker-compose
systemctl enable --now docker

docker load -i /mnt/additional/docker/site_latest.tar
docker load -i /mnt/additional/docker/mariadb_latest.tar

mkdir -p /opt/testapp
cp /mnt/additional/docker/compose.yaml /opt/testapp/compose.yaml
cd /opt/testapp
docker compose config
docker compose up -d
docker ps
curl -I http://127.0.0.1:8080 || true

echo "[!] Для проверки Ansible выполните: ansible all -m ping --ask-pass"
