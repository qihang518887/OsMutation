#!/bin/bash
# Reinstall Any OpenVZ/LXC VPS to Debian/Alpine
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
                                                                                     
		Reinstall Any OpenVZ/LXC VPS to Debian/Alpine;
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

function install_requirement(){
    if command -v apk >/dev/null; then
        apk add --no-cache curl wget xz tar virt-what iproute2
    elif command -v apt-get >/dev/null; then
        apt-get update && apt-get install -y curl wget xz-utils virt-what iproute2
    elif command -v dnf >/dev/null; then
        dnf install -y curl wget xz tar virt-what iproute
    elif command -v yum >/dev/null; then
        yum install -y curl wget xz tar virt-what iproute
    else
        echo "Unsupported source package manager" >&2
        return 1
    fi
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
    image_list=$(printf '%s\n' "$release" | sed -nE 's@.*"browser_download_url":[[:space:]]*"(https://github\.com/Misaka-blog/OsMutation/releases/download/LXC-[^/]+/(alpine|debian)-[^/]+-'"$arch"'\.tar\.gz)".*@\1@p')
    if [[ -z $image_list && $cttype == lxc ]]; then
        image_list=$(wget -qO- https://images.linuxcontainers.org/meta/1.0/index-system |
            awk -F';' -v arch="$arch" '$1 ~ /^(alpine|debian)$/ && $3 == arch && $4 == "default" && $2 != "edge" {print "https://images.linuxcontainers.org" $NF "rootfs.tar.xz"}')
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
    wget -O- "$download_link" | tar -C /x -xJ || return 1
    [ -f /x/etc/alpine-release ] || [ -f /x/etc/debian_version ]
}

function migrate_ssh(){
    local settings
    # Debian sshd checks its privilege separation directory even for -T.
    if [ -f /etc/debian_version ]; then mkdir -p /run/sshd || return 1; fi
    settings=$(sshd -T | awk '
        $1 == "port" { ports++ }
        $1 == "permitrootlogin" { root++ }
        $1 == "passwordauthentication" { password++ }
        /^(port|permitrootlogin|passwordauthentication|pubkeyauthentication|kbdinteractiveauthentication) / { print }
        END { if (!ports || !root || !password) exit 1 }
    ') || return 1
    mkdir -p /x/etc/ssh/sshd_config.d || return 1
    printf '%s\n' "$settings" > /x/etc/ssh/sshd_config.d/00-osmutation.conf || return 1

    sed -i '/^root:/d' /x/etc/shadow || return 1
    grep '^root:' /etc/shadow >> /x/etc/shadow || return 1
    if [ -d /root/.ssh ]; then
        cp -a /root/.ssh /x/root/ || return 1
    fi
}

function migrate_network(){
    local dev route4 route6 addr4 addr6 gw4 gw6 dns=/etc/resolv.conf
    route4=$(ip -4 route show default | sed -n 1p)
    route6=$(ip -6 route show default | sed -n 1p)
    dev=$(awk '{for(i=1;i<NF;i++) if($i=="dev"){print $(i+1); exit}}' <<< "${route4:-$route6}")
    [ -n "$dev" ] || { echo "No default network interface" >&2; return 1; }

    addr4=$(ip -o -4 addr show dev "$dev" scope global | awk 'NR==1 {print $4}')
    addr6=$(ip -o -6 addr show dev "$dev" scope global | awk '!/ dynamic / && /forever/ {print $4; exit}')
    if grep -Eqs "^[[:space:]]*iface[[:space:]]+$dev[[:space:]]+inet[[:space:]]+dhcp([[:space:]]|$)" /etc/network/interfaces /etc/network/interfaces.d/* ||
       [[ $route4 == *" proto dhcp"* ]] || ip -o -4 addr show dev "$dev" scope global | grep -q " dynamic "; then
        addr4=dhcp
    fi
    [ -n "$addr4$addr6" ] || { echo "No usable address on $dev" >&2; return 1; }

    gw4=$(awk '$2=="via" {print $3}' <<< "$route4")
    gw6=$(awk '$2=="via" {print $3}' <<< "$route6")
    mkdir -p /x/etc/network || return 1
    {
        printf 'auto lo\niface lo inet loopback\n\nauto %s\n' "$dev"
        if [[ $addr4 == dhcp ]]; then
            echo "iface $dev inet dhcp"
        elif [ -n "$addr4" ]; then
            echo "iface $dev inet static"
            echo "    address $addr4"
            if [[ $gw4 && ( $addr4 == */32 || $route4 == *" onlink"* ) ]]; then
                echo "    up ip route replace $gw4 dev $dev scope link"
                echo "    up ip route replace default via $gw4 dev $dev"
            elif [ -n "$gw4" ]; then
                echo "    gateway $gw4"
            elif [ -n "$route4" ]; then
                echo "    up ip route replace default dev $dev"
            fi
        fi
        if [ -n "$addr6" ]; then
            echo "iface $dev inet6 static"
            echo "    address $addr6"
            if [ -n "$gw6" ]; then echo "    gateway $gw6"; fi
        fi
    } > /x/etc/network/interfaces || return 1

    # The source systemd-resolved stub will not be running in the new image.
    if grep -Eq '^nameserver[[:space:]]+127\.0\.0\.53([[:space:]]|$)' "$dns" && [ -r /run/systemd/resolve/resolv.conf ]; then
        dns=/run/systemd/resolve/resolv.conf
    fi
    rm -f /x/etc/resolv.conf && cp -L "$dns" /x/etc/resolv.conf
}

function replace_os(){
    local result=0
    mkdir /x/oldroot || return 1
    mount --bind / /x/oldroot || return 1
    # Keep the target shell and its tools available until the final move.
    chroot /x /bin/sh -e <<'SWAP' || result=$?
cd /oldroot
for entry in * .[!.]* ..?*; do
    case "$entry" in dev|proc|sys|run|x) continue ;; esac
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    rm -rf -- "./$entry"
done
cd /
set --
for entry in * .[!.]* ..?*; do
    case "$entry" in dev|proc|sys|run|oldroot) continue ;; esac
    [ -e "$entry" ] || [ -L "$entry" ] || continue
    set -- "$@" "./$entry"
done
exec mv "$@" /oldroot/
SWAP
    hash -r
    umount /x/oldroot || return 1
    (( result == 0 )) || return "$result"
    rmdir /x/oldroot && rm -rf /x
}

function post_install(){
    if [ -f /etc/alpine-release ]; then
        apk add --no-cache openssh ifupdown-ng || return 1
        rc-update add sshd default || return 1
        rc-update add networking default || return 1
        sed -i 's/--auto/-a/' /etc/init.d/networking || return 1
    else
        apt-get update || return 1
        local packages=(openssh-server ifupdown)
        if grep -q ' inet dhcp$' /etc/network/interfaces; then packages+=(dhcpcd-base); fi
        DEBIAN_FRONTEND=noninteractive apt-get install -y "${packages[@]}" || return 1
        if [ -f /lib/systemd/system/systemd-networkd.service ]; then
            systemctl --root=/ disable systemd-networkd.service || return 1
        fi
        systemctl --root=/ enable networking.service ssh.service || return 1
    fi
    sync
    while [ "$reboot_ans" != 'yes' -a "$reboot_ans" != 'no' ] ; do
        echo -ne "\e[1;33mreboot now? (yes/no):\e[m"
        read reboot_ans  < /dev/tty || return 1
    done

    if [ "$reboot_ans" == 'yes' ] ; then
        reboot -f
    fi
}

function main(){
    export PATH="/usr/sbin:/usr/bin:/sbin:/bin:$PATH"
    print_help
    echo -e '\e[1;32minstall requirement...\e[m'
    install_requirement || return 1
    read_virt_tech
    read_lxc_template || return 1

    echo -e '\e[1;32mdownloading template...\e[m'
    download_rootfs || return 1
    echo -e '\e[1;32mmigrating configuration\e[m'
    migrate_ssh || return 1
    migrate_network || return 1
    echo -e '\e[1;32mreplacing old files\e[m'
    replace_os || return 1
    echo -e '\e[1;32mpost processing...\e[m'
    post_install
}

main 2>&1 | tee reinstall.log
exit "${PIPESTATUS[0]}"
