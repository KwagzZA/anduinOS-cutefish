
## Upstream minimum versions (candidate in AnduinOS 2.0 LTS)

| What | Package | Need | Candidate | Installed |
|---|---|---|---|---|
| Wayland | libwayland-dev | >=1.23 | 1.24.0-2 |  |
| wayland-protocols | wayland-protocols | >=1.39 | 1.47-1 | 1.47-1 |
| PipeWire | libpipewire-0.3-dev | >=0.3.65 | 1.6.2-1ubuntu1.3 |  |
| CMake | cmake | >=3.22 | 4.2.3-2ubuntu2 |  |
| GCC | g++ | C++20 | 4:15.2.0-5ubuntu1 | 4:15.2.0-5ubuntu1 |
| Clang | clang | any | 1:21.1.6-71 |  |
| libmpv | libmpv-dev | >=0.35 | 0.41.0-2ubuntu4 |  |
| Qt6 | qt6-base-dev | 6.x | 6.10.2+dfsg-7 |  |
| msgfmt | gettext | any | 0.23.2-1 | 0.23.2-1 |
| Zig | zig | (from-release-only) | 4ubuntu2 |  |
| Rust | cargo | (computer-use-only) | 1.93.1ubuntu1 |  |

## Build dependencies with no candidate (need a name mapping)

None: every build dependency resolves by its Debian name.

## Simulated install of all build dependencies

Resolves. New packages: 372, removals: 1

## Runtime dependencies (excluding cutefish-*) vs the installed system

| Dependency | Installed | Candidate |
|---|---|---|
| accountsservice | 23.13.9-8ubuntu5.2 | 23.13.9-8ubuntu5.2 |
| acl | 2.3.2-2 | 2.3.2-2 |
| appmenu-gtk3-module |  | 25.04-1build1 |
| bluez | 5.85-4ubuntu0.4 | 5.85-4ubuntu0.5 |
| btrfs-progs | 6.17.1-1build1 | 6.17.1-1build1 |
| dosfstools | 4.2-1.2build1 | 4.2-1.2build1 |
| e2fsprogs | 1.47.2-3ubuntu4 | 1.47.2-3ubuntu4 |
| eject | 2.41.3-3ubuntu2.2 | 2.41.3-3ubuntu2.4 |
| exfatprogs | 1.3.2-1 | 1.3.2-1 |
| fonts-inter |  | 4.1+ds-1 |
| fonts-noto-cjk | 1:20240730+repack1-1build1 | 1:20240730+repack1-1build1 |
| fonts-noto-color-emoji | 2.051-1build1 | 2.051-1build1 |
| fonts-noto-core | 20201225-2build1 | 20201225-2build1 |
| fonts-noto-mono | 20201225-2build1 | 20201225-2build1 |
| fuse3 | 3.18.2-1 | 3.18.2-1 |
| gnome-keyring | 50.0-1 | 50.0-1 |
| gsettings-desktop-schemas | 50.0-1ubuntu2 | 50.0-1ubuntu2 |
| libjxl0.11 | 0.11.1-6ubuntu4.2 | 0.11.1-6ubuntu4.3 |
| libmpv2 | 0.41.0-2ubuntu4 | 0.41.0-2ubuntu4 |
| libpam-gnome-keyring | 50.0-1 | 50.0-1 |
| network-manager | 1.54.3-2ubuntu3.1 | 1.54.3-2ubuntu3.2 |
| ntfs-3g | 1:2022.10.3-5ubuntu1.1 | 1:2022.10.3-5ubuntu1.1 |
| packagekit | 1.3.4-3ubuntu1.2 | 1.3.4-3ubuntu1.2 |
| pipewire | 1.6.2-1ubuntu1.2 | 1.6.2-1ubuntu1.3 |
| pipewire-bin | 1.6.2-1ubuntu1.2 | 1.6.2-1ubuntu1.3 |
| pipewire-pulse | 1.6.2-1ubuntu1.2 | 1.6.2-1ubuntu1.3 |
| polkitd | 127-2ubuntu1.1 | 127-2ubuntu1.1 |
| power-profiles-daemon | 0.30-2 | 0.30-2 |
| sound-theme-freedesktop | 0.8-7build1 | 0.8-7build1 |
| systemd-coredump |  | 259.9-0ubuntu0.1 |
| tzdata | 2026e-0ubuntu0.26.04.1 | 2026f-0ubuntu0.26.04.1 |
| udisks2 | 2.10.91-1ubuntu2.1 | 2.10.91-1ubuntu2.1 |
| upower | 1.91.1-1 | 1.91.1-1 |
| va-driver-all | va-driver |  | 2.23.0-1ubuntu1 |
| wireplumber | 0.5.13-1ubuntu1.1 | 0.5.13-1ubuntu1.1 |
| xdg-desktop-portal | 1.21.1+ds-1ubuntu3.1 | 1.21.1+ds-1ubuntu3.1 |
| xfsprogs | 6.18.0-3 | 6.18.0-3 |
| xwayland | 2:24.1.10-1 | 2:24.1.10-1 |

## Simulated install of runtime deps WITH Recommends (what the laptop would get)

Removals / replacements (must be empty):
```
(none)
```
New packages:
```
bsdextrautils eject fdisk libblkid1 libmount1 libsmartcols1 libuuid1 util-linux mount uuid-runtime libfdisk1 login bsdutils tzdata appmenu-gtk-module-common libappmenu-gtk3-parser0 appmenu-gtk3-module bluez bluez-obexd fonts-inter network-manager-l10n libbluetooth3 network-manager libnm0 gir1.2-nm-1.0 pipewire-pulse pipewire-alsa libspa-0.2-libcamera libspa-0.2-bluetooth gstreamer1.0-pipewire libpipewire-0.3-modules pipewire pipewire-bin libpipewire-0.3-0t64 libspa-0.2-modules libigdgmm12 intel-media-va-driver libjxl0.11 libjxl-gdk-pixbuf libpipewire-0.3-common pipewire-audio systemd-coredump i965-va-driver va-driver-all 
```

## Specific conflicts to check

- power-profiles-daemon: installed=0.30-2 candidate=0.30-2
- tuned: installed= candidate=2.25.1-1ubuntu1
- tuned-ppd: installed= candidate=2.25.1-1ubuntu1
- gdm3: installed=50.1-0ubuntu0.1 candidate=50.3-0ubuntu0.2
- xdg-desktop-portal: installed=1.21.1+ds-1ubuntu3.1 candidate=1.21.1+ds-1ubuntu3.1
- xdg-desktop-portal-gnome: installed=50.0-0ubuntu1 candidate=50.0-0ubuntu1
- xdg-desktop-portal-gtk: installed=1.15.3-2ubuntu1 candidate=1.15.3-2ubuntu1
- pipewire: installed=1.6.2-1ubuntu1.2 candidate=1.6.2-1ubuntu1.3
- wireplumber: installed=0.5.13-1ubuntu1.1 candidate=0.5.13-1ubuntu1.1
- packagekit: installed=1.3.4-3ubuntu1.2 candidate=1.3.4-3ubuntu1.2
- firefox-anduinos: installed=1:2.1.0+160.0.1~build1-1+resolute candidate=1:2.1.0+160.0.1~build1-1+resolute
- malcontent: installed=0.14.0-0ubuntu1.2 candidate=0.14.0-0ubuntu1.2
- gnome-console: installed= candidate=49.2-1
- gnome-terminal: installed= candidate=3.58.0-1ubuntu1
- ptyxis: installed=50.1-1ubuntu2 candidate=50.1-1ubuntu2
- plymouth-anduinos: installed=2.1.0+24.004.60+git20250831.4a3c171d-0ubuntu8-1+resolute-addon candidate=2.1.0+24.004.60+git20250831.4a3c171d-0ubuntu8-1+resolute-addon

Firefox policy files present:
```
ls: cannot access '/etc/firefox/policies/': No such file or directory
dpkg-query: no path found matching pattern /etc/firefox/policies/policies.json
```
x-terminal-emulator alternatives:
```
x-terminal-emulator - auto mode
  link best version is /usr/bin/ptyxis
  link currently points to /usr/bin/ptyxis
  link x-terminal-emulator is /usr/bin/x-terminal-emulator
  slave x-terminal-emulator.1.gz is /usr/share/man/man1/x-terminal-emulator.1.gz
/usr/bin/ptyxis - priority 40
  slave x-terminal-emulator.1.gz: /usr/share/man/man1/ptyxis.1.gz
```
Portals config:
```
gnome-portals.conf
portals
```
Wayland sessions:
```
gnome.desktop
```
