#!/usr/bin/env bash

set -euo pipefail

cat << EOF > /etc/hosts
127.0.0.1			localhost

192.168.56.200  	k8s-api
192.168.56.201  	master1
192.168.56.202  	master2
192.168.56.203  	master3
192.168.56.211  	worker1
192.168.56.212  	worker2
192.168.56.213  	worker3
EOF

cat /etc/hosts
