#!/bin/bash

# 检查root权限
if [[ $(whoami) != "root" ]]; then
    echo "错误！必须以root权限运行，请使用: sudo $0" >&2
    exit 1
fi

read -p "please select a language: english(0) 中文（简体）(1), please enter a number, 请输入一个数字: " lang

if [ "$lang" = "1" ]; then

    echo "此脚本仅支持 RHEL9~10/Rocky Linux9~10 及相关发行版（如Alma Linux）"
    echo "脚本质量无法保证，仅在测试服务器上验证过"
    echo "当前版本不支持RAID"
    echo ""

    read -p "请输入共享文件夹名称（只需名称，无需路径）: " name
    read -p "请输入NAS用户名: " name1

    # 创建共享目录
    mkdir -p "/mnt/$name"
    if [ $? -ne 0 ]; then
        echo "错误：创建目录 /mnt/$name 失败！" >&2
        exit 1
    fi

    echo "安装Samba..."
    dnf install -y epel-release
    dnf install -y samba samba-common samba-client

    # 创建用户和组
    groupadd samba_users 2>/dev/null || true
    if id "$name1" &>/dev/null; then
        usermod -a -G samba_users "$name1"
    else
        useradd -G samba_users "$name1"
    fi

    # 设置目录权限
    chown -R "$name1:samba_users" "/mnt/$name"
    chmod -R 2770 "/mnt/$name"

    cat << EOF | tee -a /etc/samba/smb.conf > /dev/null
[$name]
    path = /mnt/$name
    browseable = yes
    writable = yes
    read only = no
    force create mode = 0660
    force directory mode = 2770
    valid users = @samba_users
EOF

    # 设置Samba密码
    echo "请为Samba用户 $name1 设置密码:"
    smbpasswd -a "$name1"

    # 启动Samba服务
    systemctl enable --now smb
    systemctl enable --now nmb

    echo "安装NFS..."
    dnf install -y nfs-utils

    echo "/mnt/$name *(rw,sync,no_root_squash,subtree_check)" | tee -a /etc/exports > /dev/null
    exportfs -a

    firewall-cmd --permanent --add-service=samba
    firewall-cmd --reload

    systemctl enable --now nfs-server
    firewall-cmd --permanent --add-service=nfs
    firewall-cmd --permanent --add-service=mountd
    firewall-cmd --permanent --add-service=rpc-bind
    firewall-cmd --reload

    echo "安装Cockpit..."
    dnf install -y cockpit
    systemctl enable --now cockpit.socket
    firewall-cmd --permanent --add-service=cockpit
    firewall-cmd --reload

    echo ""
    echo "=== 安装完成 ==="
    echo "Cockpit管理界面: http://$(hostname -I | awk '{print $1}'):9090"
    echo "Samba共享地址: \\\\$(hostname -I | awk '{print $1}')\\$name (Windows)"
    echo "Samba共享地址: smb://$(hostname -I | awk '{print $1}')/$name (Linux/Mac)"
    echo "NFS共享地址: $(hostname -I | awk '{print $1}'):/mnt/$name"
    echo ""
    echo "请不要忘记star此项目"

else

    echo "This script only supports RHEL10/Rocky Linux10 and related distributions (e.g., Alma Linux)"
    echo "Script quality cannot be guaranteed, only tested on test servers"
    echo "Current version does not support RAID configuration"
    echo ""

    read -p "Enter shared folder name (name only, no path): " name
    read -p "Enter NAS username: " name1

    mkdir -p "/mnt/$name"
    if [ $? -ne 0 ]; then
        echo "Error: Failed to create directory /mnt/$name!" >&2
        exit 1
    fi

    echo "Installing Samba..."
    dnf install -y epel-release
    dnf install -y samba samba-common samba-client

    groupadd samba_users 2>/dev/null || true
    if id "$name1" &>/dev/null; then
        usermod -a -G samba_users "$name1"
    else
        useradd -G samba_users "$name1"
    fi

    chown -R "$name1:samba_users" "/mnt/$name"
    chmod -R 2770 "/mnt/$name"

    cat << EOF | tee -a /etc/samba/smb.conf > /dev/null
[$name]
    path = /mnt/$name
    browseable = yes
    writable = yes
    read only = no
    force create mode = 0660
    force directory mode = 2770
    valid users = @samba_users
    guest ok = no
EOF

    echo "Please set password for Samba user $name1:"
    smbpasswd -a "$name1"

    systemctl enable --now smb
    systemctl enable --now nmb

    echo "Installing NFS..."
    dnf install -y nfs-utils

    echo "/mnt/$name *(rw,sync,no_root_squash,subtree_check)" | tee -a /etc/exports > /dev/null
    exportfs -a

    firewall-cmd --permanent --add-service=samba
    firewall-cmd --reload

    systemctl enable --now nfs-server
    firewall-cmd --permanent --add-service=nfs
    firewall-cmd --permanent --add-service=mountd
    firewall-cmd --permanent --add-service=rpc-bind
    firewall-cmd --reload

    echo "Installing Cockpit..."
    dnf install -y cockpit
    systemctl enable --now cockpit.socket
    firewall-cmd --permanent --add-service=cockpit
    firewall-cmd --reload

    echo ""
    echo "=== Installation Complete ==="
    echo "Cockpit management interface: http://$(hostname -I | awk '{print $1}'):9090"
    echo "Samba share address: \\\\$(hostname -I | awk '{print $1}')\\$name (Windows)"
    echo "Samba share address: smb://$(hostname -I | awk '{print $1}')/$name (Linux/Mac)"
    echo "NFS share address: $(hostname -I | awk '{print $1}'):/mnt/$name"
    echo ""
    echo "Please don't forget to star this project!"

fi