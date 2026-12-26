# 로컬 머신에 멀티노드 k8s 클러스터 만들기

[VirtualBox](https://www.virtualbox.org/)와 [Vagrant](https://www.vagrantup.com/) 최신 버전을 여러개의 VM을 실행할 수 있는 충분한 메모리를 가진 로컬 컴퓨터에 설치합니다.

- virtualbox는 반드시 확장팩까지 설치합니다.
- 이 컨텐츠는 인프런의 "내 PC로 실습하는 k8s와 gitops 기반 CI/CD 자동화" 교육 과정을 위해 만들어졌습니다.

## 목차

- [클라이언트 도구 설정 방법](#클라이언트-도구-설정-방법)
- [Hyper-V 끄기](#hyper-v-끄기)
- [k8s 설치](#기본-설치-사항--k8s-137)
- [metalLB 설치](#metallb-설치-v0161-기준)
- [Ingress NGINX controller](#ingress-nginx-controller-테스트)
- [haproxy ingress controller](#haproxy-ingress-controller-테스트)

## 클라이언트 도구 설정 방법

- [윈도우 사용자를 위한 클라이언트 도구 설정 가이드](client-setup.md)
  - WSL2 대신 Hyper-V가 필요 없는 WSL1을 사용함
- 설치하는 도구
  - kubectl
  - argocd cli
  - kubectl argo rollouts
  - helm

## Hyper-V 끄기

Hyper-V가 켜져 있으면 VirtualBox가 호환 모드로 동작하여 VM이 느려지거나 몇 분씩 멈출 수 있습니다. k8s를 설치하기 전에 Hyper-V를 끕니다. WSL2, 메모리 무결성 등도 Hyper-V를 사용하므로 함께 꺼야 합니다.

> **주의**
>
> - 메모리 무결성을 비롯한 Windows 보안 기능이 꺼지므로 PC의 보안 수준이 낮아집니다. 실습이 끝나면 [원래대로 되돌리기](#원래대로-되돌리기)를 진행하세요.
> - WSL2, Docker Desktop, Windows 샌드박스, Hyper-V VM을 사용할 수 없습니다. WSL2를 사용하고 있다면 **2번 단계에서 먼저** WSL1으로 변환하세요.
> - BitLocker(장치 암호화)를 사용한다면 재부팅할 때 복구 키를 요구할 수 있으므로 https://aka.ms/myrecoverykey 에서 복구 키를 미리 확인하세요.
> - 회사에서 관리하는 PC는 관리자에게 먼저 문의하세요.

### 관리자 권한으로 PowerShell 실행

아래의 모든 명령어는 **관리자 권한으로 실행한 PowerShell**에서 실행해야 합니다. 일반 권한으로 실행하면 '액세스가 거부되었습니다' 오류가 발생하고 설정이 변경되지 않습니다.

- 시작 메뉴에서 'PowerShell'을 검색한 후 마우스 오른쪽 버튼을 클릭하여 '관리자 권한으로 실행' 선택
- 창 제목에 '관리자'가 표시되는지 확인
- Windows PowerShell 5.1과 PowerShell 7 모두 사용할 수 있음

### 1. 현재 상태 확인

다음 명령어를 실행하여 `False`가 나오면 이미 꺼져 있으므로 다음 단계는 필요하지 않습니다.

```powershell
(Get-CimInstance Win32_ComputerSystem).HypervisorPresent
```

### 2. WSL2를 WSL1으로 변환

WSL2를 사용하지 않는다면 이 단계는 넘어갑니다. Hyper-V를 꺼도 WSL2 배포판은 WSL1으로 자동 변환되지 않고 실행할 수 없는 상태가 됩니다. 변환에는 WSL2가 필요하므로 **Hyper-V를 끄기 전에** 진행합니다.

```powershell
# 배포판 이름과 버전 확인
wsl.exe -l -v

# VERSION이 2인 배포판을 WSL1으로 변환. 배포판 이름이 다르면 Ubuntu-24.04를 바꿔서 실행
wsl.exe --shutdown
wsl.exe --set-version Ubuntu-24.04 1
wsl.exe --set-default-version 1

# VERSION이 1인지 확인
wsl.exe -l -v
```

- VERSION이 2인 배포판이 여러 개라면 각각 변환함
- 변환 전에 백업하려면 [클라이언트 도구 설정 가이드](client-setup.md#wsl2를-이미-사용하고-있다면-wsl1으로-변환)를 참고
- WSL1에서는 Docker를 실행할 수 없음

### 3. Windows 기능 끄기

다음 명령어는 Hyper-V, 가상 머신 플랫폼, Windows 하이퍼바이저 플랫폼, Windows 샌드박스 중에서 켜져 있는 기능만 끕니다. 재부팅은 5번에서 한 번만 합니다.

```powershell
$names = 'Microsoft-Hyper-V-All', 'VirtualMachinePlatform', 'HypervisorPlatform', 'Containers-DisposableClientVM'
$enabled = Get-CimInstance Win32_OptionalFeature |
  Where-Object { $_.InstallState -eq 1 -and $_.Name -in $names } |
  ForEach-Object { $_.Name }

# 켜져 있던 기능 목록 백업 (되돌릴 때 사용). 이미 백업 파일이 있으면 덮어쓰지 않음
if (-not (Test-Path "$HOME\windows-features-backup.txt")) {
  Set-Content "$HOME\windows-features-backup.txt" $enabled
}

# 켜져 있는 기능 끄기
foreach ($name in $enabled) {
  dism.exe /online /disable-feature /featurename:$name /norestart
}
```

> 명령어 대신 '제어판 - 프로그램 및 기능 - Windows 기능 켜기/끄기'에서 다음 항목의 체크를 해제해도 됩니다. 목록에 없는 항목은 넘어가고, 다시 시작하라는 창이 나타나면 '다시 시작 안 함'을 선택합니다. 이 방법을 사용하면 기능 목록이 백업되지 않으므로 되돌릴 때도 제어판에서 직접 체크합니다.
>
> - Hyper-V
> - Virtual Machine Platform(가상 머신 플랫폼)
> - Windows 하이퍼바이저 플랫폼
> - Windows 샌드박스

### 4. 하이퍼바이저와 보안 기능 끄기

**관리자 권한**으로 실행한 PowerShell에서 다음 명령어를 실행합니다.

```powershell
$dg = 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard'

# 현재 설정 백업 (되돌릴 때 사용). 이미 백업 파일이 있으면 덮어쓰지 않음
if (-not (Test-Path "$HOME\deviceguard-backup.reg")) {
  reg export 'HKLM\SYSTEM\CurrentControlSet\Control\DeviceGuard' "$HOME\deviceguard-backup.reg"
}

# BitLocker를 사용한다면 다음 재부팅 한 번만 일시 중지
if ((Get-BitLockerVolume -MountPoint C:).ProtectionStatus -eq 'On') {
  Suspend-BitLocker -MountPoint C: -RebootCount 1
}

# 하이퍼바이저 끄기
bcdedit /set hypervisorlaunchtype off

# 메모리 무결성 등 하이퍼바이저를 사용하는 보안 기능 끄기
Set-ItemProperty $dg EnableVirtualizationBasedSecurity 0 -Type DWord
Get-ChildItem "$dg\Scenarios" | Where-Object { $_.GetValue('Enabled') -eq 1 } |
  ForEach-Object { Set-ItemProperty $_.PSPath Enabled 0 -Type DWord }
```

### 5. 다시 시작 후 확인

시작 메뉴에서 반드시 **'다시 시작'**을 선택합니다. '시스템 종료' 후 전원을 다시 켜면 Windows의 '빠른 시작' 기능 때문에 이전 상태가 복원되어 설정이 적용되지 않습니다. 다음 명령어로 다시 시작할 수도 있습니다. 바로 다시 시작되므로 작업 중인 파일을 먼저 저장하세요.

```powershell
shutdown /r /t 0
```

다시 시작한 후 1번 명령어를 다시 실행하여 `False`가 나오는지 확인합니다. `True`가 나오면 'Windows 보안 - 장치 보안 - 코어 격리'에서 메모리 무결성이 꺼져 있는지 확인하고 한 번 더 '다시 시작'합니다.

### 원래대로 되돌리기

**관리자 권한**으로 실행한 PowerShell에서 다음 명령어를 실행합니다.

```powershell
if ((Get-BitLockerVolume -MountPoint C:).ProtectionStatus -eq 'On') {
  Suspend-BitLocker -MountPoint C: -RebootCount 1
}
bcdedit /set hypervisorlaunchtype auto
Remove-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\DeviceGuard' EnableVirtualizationBasedSecurity
reg import "$HOME\deviceguard-backup.reg"

# 3번에서 끈 Windows 기능 다시 켜기
if (Test-Path "$HOME\windows-features-backup.txt") {
  foreach ($name in Get-Content "$HOME\windows-features-backup.txt") {
    dism.exe /online /enable-feature /featurename:$name /all /norestart
  }
}
```

WSL2를 다시 사용하려면 이어서 다음 명령어도 실행합니다. WSL2에 필요한 '가상 머신 플랫폼' 기능을 켭니다.

```powershell
dism.exe /online /enable-feature /featurename:VirtualMachinePlatform /all /norestart
```

> Windows 기능은 '제어판 - 프로그램 및 기능 - Windows 기능 켜기/끄기'에서 직접 체크해도 됩니다.

모두 실행한 후 시작 메뉴에서 **'다시 시작'**을 선택합니다. ('시스템 종료' 후 다시 켜면 적용되지 않을 수 있음)

#### WSL1을 WSL2로 되돌리기

위의 명령어만으로는 WSL1으로 변환한 배포판이 WSL2로 바뀌지 않습니다. 다시 시작한 후 PowerShell에서 다음 명령어를 실행합니다. 배포판 이름이 다르면 `Ubuntu-24.04`를 바꿔서 실행합니다.

```powershell
wsl.exe --shutdown

# WSL2로 변환하고 새로 설치할 배포판의 기본 버전도 2로 지정
wsl.exe --set-version Ubuntu-24.04 2
wsl.exe --set-default-version 2

# VERSION이 2인지 확인
wsl.exe -l -v
```

- 변환할 때 가상화가 활성화되지 않았다는 오류가 나면 '가상 머신 플랫폼' 기능이 켜져 있는지, BIOS(UEFI)에서 가상화(Intel VT-x, AMD SVM)가 켜져 있는지 확인
- WSL2로 되돌리면 VirtualBox가 다시 호환 모드로 동작하므로 k8s VM이 느려지거나 멈출 수 있음

## 기본 설치 사항 : k8s 1.37

### 다른 버전 이용

- 1.30 버전 설치는 [여기](https://github.com/stepanowon/k8s-on-win/tree/v1.30)
- 1.33 버전 설치는 [여기](https://github.com/stepanowon/k8s-on-win/tree/v1.33)
- 1.34 버전 설치는 [여기](https://github.com/stepanowon/k8s-on-win/tree/v1.34)
- 1.36 버전 설치는 [여기](https://github.com/stepanowon/k8s-on-win/tree/v1.36)

### 1.37 설치

- ubuntu-24.04
- node
  - master1 : 192.168.56.201 - 2vcpu, 4GB Memory
  - master2 : 192.168.56.202 - 2vcpu, 4GB Memory (선택 사항)
  - master3 : 192.168.56.203 - 2vcpu, 4GB Memory (선택 사항)
  - API 서버용 가상 IP : 192.168.56.200
  - worker1 : 192.168.56.211 - 1vcpu, 2GB Memory
  - worker2 : 192.168.56.212 - 1vcpu, 2GB Memory
  - worker3 : 192.168.56.213 - 1vcpu, 2GB Memory
- 설치된 소프트웨어 : git, containerd, kubeadm
  - kubeadm v1.37 도구를 이용해 k8s 구성
- user1/asdf 로 사용자 생성
- user1을 sudoer로 등록
- 모든 vm에 hosts 파일 등록 : k8s-api, master1~3, worker1~3

### 기본 환경 설치

- [Hyper-V 끄기](#hyper-v-끄기)를 먼저 진행
- Oracle VirtualBox 설치 - https://www.virtualbox.org
- Vagrant 설치 - https://developer.hashicorp.com/vagrant/install?product_intent=vagrant

```sh
# github repo에서 vagrantfile을 내려받아 설치
git clone https://github.com/stepanowon/k8s-on-win
cd k8s-on-win
git switch v1.37

# 다음 중 하나를 선택하여 설치
# (1) 기본 설치 : master1, worker1~3 (VM 메모리 합계 10GB)
vagrant up
# (2) HA 구성 : master1~3, worker1~3 (VM 메모리 합계 18GB)
vagrant up master1 master2 master3 worker1 worker2 worker3
# (3) HA 구성에서 메모리가 부족하면 worker를 줄여서 설치 : master1~3, worker1 (VM 메모리 합계 14GB)
vagrant up master1 master2 master3 worker1

# 설치가 완료된 후 reload
vagrant reload

# 사용자명과 초기 패스워드 : user1/asdf
```

#### 무시해도 되는 콘솔 메시지

VM 부팅 중 VirtualBox 콘솔 창에 다음 메시지가 표시될 수 있으나 k8s 동작에는 영향이 없습니다. 화면이 멈춘 것처럼 보여도 ssh로 접속되면 정상입니다.

- `kvm_intel: VMX not supported by CPU`, `kvm_amd: SVM not supported by CPU`
  - VM 안에서 다시 VM을 실행하는 기능(중첩 가상화)을 사용할 수 없다는 의미. 컨테이너 실행에는 필요하지 않음
- `vmwgfx ... *ERROR* vmwgfx seems to be running on an unsupported hypervisor.`
  - 그래픽 드라이버의 경고. ssh로 사용하는 서버에는 영향이 없음

### Control Plane 역할의 VM(마스터) 초기화

```sh
# ssh 로 접속. user1/asdf 로 로그인
ssh user1@192.168.56.201
```

```sh
# kubeadm을 이용한 k8s cluster 초기화
sudo kubeadm init --control-plane-endpoint=192.168.56.200:6443 --upload-certs --apiserver-advertise-address=192.168.56.201 --pod-network-cidr=10.244.0.0/16

# kubeconfig 파일을 로컬 master1의 vagrant 사용자의 홈디렉토리에 복사
mkdir -p $HOME/.kube
sudo cp -i /etc/kubernetes/admin.conf $HOME/.kube/config
sudo chown $(id -u):$(id -g) $HOME/.kube/config

# kubectl 도구가 설치된 다른 컴퓨터를 이용하고 싶다면 ~/.kube/config 파일을 복사하여 사용함

# kubectl 자동완성 기능과 kubectl --> k로 사용하기
sudo apt install bash-completion
source /usr/share/bash-completion/bash_completion

echo 'source <(kubectl completion bash)' >>~/.bashrc
echo 'alias k=kubectl' >>~/.bashrc
echo 'complete -F __start_kubectl k' >>~/.bashrc

source ~/.bashrc
```

### (선택) master2, master3를 Control Plane으로 추가

- master1만 먼저 설치했더라도 `vagrant up master2 master3`를 실행한 후 추가할 수 있음
- master2의 join이 끝난 후 master3를 추가함 (한 대씩 차례로 실행)
- etcd는 과반수가 살아 있어야 동작하므로 master 3대를 권장함
  - 3대 : 한 대가 중단되어도 클러스터를 제어할 수 있음
  - 2대 : 한 대만 중단되어도 etcd 쿼럼이 깨져 클러스터를 제어할 수 없음

```sh
# master2, master3에서 작업
ssh user1@192.168.56.202
ssh user1@192.168.56.203

# kubeadm init 출력 중 --control-plane 옵션이 있는 join 명령어에 sudo와 --apiserver-advertise-address를 붙여서 실행함
# --apiserver-advertise-address에는 해당 노드의 IP를 지정 (master3는 192.168.56.203)
$ sudo kubeadm join 192.168.56.200:6443 --token <token> --discovery-token-ca-cert-hash sha256:<hash> --control-plane --certificate-key <key> --apiserver-advertise-address=192.168.56.202

# certificate-key는 2시간 후 만료됨. 만료되었다면 master1에서 다시 생성
# sudo kubeadm init phase upload-certs --upload-certs
```

### 작업자 노드 추가(worker1~worker3에서 수행)

- 자신의 컴퓨터 용량에 따라 worker node를 2개로 줄일 수 있음
  - 기본은 worker node 3EA 설치

```sh
# worker1,2,3에서 작업
ssh user1@192.168.56.211
ssh user1@192.168.56.212
ssh user1@192.168.56.213

# master1에서 kubeadm init 명령어 수행후 콘솔에 출력된 join 명령어 앞에 sudo를 붙여서 실행함. 형식은 다음과 같음
$ sudo kubeadm join 192.168.56.200:6443 --token <token> --discovery-token-ca-cert-hash sha256:<hash>

# 만일 token과 hash 값을 알수 없다면 master1에서 다음 명령어 실행하여 확인
# kubeadm token list
# kubeadm token create --print-join-command

```

### [Calico](https://projectcalico.docs.tigera.io/getting-started/kubernetes/quickstart) CNI 플러그인을 설치함.

```sh
## master1(192.168.56.201)에 접속한 터미널에서 실행
## calico CNI 설치
kubectl create -f https://raw.githubusercontent.com/projectcalico/calico/v3.33.1/manifests/tigera-operator.yaml
## 잠시 대기 후 다음 명령어 실행
kubectl create -f ~/vagrant/conf/calico-resources.yaml

## 설치 확인 - 다음과 같은 상태가 될 때까지 대기
$ kubectl get pods -A
NAMESPACE         NAME                                      READY   STATUS    RESTARTS        AGE
calico-system     calico-apiserver-5b7cddcdfb-9sl5x         1/1     Running   0               3m36s
calico-system     calico-apiserver-5b7cddcdfb-bmxvt         1/1     Running   0               3m36s
calico-system     calico-kube-controllers-55bd87978-nzsz4   1/1     Running   0               3m33s
calico-system     calico-node-6b5sr                         1/1     Running   0               3m19s
calico-system     calico-node-c5wxh                         1/1     Running   0               3m20s
calico-system     calico-node-h6jjn                         1/1     Running   0               3m1s
calico-system     calico-node-mzm29                         1/1     Running   0               3m20s
calico-system     calico-typha-74b4895f4c-v2jf9             1/1     Running   0               3m35s
calico-system     calico-typha-74b4895f4c-wlmvh             1/1     Running   0               3m33s
calico-system     csi-node-driver-7sg6f                     2/2     Running   0               3m34s
calico-system     csi-node-driver-9gzrz                     2/2     Running   0               3m34s
calico-system     csi-node-driver-gccqv                     2/2     Running   0               3m34s
calico-system     csi-node-driver-sqdbx                     2/2     Running   0               3m34s
kube-system       coredns-589f44dc88-25cmb                  1/1     Running   0               7m34s
kube-system       coredns-589f44dc88-6btfw                  1/1     Running   0               7m34s
kube-system       etcd-master1                              1/1     Running   0               8m6s
kube-system       kube-apiserver-master1                    1/1     Running   0               8m6s
kube-system       kube-controller-manager-master1           1/1     Running   0               8m6s
kube-system       kube-proxy-4klwk                          1/1     Running   0               5m24s
kube-system       kube-proxy-8zb9w                          1/1     Running   0               5m18s
kube-system       kube-proxy-clltt                          1/1     Running   0               7m34s
kube-system       kube-proxy-ftxb2                          1/1     Running   0               5m8s
kube-system       kube-scheduler-master1                    1/1     Running   0               8m6s
tigera-operator   tigera-operator-57886bd678-x5pg9          1/1     Running   0               4m11s
```

### 로컬 컴퓨터에 3노드 k8s 클러스터 구성 완료 확인

```sh
# master1에 접속한 터미널에서 다음 명령어 실행
$ kubectl get nodes
NAME      STATUS   ROLES           AGE     VERSION
master1   Ready    control-plane   10m     v1.37.4
worker1   Ready    <none>          7m2s    v1.37.4
worker2   Ready    <none>          6m56s   v1.37.4
worker3   Ready    <none>          6m46s   v1.37.4
```

---

## metalLB 설치 (v0.16.1 기준)

#### 공식문서

https://metallb.universe.tf/installation/

- 설정 작업은 maser 노드에서 진행합니다.

#### kube-proxy의 strictARP 설정값을 true로 변경

```sh
kubectl get configmap kube-proxy -n kube-system -o yaml | \
  sed -e "s/strictARP: false/strictARP: true/" | \
  kubectl apply -f - -n kube-system
```

#### yaml 파일 이용해 metalLB 설치

```sh
kubectl apply -f https://raw.githubusercontent.com/metallb/metallb/v0.16.1/config/manifests/metallb-native.yaml
```

#### 설치된 metalLB 요소 확인

```sh
$ kubectl get all -n metallb-system
NAME                             READY   STATUS    RESTARTS   AGE
pod/controller-658745d67-bnz4q   1/1     Running   0          97s
pod/speaker-2qbqw                1/1     Running   0          97s
pod/speaker-blsq2                1/1     Running   0          97s
pod/speaker-hkjzh                1/1     Running   0          97s
pod/speaker-vls8k                1/1     Running   0          97s

NAME                              TYPE        CLUSTER-IP      EXTERNAL-IP   PORT(S)   AGE
service/metallb-webhook-service   ClusterIP   10.101.26.114   <none>        443/TCP   98s

NAME                     DESIRED   CURRENT   READY   UP-TO-DATE   AVAILABLE   NODE SELECTOR            AGE
daemonset.apps/speaker   4         4         4       4            4           kubernetes.io/os=linux   97s

NAME                         READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/controller   1/1     1            1           97s

NAME                                   DESIRED   CURRENT   READY   AGE
replicaset.apps/controller-658745d67   1         1         1       97s
```

#### External IP로 사용할 IP Address Pool 과 L2 Advertisement 설정

```sh
$ cat ~/vagrant/conf/ip-addr-pool.yaml
apiVersion: metallb.io/v1beta1
kind: IPAddressPool
metadata:
  name: metallb-ip-pool
  namespace: metallb-system
spec:
  addresses:
  - 192.168.56.51-192.168.56.80         #외부에서 접근가능한 IP 대역 지정
  autoAssign: true
---
apiVersion: metallb.io/v1beta1
kind: L2Advertisement
metadata:
  namespace: metallb-system
  name: example
spec:
  ipAddressPools:
  - metallb-ip-pool	    #직전 설정한 ip-pool 객체 지정
  nodeSelectors:	      # ip-pool을 이용해 접근하는 노드 지정 worker1, worker2 지정
  - matchLabels:
      kubernetes.io/hostname: worker1
  - matchLabels:
      kubernetes.io/hostname: worker2

$ kubectl apply -f ~/vagrant/conf/ip-addr-pool.yaml
```

#### LoadBalancer 테스트

```sh
$ kubectl apply -f ~/vagrant/conf/deployment.yaml
$ kubectl apply -f ~/vagrant/conf/svc-lb.yaml

$ kubectl get all
$ kubectl get all
NAME                                 READY   STATUS    RESTARTS   AGE
pod/nodeapp-deploy-986b998c4-kdbq8   1/1     Running   0          117s
pod/nodeapp-deploy-986b998c4-qfmjm   1/1     Running   0          117s

NAME                 TYPE           CLUSTER-IP      EXTERNAL-IP     PORT(S)        AGE
service/kubernetes   ClusterIP      10.96.0.1       <none>          443/TCP        17m
service/nodeapp-lb   LoadBalancer   10.103.201.26   192.168.56.51   80:31966/TCP   105s

NAME                             READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/nodeapp-deploy   2/2     2            2           117s

NAME                                       DESIRED   CURRENT   READY   AGE
replicaset.apps/nodeapp-deploy-986b998c4   2         2         2       117s

$ curl http://192.168.56.51
  <div>
    <h2> Version: 1.0.0 </h2>
    <h2> 호스트명 : nodeapp-deploy-986b998c4-qfmjm </h2>
  </div>

$ curl http://192.168.56.51
  <div>
    <h2> Version: 1.0.0 </h2>
    <h2> 호스트명 : nodeapp-deploy-986b998c4-kdbq8 </h2>
  </div>
```

#### 테스트용 deployment, sercice 삭제

```sh
$ kubectl delete -f ~/vagrant/conf/deployment.yaml
$ kubectl delete -f ~/vagrant/conf/svc-lb.yaml
```

---

## Ingress NGINX controller 테스트

[https://kubernetes.github.io/ingress-nginx/deploy/baremetal](https://kubernetes.github.io/ingress-nginx/deploy/baremetal).

- 2026년 3월에 기술지원 종료 - 다음 섹션에서 설명하는 haproxy-ingress-controller 사용할 것

#### 미리 설치할 것

- metalLB가 설치되어 있어야 함

#### ingress-nginx-controller 설치

```sh
$ kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.14.1/deploy/static/provider/baremetal/deploy.yaml

# 설치 확인
$ kubectl get all -n ingress-nginx
NAME                                           READY   STATUS      RESTARTS   AGE
pod/ingress-nginx-admission-create-xwll5       0/1     Completed   0          28s
pod/ingress-nginx-admission-patch-6kp5x        0/1     Completed   1          28s
pod/ingress-nginx-controller-548946fc6-xzs2j   1/1     Running     0          28s

NAME                                         TYPE        CLUSTER-IP       EXTERNAL-IP   PORT(S)                      AGE
service/ingress-nginx-controller             NodePort    10.110.86.20     <none>        80:30262/TCP,443:32420/TCP   29s
service/ingress-nginx-controller-admission   ClusterIP   10.110.172.255   <none>        443/TCP                      29s

NAME                                       READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/ingress-nginx-controller   1/1     1            1           29s

NAME                                                 DESIRED   CURRENT   READY   AGE
replicaset.apps/ingress-nginx-controller-548946fc6   1         1         1       29s

NAME                                       STATUS     COMPLETIONS   DURATION   AGE
job.batch/ingress-nginx-admission-create   Complete   1/1           7s         28s
job.batch/ingress-nginx-admission-patch    Complete   1/1           8s         28s
```

#### ingress-nginx-controller의 Service Type을 LoadBalancer로 변경

```sh
kubectl -n ingress-nginx patch service ingress-nginx-controller -p '{"spec":{"type":"LoadBalancer"}}'

# 변경후 EXTERNAL-IP 값 확인 (아래 예시에서는 192.168.56.51)
$ kubectl get svc -n ingress-nginx
NAME                                 TYPE           CLUSTER-IP       EXTERNAL-IP     PORT(S)                      AGE
ingress-nginx-controller             LoadBalancer   10.110.86.20     192.168.56.51   80:30262/TCP,443:32420/TCP   5m27s
ingress-nginx-controller-admission   ClusterIP      10.110.172.255   <none>          443/TCP                      5m27s
```

#### Service, Deployment 실행

```sh
# nodeapp1.yaml : /path1/* 패턴에 대한 요청 처리 애플리케이션
# nodeapp2.yaml : /path2/* 패턴에 대한 요청 처리 애플리케이션

$ kubectl apply -f ~/vagrant/conf/nodeapp1.yaml
$ kubectl apply -f ~/vagrant/conf/nodeapp2.yaml

# ingress 파일 편집 : host 필드의 값을 앞에서 hosts 파일에 등록한 hostname(demo.example.com) 으로 변경
$ cat ~/vagrant/conf/nodeapp-ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: example-ingress
  annotations:
    nginx.ingress.kubernetes.io/rewrite-target: /$2
spec:
  ingressClassName: nginx
  rules:
  # external ip를 적용함
  - host: demo.192.168.56.51.nip.io
    http:
      paths:
      - pathType: ImplementationSpecific
        path: /path1(/|$)(.*)
        backend:
          service:
            name: svc-nodeapp1
            port:
              number: 8080
      - pathType: ImplementationSpecific
        path: /path2(/|$)(.*)
        backend:
          service:
            name: svc-nodeapp2
            port:
              number: 8080

# ingresss 적용하기
$ kubectl apply -f ~/vagrant/conf/nodeapp-ingress.yaml
```

#### hosts 파일을 등록한 Host 또는 master1 노드에서 다음과 같이 요청해보기

```sh
$ curl http://demo.192.168.56.51.nip.io/path1/abc
  <div style="background-color:aqua">
    <h2> nodeapp-path1</h2>
    <h2> 호스트명 : nodeapp-path1-84c8cb66df-zglw2 </h2>
    <h2> 요청경로 : abc </h2>
  </div>

$ curl http://demo.192.168.56.51.nip.io/path2/abc
  <div style="background-color:yellow">
    <h2> nodeapp-path2</h2>
    <h2> 호스트명 : nodeapp-path2-7c48f69bb5-x6rkm </h2>
    <h2> 요청경로 : abc </h2>
  </div>
```

#### 리소스 삭제

```sh
kubectl delete -f ~/vagrant/conf/nodeapp1.yaml
kubectl delete -f ~/vagrant/conf/nodeapp2.yaml
kubectl delete -f ~/vagrant/conf/nodeapp-ingress.yaml
kubectl delete -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/controller-v1.14.1/deploy/static/provider/baremetal/deploy.yaml
kubectl delete namespaces ingress-nginx
```

---

## haproxy ingress controller 테스트

#### 미리 설치할 것

- metalLB가 설치되어 있어야 함
- helm 도구를 클라이언트에 설치해야 함

```
# helm 클라이언트 설치
curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4
chmod 700 get_helm.sh
./get_helm.sh
```

#### haproxy-ingress-controller 설치

```
# helm repo 추가
helm repo add haproxytech https://haproxytech.github.io/helm-charts
helm repo update

# haproxy-controller 네임스페이스에 haproxy-ingress-controller 설치
# service 타입을 LB로 설정하고 LB의 IP 주소를 192.168.56.60으로 설정. 이를 위해 metalLB가 미리 설정되어야 함
kubectl create ns haproxy-controller
helm upgrade -i -n haproxy-controller haproxy-ingress haproxytech/kubernetes-ingress \
--set controller.service.type=LoadBalancer \
--set controller.service.loadBalancerIP=192.168.56.60 \
--set controller.ingressClass=haproxy \
--set controller.ingressClassResource.name=haproxy \
--set controller.ingressClassResource.enabled=true \
--set controller.service.enablePorts.quic=false \
--set-string controller.extraArgs[0]=--disable-quic \
--set controller.resources.requests.memory=256Mi \
--set controller.resources.limits.memory=512Mi

# 설치된 구성요소 확인
kubectl get all -n haproxy-controller

```

#### Service, Deployment 설치

```sh
kubectl apply -f ~/vagrant/conf/nodeapp1.yaml
kubectl apply -f ~/vagrant/conf/nodeapp2.yaml
```

#### Ingress 설치

```sh
# haproxy-ingress.yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: path1-ingress
  annotations:
    haproxy.org/path-rewrite: "/path1/(.*) /\\1"
spec:
  ingressClassName: haproxy
  rules:
    - host: demo.192.168.56.60.nip.io
      http:
        paths:
          - pathType: ImplementationSpecific
            path: /path1/
            backend:
              service:
                name: svc-nodeapp1
                port:
                  number: 8080
---
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: path2-ingress
  annotations:
    haproxy.org/path-rewrite: "/path2/(.*) /\\1"
spec:
  ingressClassName: haproxy
  rules:
    - host: demo.192.168.56.60.nip.io
      http:
        paths:
          - pathType: ImplementationSpecific
            path: /path2/
            backend:
              service:
                name: svc-nodeapp2
                port:
                  number: 8080

```

```sh
# haproxy-ingress.yaml 적용
kubectl apply -f ~/vagrant/conf/haproxy-ingress.yaml
```

#### master1 노드에서 다음과 같이 요청해보기

```sh
$ curl http://demo.192.168.56.60.nip.io/path1/abc
  <div style="background-color:aqua">
    <h2> nodeapp-path1</h2>
    <h2> 호스트명 : nodeapp-path1-84c8cb66df-zglw2 </h2>
    <h2> 요청경로 : abc </h2>
  </div>

$ curl http://demo.192.168.56.60.nip.io/path2/abc
  <div style="background-color:yellow">
    <h2> nodeapp-path2</h2>
    <h2> 호스트명 : nodeapp-path2-7c48f69bb5-x6rkm </h2>
    <h2> 요청경로 : abc </h2>
  </div>
```

#### 리소스 정리

```sh
kubectl delete -f ~/vagrant/conf/haproxy-ingress.yaml

kubectl delete -f ~/vagrant/conf/nodeapp1.yaml
kubectl delete -f ~/vagrant/conf/nodeapp2.yaml

helm uninstall haproxy-ingress -n haproxy-controller
kubectl delete namespaces haproxy-controller
```
