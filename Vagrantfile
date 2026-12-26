# -*- mode: ruby -*-
# vi: set ft=ruby :

Vagrant.configure("2") do |config|
  config.vm.box     = "stepanowon/ubuntu-26.04"
  config.vm.box_url = "https://stepanowon.github.io/vagrant-boxes/ubuntu-26.04.json"
  
  config.vm.provider "virtualbox" do |vb|
    vb.memory = 4096
    vb.cpus = 2
    # box의 I/O APIC이 꺼져 있어 켜지 않으면 vCPU가 1개만 인식됨
    vb.customize ["modifyvm", :id, "--ostype", "Ubuntu_64", "--ioapic", "on"]
  end

  # Hyper-V가 켜진 윈도우에서는 부팅이 느리므로 대기 시간을 늘림
  config.vm.boot_timeout = 900
  # box의 기본 디스크(10GB)는 컨테이너 이미지를 저장하기에 부족함
  config.vm.disk :disk, size: "40GB", primary: true
  # box에서 비활성화된 공유 폴더를 다시 활성화함
  config.vm.synced_folder ".", "/vagrant", disabled: false

  # master1은 항상 설치하고, master2, master3는 HA 구성을 선택할 때만 설치함
  #   단일 master : vagrant up
  #   HA 구성     : vagrant up master1 master2 master3 worker1 worker2 worker3
  (1..3).each do |i|
    hostname = "master#{i}"
    config.vm.define hostname, autostart: (i == 1) do |node|
      node.vm.hostname = hostname
      node.vm.network "private_network", ip: "192.168.56.#{200 + i}"
      node.vm.provider "virtualbox" do |vb|
        vb.name = hostname
      end
      # API 서버용 가상 IP(192.168.56.200) 설정
      node.vm.provision "shell", name: "install-keepalived", path: "scripts/install-keepalived.sh"
    end
  end

  (1..3).each do |i|
    hostname = "worker#{'%01d' % i}"
    config.vm.define "#{hostname}" do |node|
      node.vm.hostname = "#{hostname}"
      node.vm.network "private_network", ip: "192.168.56.#{210 + i}"
      node.vm.provider "virtualbox" do |vb|
        vb.name = "worker#{'%01d' % i}"
        vb.cpus = 1
        vb.memory = 3072
      end
    end
  end

  shell_provision_configs = [
    {
      "name" => "set-host",
      "path" => "scripts/disable-ipv6.sh"
    },
    {
      "name" => "set-host",
      "path" => "scripts/set-host.sh"
    },
    {
      "name" => "set-user",
      "path" => "scripts/set-user.sh"
    },
    {
      "name" => "default-config",
      "path" => "scripts/default-config.sh"
    },
    {
      "name" => "install-containerd",
      "path" => "scripts/install-containerd.sh"
    },
    {
      "name" => "install-kubeadm",
      "path" => "scripts/install-kubeadm.sh"
    },
    {
      "name" => "sample-copy",
      "path" => "scripts/sample-copy.sh"
    }
  ]

  shell_provision_configs.each do |cfg|
    config.vm.provision "shell" do |s|
      s.name = cfg["name"]
      s.path = cfg["path"]
      s.privileged = cfg["privileged"] ? cfg["privileged"] : true
      s.args = cfg["args"] ? cfg["args"] : []
    end
  end

end
