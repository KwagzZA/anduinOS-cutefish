# Cutefish for AnduinOS

The [Cutefish](https://github.com/cutefishos) desktop built as Debian packages for
[AnduinOS](https://www.anduinos.com/) 2.0 (Ubuntu 26.04), plus a remastered AnduinOS
ISO that starts in Cutefish. AnduinOS's own GNOME desktop stays installed: you pick
GNOME or Cutefish at the login screen.

The project is called **anduish** in its scripts and file names (AnduinOS + Cutefish).

> This is an unofficial community project. It isn't affiliated with or endorsed by
> AnduinOS or Cutefish.

## What's here

| Path | What it is |
|---|---|
| `build.sh`, `sources.lock` | Builds every Cutefish component as a `.deb` from the exact upstream commits in `sources.lock`, inside a throwaway AnduinOS container. |
| `patches/` | Our changes to upstream, applied with `git am` during the build. Each is explained in `BUILD_LOG.md`. Fixes that aren't specific to AnduinOS are offered to Cutefish upstream. |
| `scripts/make-iso.sh`, `iso/overlay/` | Remasters the official AnduinOS ISO with the packages, Cutefish's login screen and Cutefish as the default session. AnduinOS's kernel, boot loader and installer are kept as shipped. |
| `laptop/` | Scripts to install Cutefish on an AnduinOS computer that's already set up, remove it again, and switch the login screen between GDM and Cutefish's. |
| `tests/` | The test suite every build has to pass: see [tests/README.md](tests/README.md). |
| `BUILD_LOG.md` | Every build and ISO, what changed and what was tested. |

## Installing on AnduinOS 2.0

1. Get the packages: build them (below) or download a release.
2. Put them in one folder with `laptop/install.sh`, `laptop/uninstall.sh` and the
   build's `SHA256SUMS`.
3. Run `bash install.sh` in that folder. It checks the files, updates AnduinOS, stops
   if installing would remove anything, then installs Cutefish.
4. Log out, choose **Cutefish (Wayland)** at the login screen, and log in.

`bash uninstall.sh` removes Cutefish again. [laptop/CHECKLIST.md](laptop/CHECKLIST.md)
walks through all of it.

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
