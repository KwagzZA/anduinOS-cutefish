# Installing Cutefish on an AnduinOS computer

About 15 minutes. You need the computer on Wi-Fi or a cable, and an
administrator account.

## Install

1. Log in to an administrator account (GNOME).
2. Download `anduish-cutefish-<build>-amd64.tar.gz` from the project's releases
   page and unpack it in `Downloads` (right-click → Extract, or
   `tar -xzf anduish-cutefish-*.tar.gz`).
3. Take a snapshot (restore point) if AnduinOS offers one. `install.sh` asks for it.
4. Open a terminal in the unpacked folder and run `bash install.sh`. It:
   - checks the files, and the signature if the release is signed. It then prints
     the signing key's fingerprint: it must match the one in the project's README;
   - updates AnduinOS;
   - checks that nothing would be removed;
   - installs Cutefish;
   - asks whether the Windows key should open Cutefish's app list, as in Windows
     and GNOME. Yes sets it for every account on the computer, and for accounts
     made later, except accounts that already chose otherwise.

   It stops without changing anything if a check fails.
5. Log out.

## First login with Cutefish

On the login screen, pick the account that will use Cutefish, then use the gear button in the corner
to choose **Cutefish (Wayland)**. Log in.

Check, in this order:

- [ ] The desktop appears: wallpaper, dock at the bottom, menu bar at the top.
- [ ] The touchpad works: moving, clicking, two-finger scroll. The keyboard
      works too.
- [ ] Wi-Fi: the menu bar shows it connected. A website opens.
- [ ] Sound: the volume keys change the level, and a video has sound.
- [ ] The brightness keys work.
- [ ] Apps open from the dock and launcher: Files, Terminal, Settings,
      Calculator, Text Editor.
- [ ] Firefox opens and plays a video.
- [ ] Close the lid for 10 seconds, then open it. The screen comes back,
      and so does Wi-Fi.
- [ ] Log out, log back in: the login screen remembers Cutefish.

## Updating a computer that already has Cutefish

For a computer where Cutefish was installed with `install.sh`, or that was
installed from the anduish ISO. About 10 minutes. Your files and settings
are kept.

1. Download the new `anduish-cutefish-<build>-amd64.tar.gz` (and its `.asc`
   file, to check it as the project's README describes) and unpack it in
   `Downloads`.
2. Go to the text console: press **Ctrl+Alt+F3** and log in with an
   administrator account. (Running it from a terminal in GNOME works too.
   Running it from inside Cutefish also works, but Cutefish keeps running the
   old version until you log out, and if anything goes wrong you're inside
   the desktop being replaced.)
3. Run the new release's installer:

   ```sh
   cd ~/Downloads/anduish-cutefish-<build>-amd64
   bash install.sh
   ```

   It makes the same checks as a first install, then upgrades the Cutefish
   packages in place. If it asks about the Windows key again, give the same
   answer as before: accounts that already chose keep their choice.
4. Restart: `sudo reboot`.
5. Check the new version is in use:

   ```sh
   dpkg -l cutefish-compositor | tail -1
   ```

   The version ends in the new release's revision (for example `-0anduin2`).

The login screen doesn't change during an update: a computer that used
AnduinOS's login screen keeps it, and one installed from the ISO keeps
Cutefish's.

**Going back to the previous release.** apt won't install an older version
over a newer one, so remove the new one first. In GNOME or the text console:
`bash uninstall.sh` from the new release's folder, then `bash install.sh` from
the previous release's folder.

## If something is wrong

- **Back to the normal desktop:** log out, choose **GNOME** with the gear
  button, log in. Nothing in GNOME was changed.
- **Black screen or a freeze at login:** press Ctrl+Alt+F3, log in as
  yourself, and run `sudo systemctl restart gdm`. Then choose GNOME.
- **Remove Cutefish:** in GNOME, run `bash uninstall.sh` from the same
  folder.
- Note what happened and, if you can, send a photo of the screen. Logs are
  in `journalctl --user -b` (run as that user, from GNOME's terminal after
  switching back).

## Parental controls

Cutefish doesn't have its own. Account-level controls (the "Parental
Controls" app, if AnduinOS has it, and a non-admin account) apply in
both desktops. For a child, make the account a **standard** user, not an
administrator: Settings → Users in GNOME.
