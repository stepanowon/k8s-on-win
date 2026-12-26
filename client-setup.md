# 윈도우에 k8s 관련 Client 도구 설정 방법

## WSL1 & Linux 설정

WSL2는 Hyper-V 기반의 가상 머신이므로 사용하지 않습니다. WSL2를 위해 Hyper-V를 켜면 VirtualBox VM이 느려지거나 멈출 수 있습니다. WSL1은 Hyper-V 없이 동작하며 Ubuntu 터미널과 이 문서의 클라이언트 도구를 사용할 수 있습니다.

### WSL2를 이미 사용하고 있다면 WSL1으로 변환

- 변환에는 WSL2가 필요하므로 [Hyper-V 끄기](README.md#hyper-v-끄기)보다 **먼저** 실행함
- WSL1에서는 Docker Desktop의 WSL2 방식과 WSL 안에 설치한 Docker를 사용할 수 없음

```powershell
# 배포판 이름과 버전 확인
wsl.exe -l -v
# 변환 전에 백업
wsl.exe --shutdown
wsl.exe --export Ubuntu-24.04 "$HOME\ubuntu-24.04-backup.tar"
# WSL1으로 변환
wsl.exe --set-version Ubuntu-24.04 1
```

### Linux용 Windows 하위 시스템 설치

PowerShell을 **관리자 권한**으로 실행한 후 다음 명령어를 실행합니다. '가상 머신 플랫폼'은 WSL2용이므로 켜지 않습니다.

```powershell
dism.exe /online /enable-feature /featurename:Microsoft-Windows-Subsystem-Linux /all /norestart
```

설치가 완료되면 시작 메뉴에서 '다시 시작'을 선택합니다.

> 명령어 대신 '제어판 - 프로그램 및 기능 - Windows 기능 켜기/끄기'에서 'Linux용 Windows 하위 시스템'만 체크해도 됩니다. 필요한 파일 다운로드 화면이 나타나면 '다운로드'를 진행합니다.

### WSL 설치

- 다음 사이트에서 설치 파일을 다운로드 받아 설치를 진행함
  - 아래 사이트에서 최신 버전의 Assets 에서 x64 용 msi 설치 파일을 다운로드받아서 실행
  - https://github.com/microsoft/WSL/releases
- powershell을 관리자 권한으로 실행한 후 다음 명령어를 실행
  - `wsl.exe --update`
  - `wsl.exe --set-default-version 1`
- Ubuntu 24 설치
  - `wsl.exe --install -d Ubuntu-24.04 --version 1`
  - 설치 후 사용자명과 패스워드를 설정해야 함
- `wsl.exe -l -v`를 실행하여 VERSION이 1인지 확인

### WSL1에서 인터넷 주소를 찾지 못한다면

`apt update`나 `curl`에서 주소를 찾을 수 없다는 오류가 나면 Ubuntu 터미널에서 DNS 서버를 직접 지정합니다.

```sh
# /etc/wsl.conf에 이미 [network] 항목이 있다면 그 항목을 직접 수정함
printf '[network]\ngenerateResolvConf = false\n' | sudo tee -a /etc/wsl.conf
sudo rm -f /etc/resolv.conf
printf 'nameserver 1.1.1.1\nnameserver 8.8.8.8\n' | sudo tee /etc/resolv.conf
```

## (선택) docker 설치

Docker는 이미지 빌드와 푸시에만 사용합니다. WSL1에서는 실행할 수 없으므로 **VirtualBox에 별도로 만든 Ubuntu 24.04 VM**에 설치합니다. k8s 노드(master, worker)에는 containerd가 이미 설치되어 있으므로 설치하지 않습니다.

### Docker용 Ubuntu 24.04 VM에 ssh로 접속하여 다음 설정

```sh
# git 설치
sudo apt update -y
sudo apt install git -y

# docker 설치
sudo apt update -y
sudo apt install apt-transport-https ca-certificates curl -y

curl -fsSL https://download.docker.com/linux/ubuntu/gpg | sudo apt-key add -

sudo add-apt-repository -y \
"deb [arch=amd64] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable"

sudo apt update -y
sudo apt install docker-ce docker-ce-cli containerd.io -y

sudo systemctl enable docker
sudo systemctl start docker
sudo chmod 666 /var/run/docker.sock
```

## WSL1의 우분투 Linux에 클라이언트 도구 설치

### kubectl : k8s 버전에 따라 달라질 수 있음

```
curl -LO https://dl.k8s.io/release/v1.37.4/bin/linux/amd64/kubectl
sudo install -o root -g root -m 0755 kubectl /usr/local/bin/kubectl
rm kubectl
```

### argocd CLI

```
curl -sSL -o argocd-linux-amd64 https://github.com/argoproj/argo-cd/releases/latest/download/argocd-linux-amd64
sudo install -m 555 argocd-linux-amd64 /usr/local/bin/argocd
rm argocd-linux-amd64
```

### kubectl argo rollout

```
curl -LO https://github.com/argoproj/argo-rollouts/releases/latest/download/kubectl-argo-rollouts-linux-amd64
chmod +x ./kubectl-argo-rollouts-linux-amd64
sudo mv ./kubectl-argo-rollouts-linux-amd64 /usr/local/bin/kubectl-argo-rollouts
```

### helm

```
curl -fsSL -o get_helm.sh https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-4
chmod 700 get_helm.sh
./get_helm.sh
rm get_helm.sh
```

## (선택)윈도우 Powershell에서 클라이언트 도구를 사용하고 싶다면

- kubectl
  - https://dl.k8s.io/release/v1.37.4/bin/windows/amd64/kubectl.exe
  - k8s 버전에 따라 달라질 수 있음
- argocd CLI
  - https://github.com/argoproj/argo-cd/releases/tag/v3.4.5
  - 가장 아래쪽 Assets 영역에서 윈도우용 파일을 다운로드받은 후 파일명을 argo.exe 로 변경
- kubectl argo rollout 다운로드
  - 다음 경로에서 다운로드
    - https://github.com/argoproj/argo-rollouts/releases/latest/download/kubectl-argo-rollouts-windows-amd64
  - 파일명을 kubectl-argo-rollouts.exe로 변경
- helm
  - 다음 경로에서 windows amd64 용 압축파일 다운로드
    - https://github.com/helm/helm/releases
  - 압축을 풀고 helm.exe 파일을 사용
- **다운로드 받은 파일을 하나의 디렉토리로 모은 뒤 path 환경 변수에 등록**
