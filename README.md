# OsMutation

Replace the userspace of a fresh LXC or OpenVZ 7 container with Alpine or Debian. The host kernel stays in place. KVM and other virtual machines are not supported.

## Standard installer

**This deletes the old system.** Use a disposable VPS with provider console or reinstall access. Run as root. The installer prepares the image first, then replaces the old files before installing network and SSH packages. There is no rollback.

```
wget -qO OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutation.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```
or
```
curl -fsSLo OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutation.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```

The standard installer targets direct root SSH access and a single network interface. It keeps the root password record and `/root/.ssh` (including any private keys), and writes the SSH ports and login settings to a server configuration snippet. SSH host keys may change. Keep the provider console open and test a new connection after reboot.

OpenVZ uses LXC images experimentally. Test networking and SSH on your provider before relying on a particular image.

## Tight installer (legacy)

This separate small-disk installer does not include the standard installer’s new SSH and network migration. It deletes the old system **before** downloading the target image.

```
wget -qO OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutationTight.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```

## Template sources

Both installers use [Misaka-blog LXC releases](https://github.com/Misaka-blog/OsMutation/releases) for LXC and OpenVZ. The `.tar.gz` rootfs assets contain XZ data. If no matching image is available, OpenVZ stops; only LXC falls back to Linux Containers. Tight mode still boots a temporary Alpine environment from LloydAsp before selecting the target.

## Thanks To
- Inspired by https://gist.github.com/trimsj/c1fefd650b5f49ceb8f3efc1b6a1404d
