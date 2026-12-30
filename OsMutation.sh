#!/bin/bash
# Reinstall Any OpenVZ/LXC VPS to Debian/CentOS/Alpine
# Author: Lloyd@nodeseek.com
# WARNING: A fresh system will be installed and all old data will be wiped.
# License: GPLv3; Partly based on https://gist.github.com/trimsj/c1fefd650b5f49ceb8f3efc1b6a1404d

function print_help(){
    echo -ne "\e[1;32m"
    cat <<- EOF
                                                                                     
		 ██████╗ ███████╗███╗   ███╗██╗   ██╗████████╗ █████╗ ████████╗██╗ ██████╗ ███╗   ██╗
		██╔═══██╗██╔════╝████╗ ████║██║   ██║╚══██╔══╝██╔══██╗╚══██╔══╝██║██╔═══██╗████╗  ██║
		██║   ██║███████╗██╔████╔██║██║   ██║   ██║   ███████║   ██║   ██║██║   ██║██╔██╗ ██║
		██║   ██║╚════██║██║╚██╔╝██║██║   ██║   ██║   ██╔══██║   ██║   ██║██║   ██║██║╚██╗██║
		╚██████╔╝███████║██║ ╚═╝ ██║╚██████╔╝   ██║   ██║  ██║   ██║   ██║╚██████╔╝██║ ╚████║
		 ╚═════╝ ╚══════╝╚═╝     ╚═╝ ╚═════╝    ╚═╝   ╚═╝  ╚═╝   ╚═╝   ╚═╝ ╚═════╝ ╚═╝  ╚═══╝
                                                                                     
		Reinstall Any OpenVZ/LXC VPS to Debian/CentOS/Alpine;
		[warning] A fresh system will be installed and all old data will be wiped!
		Author: Lloyd@nodeseek.com
	EOF
    echo -ne "\e[m"
}

function read_virt_tech(){
    cttype=$(virt-what | sed -n 1p)
    if [[ $cttype == "kvm" ]]; then
        echo "Only LXC and OpenVZ containers are supported." >&2
        exit 1
    fi
    if [[ $cttype == "lxc" || $cttype == "openvz" ]]; then
        [[ $cttype == "lxc" ]] && echo -e '\e[1;33mYour container type: lxc\e[m' || echo -e '\e[1;33mYour container type: openvz\e[m'
    else
        while [ "$cttype" != 'lxc' -a "$cttype" != 'openvz' ] ; do
            echo -ne "\e[1;33mplease input container type (lxc/openvz):\e[m"
            read cttype  < /dev/tty
        done
    fi
}

function install(){
    if [ -n "$(command -v apt)" ] ; then
        cmd1="apt-get"
        cmd2="apt-get install -y"
    elif [ -n "$(command -v yum)" ] ; then
        cmd1="yum"
        cmd2="yum install -y"
    elif [ -n "$(command -v dnf)" ] ; then
        cmd1="dnf"
        cmd2="dnf install -y"
    elif [ -n "$(command -v apk)" ] ; then
        cmd1="apk"
        cmd2="apk add"
    else
        echo "Error: Not Supported Os"
        exit 1
    fi
    $cmd1 update
    $cmd2 "$@"
}

function read_lxc_template(){
    local arch release image_list os_index
    case $(uname -m) in
        x86_64) arch=amd64 ;;
        aarch64) arch=arm64 ;;
        i?86) arch=i386 ;;
        *) echo "Unsupported architecture" >&2; return 1 ;;
    esac
    if [[ $cttype == openvz ]]; then
        echo "Experimental: LXC images on OpenVZ. Networking and SSH may fail after reboot."
    fi
    release=$(curl -fsSL https://api.github.com/repos/Misaka-blog/OsMutation/releases/latest) || release=
    image_list=$(printf '%s\n' "$release" | sed -nE 's@.*"browser_download_url":[[:space:]]*"(https://github\.com/Misaka-blog/OsMutation/releases/download/LXC-[^/]+/[^/]+-'"$arch"'\.tar\.gz)".*@\1@p')
    if [[ -z $image_list && $cttype == lxc ]]; then
        image_list=$(wget -qO- https://images.linuxcontainers.org/meta/1.0/index-system |
            awk -F';' -v arch="$arch" '$1 ~ /^(alpine|debian|centos)$/ && $3 == arch && $4 == "default" && $2 != "edge" {print "https://images.linuxcontainers.org" $NF "rootfs.tar.xz"}')
    fi
    if [[ -z $image_list ]]; then
        echo "No LXC images available for $arch. Aborting." >&2
        return 1
    fi
    printf '%s\n' "$image_list" | sed -E 's@.*/images/([^/]+)/([^/]+)/([^/]+)/.*@\1-\2-\3@; s@.*/@@; s/\.tar\.gz$//' | nl
    while true; do
        read -r -p "Please select OS (number): " os_index || return 1
        [[ $os_index =~ ^[1-9][0-9]*$ ]] || continue
        download_link=$(printf '%s\n' "$image_list" | sed -n "${os_index}p")
        [[ -n $download_link ]] && break
    done
}

function download_rootfs(){
    set -o pipefail
    cd / || return 1
    mkdir /x || return 1
    wget -O- "$download_link" | tar -C /x -xJv
}

function migrate_configuration(){
    # save root password and ssh directory
    sed -i '/^root:/d' /x/etc/shadow
    grep '^root:' /etc/shadow >> /x/etc/shadow
    [ -d /root/.ssh ] && cp -a /root/.ssh /x/root/

    # save network configuration
    dev=$(awk '$2 == 00000000 { print $1 }' /proc/net/route)
    [ -d /x/etc/network/ ] || mkdir -p /x/etc/network/
    ipaddr_with_mask=$(ip addr show dev $dev | sed -nE '/global/s/.*inet (.+) brd.*$/\1/p' | head -n 1)
    hostname=$(hostname)
    route_part="$(ip route show default 0.0.0.0/0 | sed -E 's/^(.*dev [^ ]+).*$/\1/')"
    gateway_line="up ip route add $route_part"

    # manual save network
    if [ -f /etc/network/interfaces ] && grep static /etc/network/interfaces > /dev/null ; then
        cp -rf /etc/network/interfaces /x/etc/network/interfaces
    else
        cat > /x/etc/network/interfaces <<- EOF
			auto lo
			iface lo inet loopback

			auto $dev
			iface $dev inet static
			address $ipaddr_with_mask
			$gateway_line

			hostname $hostname
		EOF
    fi

    rm /x/etc/resolv.conf
	cat > /x/etc/resolv.conf <<- EOF
		nameserver 8.8.8.8
		nameserver 2001:4860:4860::8888
	EOF
}

function install_requirement(){
    # prevent no access on ipv6 only vps
    ping -c 3 api.github.com || echo "nameserver 2a00:1098:2c::1"  >  /etc/resolv.conf 
    
    if [ -n "$(command -v apk)" ] ; then
        install curl sed gawk wget gzip xz tar virt-what
    else
        install curl sed gawk wget gzip xz-utils virt-what
    fi
}

function chroot_run(){
    if grep -qi alpine /x/etc/issue; then
        chroot "/x/" sh -c "[ -f /bin/bash ] || apk add bash"
    fi
    chroot "/x/" /bin/bash -c "$*"
}

function replace_os(){
    mkdir /x/oldroot
    mount --bind / /x/oldroot
    chroot_run 'cd /oldroot; '`
        `'rm -rf $(ls /oldroot | grep -vE "(^dev|^proc|^sys|^run|^x)") ; '`
        `'cd /; '`
        `'mv -f $(ls / | grep -vE "(^dev|^proc|^sys|^run|^oldroot)") /oldroot'
    umount /x/oldroot
}

function post_install(){
    export PATH="/usr/sbin:/usr/bin:/sbin:/bin"
    if grep -qi alpine /etc/issue; then
        install openssh bash
        rc-update add sshd default
        rc-update add mdev sysinit
        rc-update add devfs sysinit
        if [ "$cttype" == 'lxc' ] ; then
            apk add ifupdown-ng
            rc-update add networking default
            sed -i 's/--auto/-a/' /etc/init.d/networking # fix bug in networking script of lxc
        fi
    elif grep -qi debian /etc/issue; then
        install ssh
        if [ "$cttype" == 'lxc' ] ; then
            install ifupdown
            systemctl disable systemd-networkd.service
        fi
    elif grep -qi centos /etc/issue; then
        install openssh
        if [ "$cttype" == 'lxc' ] ; then
            install ifupdown
            systemctl disable systemd-networkd.service
            # To-Do: Network service of CentOS need modify
        fi
    fi
    echo PermitRootLogin yes >> /etc/ssh/sshd_config
    rm -rf /x
    sync
    while [ "$reboot_ans" != 'yes' -a "$reboot_ans" != 'no' ] ; do
        echo -ne "\e[1;33mreboot now? (yes/no):\e[m"
        read reboot_ans  < /dev/tty
    done

    if [ "$reboot_ans" == 'yes' ] ; then
        reboot -f
    fi
}

function main(){
    print_help
    echo -e '\e[1;32minstall requirement...\e[m'
    install_requirement
    read_virt_tech
    read_lxc_template || return 1

    echo -e '\e[1;32mdownloading template...\e[m'
    download_rootfs || return 1
    echo -e '\e[1;32mmigrating configuration\e[m'
    migrate_configuration
    echo -e '\e[1;32mreplacing old files\e[m'
    replace_os
    echo -e '\e[1;32mpost processing...\e[m'
    post_install
}

main 2>&1 | tee reinstall.log
exit "${PIPESTATUS[0]}"
