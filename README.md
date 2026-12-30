# OsMutation
Reinstall Any OpenVZ/LXC VPS to Debian/CentOS/Alpine

## Features
- Support both OpenVZ 7 and LXC
- Support reinstall to multiple operating systems

## Usage
> **Destructive:** Back up your data and ensure console access first. OpenVZ 7 support with LXC images is experimental. Test the standard installer on a disposable container and verify networking and SSH after reboot.
```
wget -qO OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutation.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```
or
```
curl -fsSLo OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutation.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```
Tight mode (experimental, disks under 1 GiB) deletes the old system **before** downloading the target image. A failed download can leave the container unbootable.

```
wget -qO OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutationTight.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```

[![asciicast](https://asciinema.org/a/582009.svg)](https://asciinema.org/a/582009)

## Notice
- A fresh system will be installed and all old data will be wiped! Backup your important data first.
- OpenVZ 7 and above is support, not OpenVZ 6.
- Virtual Machine is not supported, such as kvm, xen and vmware

## How Does This work
Openvz and Lxc are typical container virtualization technologys. The host OS kernel is shared with both the host and other containers, and all the applications and runtime libraries required by os are packed together in container itself.

So if you want to replace the operating system, you can just replace the files in the container. That's it, simple and straightforward. Just pay attention to the order of action since there are some dependences of files.

## Template Sources
Both installers use [Misaka-blog LXC releases](https://github.com/Misaka-blog/OsMutation/releases) for LXC and OpenVZ. The `.tar.gz` rootfs assets contain XZ data. If no matching image is available, OpenVZ stops; only LXC falls back to Linux Containers. Tight mode still boots a temporary Alpine environment from LloydAsp before selecting the target.

## Thanks To
- Inspired by https://gist.github.com/trimsj/c1fefd650b5f49ceb8f3efc1b6a1404d

## To Do
- Support non-interactive mode by accepting arguments
- Support customed template source
- Support more operating system 
- Fix networking bug of CentOS under LXC
- Auto configure ipv6 network
