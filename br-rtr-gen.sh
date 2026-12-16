#!/usr/bin/env bash
set -euo pipefail

# Генератор команд для BR-RTR (EcoRouter)
# Запускается на любой Linux-машине для формирования конфига под вставку в CLI роутера

read -rp "Введите имя ВНЕШНЕГО интерфейса BR-RTR (смотрит на ISP, по умолчанию isp): " EXT_IF
EXT_IF="${EXT_IF:-isp}"

read -rp "Введите ВНЕШНИЙ IP интерфейса $EXT_IF (по умолчанию 172.16.2.2): " EXT_IP
EXT_IP="${EXT_IP:-172.16.2.2}"

read -rp "Введите имя ВНУТРЕННЕГО интерфейса BR-RTR в сторону BR-FW/BR-SRV (по умолчанию fw): " INT_IF
INT_IF="${INT_IF:-fw}"

read -rp "Введите ВНУТРЕННИЙ IP BR-SRV (по умолчанию 172.16.40.2): " SRV_IP
SRV_IP="${SRV_IP:-172.16.40.2}"

read -rp "Введите IP NTP-сервера ISP (по умолчанию 172.16.2.1): " NTP_IP
NTP_IP="${NTP_IP:-172.16.2.1}"

cat <<EOF

! === Скопируйте и вставьте в CLI BR-RTR ===
! Внешний интерфейс (на ISP): $EXT_IF ($EXT_IP)
! Внутренний интерфейс (на BR-FW / BR-SRV): $INT_IF -> $SRV_IP
enable
configure terminal
ntp server $NTP_IP
ip nat source static tcp $SRV_IP 8080 $EXT_IP 8080
ip nat source static tcp $SRV_IP 2027 $EXT_IP 2027
end
write memory

! Проверка:
show ntp status
show ip nat translations
show running-config
! ==========================================
EOF
