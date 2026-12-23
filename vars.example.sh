# Copy to vars.sh và sửa theo range thực tế của phòng thi
# Usage: source /home/kali/OnThi_2026/vars.sh
export KALI_IP="192.168.88.100"
export DMZ_SUBNET="192.168.88.0/24"
export INTERNAL_SUBNET="10.10.10.0/24"
export AD_SUBNET="10.10.20.0/24"

export TARGET_IP="192.168.88.132"
export INTERNAL_IP="10.10.10.20"
export WIN_IP="10.10.10.50"
export DC_IP="10.10.20.10"
export CA_IP="10.10.20.101"

export DOMAIN="corp.local"
export USER="student"
export PASS="P@ssw0rd"
export LHOST="$KALI_IP"
export LPORT="4444"

# Pivot (nếu có)
export PIVOT_USER="user"
export PIVOT_PASS="pass"
export PIVOT1_IP="192.168.88.132"
export PIVOT2_IP="10.10.10.20"
