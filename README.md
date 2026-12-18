# Cutefish for AnduinOS

The [Cutefish](https://github.com/cutefishos) desktop built as Debian packages for
[AnduinOS](https://www.anduinos.com/) 2.0 (Ubuntu 26.04), plus a remastered AnduinOS
ISO that starts in Cutefish. AnduinOS's own GNOME desktop stays installed: you pick
GNOME or Cutefish at the login screen.

The project is called **anduish** in its scripts and file names (AnduinOS + Cutefish).

> This is an unofficial community project. It isn't affiliated with or endorsed by
> AnduinOS or Cutefish.

## Help wanted

This is an early project, and you can help even if you don't write code.

- **Testers.** It has been tested in virtual machines and on one laptop. If you run
  AnduinOS 2.0, install the [latest release](https://github.com/KwagzZA/anduinOS-cutefish/releases)
  and send a **test report** (Issues → New issue → Test report). Reports from different
  laptops, graphics cards and touchpads are the most useful, including "everything works".
- **Feedback.** Something in Cutefish that feels broken, confusing or missing next to GNOME?
  Open a bug report.
- **Contributors.** Scripts, tests, packaging and Cutefish fixes are welcome: see
  [CONTRIBUTING.md](CONTRIBUTING.md).

## What's here

| Path | What it is |
|---|---|
| `build.sh`, `sources.lock` | Builds every Cutefish component as a `.deb` from the exact upstream commits in `sources.lock`, inside a throwaway AnduinOS container. |
| `patches/` | Our changes to upstream, applied with `git am` during the build. Each is explained in `BUILD_LOG.md`. Fixes that aren't specific to AnduinOS are offered to Cutefish upstream. |
| `scripts/make-iso.sh`, `iso/overlay/` | Remasters the official AnduinOS ISO with the packages, Cutefish's login screen and Cutefish as the default session. AnduinOS's kernel, boot loader and installer are kept as shipped. |
| `install/` | What users download, next to the packages: scripts to install Cutefish on an AnduinOS computer that's already set up, remove it again, and switch the login screen between GDM and Cutefish's. |
| `tests/` | The test suite every build has to pass: see [tests/README.md](tests/README.md). |
| `BUILD_LOG.md` | Every build and ISO, what changed and what was tested. |

## Installing on AnduinOS 2.0

1. Download `anduish-cutefish-<build>-amd64.tar.gz` from the releases page and
   unpack it.
2. In the unpacked folder, run `bash install.sh`. It checks the files, updates
   AnduinOS, stops if installing would remove anything, installs Cutefish, and
   offers to make the Windows key open Cutefish's app list.
3. Log out, choose **Cutefish (Wayland)** at the login screen, and log in.

`bash uninstall.sh` removes Cutefish again. [install/INSTALL.md](install/INSTALL.md)
walks through all of it.

**Updating.** On a computer that already has Cutefish (from `install.sh` or the
ISO), run the new release's `bash install.sh` the same way, preferably from the
text console (Ctrl+Alt+F3), then restart. It upgrades the packages in place
and keeps your files and settings. See
[Updating](install/INSTALL.md#updating-a-computer-that-already-has-cutefish).

### Checking a download is genuine

Releases are signed with this project's key. Its fingerprint is:

```
4365 904A 0DA6 F75A 4F3E  C4D1 C7D3 1958 15E1 325B
```

`install.sh` checks the signature and prints the fingerprint: it must match the one
above. The public key is [keys/anduish.gpg](keys/anduish.gpg). To check the download
itself before unpacking it (with its `.asc` file from the release page):

```sh
gpg --import anduish-release-key.asc          # or keys/anduish.gpg from this repo
gpg --fingerprint 4365904A0DA6F75A4F3EC4D1C7D3195815E1325B
gpg --verify anduish-cutefish-<build>-amd64.tar.gz.asc anduish-cutefish-<build>-amd64.tar.gz
```

"Good signature" with the fingerprint above means the file is the one this project
published.

To make the download from your own build: `scripts/make-release.sh <build-dir> <out-dir>`
(add `--sign <key-id>` to sign it).

## Building

You need a Linux machine with Docker: about 16 cores and 32 GB of memory are
comfortable. Run as root:

```sh
./build.sh                         # packages -> $WORK/out/<build-id>/
tests/run.sh --debs $WORK/out/<build-id>
./scripts/make-iso.sh <build-id>   # optional: the ISO
```

`WORK` defaults to `/srv/anduish-cutefish`. The first run builds an AnduinOS container
image from the official ISO (downloaded and checksum-verified).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

GPL-3.0, the same as Cutefish: see [LICENSE](LICENSE). Cutefish and AnduinOS belong to
their respective authors.
