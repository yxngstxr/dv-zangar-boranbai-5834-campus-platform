# ---- common setup of every VM (Amazon Linux 2023) ----
export HOME=/root

# Administration only through SSM Session Manager: no SSH daemon.
systemctl disable --now sshd.service || true
systemctl mask sshd.service || true

# The private VMs reach the internet through the server VM, which may still be booting.
for i in $(seq 1 90); do
  curl -fsS -m 5 -o /dev/null https://checkip.amazonaws.com && break
  echo "waiting for internet access ($i)"
  sleep 10
done

# Automatic security updates.
dnf -y install dnf-automatic jq
sed -i 's/^upgrade_type.*/upgrade_type = security/; s/^apply_updates.*/apply_updates = yes/' /etc/dnf/automatic.conf
systemctl enable --now dnf-automatic.timer
