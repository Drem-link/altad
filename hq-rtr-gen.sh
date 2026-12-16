#!/usr/bin/env bash
set -euo pipefail

# Генератор команд для HQ-RTR (EcoRouter)
# Запускается на любой Linux-машине для формирования конфига под вставку в CLI роутера

read -rp "Введите имя ВНЕШНЕГО интерфейса HQ-RTR (смотрит на ISP, по умолчанию isp): " EXT_IF
EXT_IF="${EXT_IF:-isp}"

read -rp "Введите ВНЕШНИЙ IP интерфейса $EXT_IF (по умолчанию 172.16.1.2): " EXT_IP
EXT_IP="${EXT_IP:-172.16.1.2}"

read -rp "Введите имя ВНУТРЕННЕГО интерфейса HQ-RTR в VLAN 100 к HQ-SRV (по умолчанию vl100): " INT_IF
INT_IF="${INT_IF:-vl100}"

read -rp "Введите ВНУТРЕННИЙ IP HQ-SRV (по умолчанию 172.16.100.2): " SRV_IP
SRV_IP="${SRV_IP:-172.16.100.2}"

cat <<EOF

! === Скопируйте и вставьте в CLI HQ-RTR ===
! Внешний интерфейс (на ISP): $EXT_IF ($EXT_IP)
! Внутренний интерфейс (на HQ-SRV): $INT_IF -> $SRV_IP
enable
configure terminal
ip nat source static tcp $SRV_IP 80 $EXT_IP 8080
ip nat source static tcp $SRV_IP 2027 $EXT_IP 2027
end
write memory

! Проверка:
show ip nat translations
show running-config
! ==========================================
EOF
