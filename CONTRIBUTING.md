# Contributing

Thanks for helping. Bug reports, fixes and tests are all welcome.

## Reporting a bug

Please include:

- the AnduinOS version (`cat /etc/os-release`);
- the build ID (the date-stamp in the package versions or ISO name);
- what you did, what you expected and what happened;
- for a crash or a desktop that doesn't start: `journalctl -b --user` and `journalctl -b`
  from that boot.

## Where a fix belongs

- **A bug in Cutefish itself** (it would happen on any distribution): please send it
  to the Cutefish repository it belongs to first. We may carry it here as a patch in
  `patches/<component>/` until upstream has it, and we drop the patch once upstream
  includes it.
- **Something specific to AnduinOS** (GDM, packaging choices, the ISO): send it here.

## Sending a change

1. Keep each pull request to one topic.
2. Run the tests on your own machine before opening it, at least:

   ```sh
   tests/run.sh
   ```

   That's lint and unit tests, and needs only Docker. If you change packages, the
   login screen or the ISO, also run the package, GUI and ISO tests
   (see [tests/README.md](tests/README.md)).
3. Paste the summary lines of the test output into the pull request.
4. A change to a patch in `patches/` should say why it's needed and add a row to the
   patches table in `BUILD_LOG.md`.

There's no CI here: the tests need KVM and a GPU device, so they run on the
maintainers' machines before anything is merged or released.

## Style

- Shell scripts: `bash`, `set -euo pipefail`, and clean under shellcheck (the lint test
  checks this).
- Comments say why, not what.
- Keep a file's line endings as they are.

By contributing you agree that your contribution is licensed under GPL-3.0, like the
rest of the project.
