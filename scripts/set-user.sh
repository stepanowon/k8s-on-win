#!/usr/bin/env bash

set -euo pipefail

USERNAME="user1"
PASSWORD="asdf"

useradd -m -s /bin/bash "$USERNAME"
usermod -a -G sudo "$USERNAME"

echo "$USERNAME:$PASSWORD" | chpasswd
echo "### user1 사용자 등록 완료"

# vagrant 사용자 패스워드 변경
echo "vagrant:asdf" | chpasswd
echo "### vagrant 사용자 암호 변경 완료"

# ssh 암호 로그인 허용 (cloud image는 기본적으로 비활성화되어 있음)
# sshd는 먼저 읽은 값을 사용하므로 파일 이름을 00-으로 시작함
echo "PasswordAuthentication yes" > /etc/ssh/sshd_config.d/00-password-auth.conf
sshd -t
systemctl try-reload-or-restart ssh
echo "### ssh 암호 로그인 허용 완료"
