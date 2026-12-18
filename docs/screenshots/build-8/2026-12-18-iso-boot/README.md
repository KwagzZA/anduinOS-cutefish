# iso-5 boot test, 2026-12-18

- **ISO:** `anduish-2.0.6-cutefish-20261218095044-amd64.iso` (build-8 packages, overlay from `1efbdaa`), sha256 `c1dedfefbae2d0dca0b64bb409307f708e82b763b5691e206db549c73a437c1b`.
- **Where:** the shared build VM, with `tests/iso.sh` (QEMU/KVM, OVMF UEFI, standard VGA, an empty 25 GB disk). A screenshot every 30 s.
- **Result:** 15 of 15 checks passed (results `20261218-113202`).

| Folder | What it shows |
|---|---|
| `live/` | Live boot: media check (`boot-*`), automatic login into Cutefish with the installer open (`t-*`), the Windows key opening the app list (`key-01-meta_l.png`) and Esc closing it (`key-02-esc.png`) |
| `login/` | Boot with automatic login switched off: Cutefish's login screen, nobody logged in |

## Known faults

- Not covered: installing to the disk and booting the installed system.
- The test VM has no real graphics card, so everything is drawn in software; animations such as genie can't be judged from these pictures.
