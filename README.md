# OsMutation

Replace the userspace of a fresh Linux container with Alpine or Debian. The host kernel stays in place. This is not a full VM installer.

## Standard installer

**Selecting an image starts a destructive reinstall. The container reboots automatically on success, without another prompt.** Use a disposable VPS with provider console or reinstall access. Run as root. The installer prepares the image first, then replaces the old files before installing network and SSH packages. There is no rollback or local installation log. Capture terminal output if needed.

```
wget -qO OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutation.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```
or
```
curl -fsSLo OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutation.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```

The standard installer targets direct root SSH access and a single network interface. It keeps the root password record and `/root/.ssh` (including any private keys), and writes the SSH ports and login settings to a server configuration snippet. SSH host keys may change. Keep the provider console open and test a new connection after reboot.

**Switching to Alpine:** The default SSH server cannot verify a yescrypt root password. Test key-based root login before starting. With a yescrypt password, installation stops before download if there is no non-comment entry in `/root/.ssh/authorized_keys`. An entry does not prove that you can log in. Choose Debian to keep using that password.

The standard installer rejects KVM and stops if `virt-what` fails or returns nothing. Other detected environments pass the check, but this does **not** establish compatibility. Use only on disposable containers. Full VMs such as Xen HVM or VMware can become unbootable because no kernel or bootloader is installed.

## Tight installer (legacy)

This separate small-disk installer does not include the standard installer’s new SSH and network migration. It deletes the old system **before** downloading the target image.

```
wget -qO OsMutation.sh https://raw.githubusercontent.com/qihang518887/OsMutation/main/OsMutationTight.sh && chmod u+x OsMutation.sh && ./OsMutation.sh
```

## Template sources

The standard installer uses only the [Linux Containers image index](https://images.linuxcontainers.org/meta/1.0/index-system) and its `rootfs.tar.xz` files. If the index is unavailable or no image matches, installation stops. The legacy Tight installer still uses Misaka-blog releases and a temporary Alpine environment from LloydAsp.

## Thanks To
- Inspired by https://gist.github.com/trimsj/c1fefd650b5f49ceb8f3efc1b6a1404d
