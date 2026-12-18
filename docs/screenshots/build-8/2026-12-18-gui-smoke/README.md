# build-8 GUI smoke test, 2026-12-18

- **Build:** build-8 (`20261218095044`, revision `0anduin2`), from commit `2ba3f20`; tests from `fed6b00`.
- **Where:** the shared build VM (16 cores, Ubuntu 26.04 host), in a throwaway AnduinOS 2.0.6 container, through `tests/gui.sh` / `scripts/gui-smoke.sh`.
- **How:** the Cutefish compositor and shell started on the VM's virtual display (`/dev/dri/card0`, bochs-drm, software rendering with llvmpipe). Each app is opened in turn and captured. No app crashed.

| File | What it shows |
|---|---|
| `00-desktop.png` | The desktop |
| `01`–`11` | Each Cutefish app after it opened |

## Known faults

- `00-desktop.png` shows only the wallpaper: the capture takes the wallpaper layer, not the dock or menu bar. The same was true for build-5 and build-7.
- Still pictures can't show the genie minimise effect or the dock window previews, the two features new in build-8. Check those on a real computer.
