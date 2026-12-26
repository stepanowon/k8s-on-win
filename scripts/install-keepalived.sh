#!/usr/bin/env bash

# master 노드들이 공유하는 API 서버용 가상 IP(VIP)를 설정함
# master1만 설치해도 VIP를 사용하므로 나중에 master2를 추가할 수 있음

set -Eeuo pipefail

export DEBIAN_FRONTEND=noninteractive

readonly VIP="192.168.56.200"
readonly NODE_PREFIX="192.168.56."

trap 'echo "[ERROR] ${BASH_SOURCE[0]}:${LINENO}: command failed" >&2' ERR

apt-get update
apt-get install -y keepalived curl

# 192.168.56.x 주소를 가진 인터페이스 이름과 IP를 찾음
read -r INTERFACE NODE_IP < <(
    ip -o -4 addr show \
        | awk -v p="${NODE_PREFIX}" -v vip="${VIP}" \
            '{ split($4, a, "/"); if (index(a[1], p) == 1 && a[1] != vip) { print $2, a[1]; exit } }'
)

# 201(master1) -> 110, 202(master2) -> 109, 203(master3) -> 108
PRIORITY=$((311 - ${NODE_IP##*.}))

cat > /etc/keepalived/check-apiserver.sh <<'EOF'
#!/bin/sh
exec curl -fsk --max-time 2 -o /dev/null https://127.0.0.1:6443/livez
EOF
chmod 0755 /etc/keepalived/check-apiserver.sh

# API 서버가 정상인 노드의 우선순위를 50 높여 VIP를 갖게 함
# kubeadm init 전에는 모두 비정상이지만 master1이 VIP를 가지므로 init이 가능함
cat > /etc/keepalived/keepalived.conf <<EOF
global_defs {
    enable_script_security
    script_user root
}

vrrp_script check_apiserver {
    script "/etc/keepalived/check-apiserver.sh"
    interval 3
    timeout 3
    fall 3
    rise 2
    weight 50
}

vrrp_instance k8s_api {
    state BACKUP
    interface ${INTERFACE}
    virtual_router_id 56
    priority ${PRIORITY}
    advert_int 3
    virtual_ipaddress {
        ${VIP}/24
    }
    track_script {
        check_apiserver
    }
}
EOF

keepalived --config-test
systemctl enable keepalived
systemctl restart keepalived

echo "### keepalived 설정 완료 : ${INTERFACE} ${NODE_IP}, VIP ${VIP}"
