#!/bin/bash
set -e

echo "==> Настройка Почтового сервера..."
hostnamectl set-hostname mail.dmz.ws.kz
timedatectl set-timezone Asia/Almaty
apt-get update -y
export DEBIAN_FRONTEND=noninteractive
apt-get install -y locales mdadm postfix dovecot-imapd cron

sed -i 's/# en_US.UTF-8 UTF-8/en_US.UTF-8 UTF-8/' /etc/locale.gen
locale-gen
update-locale LANG=en_US.UTF-8

echo "==> Настройка сети..."
cat <<EOF > /etc/network/interfaces
auto lo
iface lo inet loopback

auto ens3
iface ens3 inet static
    address 10.1.20.10/24
    gateway 10.1.20.1
iface ens3 inet6 static
    address 2001:db8:1001:20::10/64
    gateway 2001:db8:1001:20::1
EOF
systemctl restart networking || true

echo "==> Создание RAID1 (/dev/md0)..."
# Соглашаемся на создание массива без вопросов
yes | mdadm --create --verbose /dev/md0 --level=1 --raid-devices=2 /dev/sdb /dev/sdc
mkfs.ext4 /dev/md0
mkdir -p /opt/backup

# Добавление в fstab по UUID
UUID=$(blkid -s UUID -o value /dev/md0)
echo "UUID=$UUID /opt/backup ext4 defaults 0 2" >> /etc/fstab
mount -a

echo "==> Настройка скрипта резервного копирования..."
cat <<'EOF' > /opt/backup/backup.sh
#!/bin/bash
DATE=$(date +%F)
tar -czf /opt/backup/mail_backup_$DATE.tar.gz /var/mail /etc/postfix /etc/dovecot 2>/dev/null
find /opt/backup -name "mail_backup_*.tar.gz" -mtime +1 -exec rm {} \;
EOF
chmod +x /opt/backup/backup.sh

# Добавляем в cron (ежедневно в 03:00)
(crontab -l 2>/dev/null; echo "0 3 * * * /opt/backup/backup.sh") | crontab -

echo "==> Готово! Почтовый сервер базово настроен."


rm -f script.sh
