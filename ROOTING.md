# Rooting an LG webOS TV

How this repository's TV (LG OLED55C1RLA, webOS 6.5.3, firmware 03.53.45) was rooted on
2026-12-12, written so it can be done again from scratch, for example after a firmware update
took root away.

Root gives: no Developer Mode time limit, and apps that need root (Home Chooser, Home+, Aerial screensaver,
Life's Good Without Spying, LG Input Hook, WireGuard, HyperHDR).

Everything below runs from a Mac or Linux computer on the same network as the TV, with
`git`, `python3` (3.8+) and `ssh`.

## 0. Check the firmware first

Open [CanI.RootMy.TV](https://cani.rootmy.tv/) and enter the TV's firmware version
(Settings → General → About This TV). Rooting below uses **SlopBro**; it must be listed as
working for that version. On 2026-12-12 SlopBro and ManifestBro both worked on 03.53.45; the
older exploits (RootMyTV, crashd, DejaVuln, faultmanager) are patched there.

Then turn off **Automatically update software** in the same About screen. An update can close
the hole before you root, or take root away later.

## 1. Root

```sh
tools/root-tv.sh <TV_IP> 6          # 6 = webOS major version (webOS 6.x)
```

The script downloads [SlopBro](https://github.com/throwaway96/slopbro) at the tested commit and
runs it. Accept the **pairing prompt** on the TV. Developer Mode is not needed for this.

On the TV, SlopBro's messages appear and end with *Rooting complete*. It installs
**Homebrew Channel** with root.

## 2. Before rebooting

- If the LG **Developer Mode** app is installed: **uninstall it now** (Home → hold OK on its
  tile → Remove). It conflicts with root. Never install it again while rooted.
- **Never uninstall Homebrew Channel.** Root lives in its startup script. If it was removed,
  run `tools/root-tv.sh` again before rebooting.
- When the SlopBro message offers **Reboot now**, the Dev Mode app is gone: press it.

## 3. Lock it down

Right after the reboot the TV has a **root telnet without a password** on port 23 and a
default root password (`alpine`) for SSH. Close that at once:

```sh
tools/secure-tv.sh <TV_IP>          # uses ~/.ssh/id_ed25519.pub; pass another .pub as 2nd argument
```

It puts your SSH key on the TV, turns on SSH (key only), turns telnet off and blocks LG's
firmware update servers. From then on:

```sh
ssh root@<TV_IP>
```

The flags it sets live in `/var/luna/preferences/`: `webosbrew_sshd_enabled`,
`webosbrew_telnet_disabled`, `webosbrew_block_updates`.

## 4. Install apps

Over root SSH:

```sh
tools/tv-install.sh <TV_IP> path/to/app.ipk
```

or from Homebrew Channel on the TV (this repository is added as in [README](README.md)).

### Automatic updates

Homebrew Channel never updates apps by itself. This makes the TV do it, without asking:

```sh
tools/tv-auto-update.sh <TV_IP>             # turn on; run it again after changing the script
tools/tv-auto-update.sh <TV_IP> --log       # what was updated and what failed
tools/tv-auto-update.sh <TV_IP> --remove    # turn off
```

Once a day the TV reads this repository's `hbrepo/apps.json` and installs newer versions of the apps it
already has, through Homebrew Channel's own service, which checks the sha256. The app on the screen is
left alone and tried again an hour later. Apps from other repositories (Home+ and the rest) are not touched.

An update needs free space for the new version (Chromium: about 270 MB), and there is no way back to an
older version except turning this off and installing the old IPK with `tools/tv-install.sh`.

### Launcher: Home+ + Home Chooser + LG Input Hook

[Home+](https://github.com/pbalazaar/home-plus) is a tvOS-style home screen (Top Shelf, Control
Center, Recents). It has a report of running on an LG C1 with webOS 6.5.3. It is used with
[Home Chooser](https://github.com/webosbrew/home-chooser), which gives it the Home button, and
[LG Input Hook](https://github.com/Simon34545/lginputhook), which gives it the Settings and Input
buttons (webOS 6 to 9 need it for those two).

```sh
curl -LO https://github.com/webosbrew/home-chooser/releases/download/v0.3.0/org.webosbrew.homechooser_0.3.0_arm.ipk
curl -LO https://github.com/pbalazaar/home-plus/releases/download/v0.28.0/com.github.pbalazaar.homeplus_0.28.0_all.ipk
curl -LO https://github.com/Simon34545/lginputhook/releases/download/v1.5.1/org.webosbrew.inputhook_1.5.1_all.ipk
shasum -a 256 -c - <<'EOF'
638a5cb2b72e7c148c87928e56696f13d86f81156fdb54dd846edfd0acb02a58  org.webosbrew.homechooser_0.3.0_arm.ipk
8b6e444efa70d9e109e4190a050d5b485700cb4e181e697f39eaf35df1ec2380  com.github.pbalazaar.homeplus_0.28.0_all.ipk
604d556a932ec60cee1f041b144aa03d3b49043212568d4cc5bd5854c7ac88ec  org.webosbrew.inputhook_1.5.1_all.ipk
EOF
for f in org.webosbrew.homechooser_0.3.0_arm.ipk com.github.pbalazaar.homeplus_0.28.0_all.ipk org.webosbrew.inputhook_1.5.1_all.ipk; do
    tools/tv-install.sh <TV_IP> "$f"
done
```

On the TV: open **LG Input Hook** once (it sets itself up), open **Home+** and go through its welcome,
then open **Home Chooser** and choose **Home+**. In Home+: **Settings → Remote → Settings Button** and
**Input Button** → Control Center.

The same settings over SSH, through Home+'s local API (token in its app folder):

```sh
T=$(cat /media/developer/apps/usr/palm/applications/com.github.pbalazaar.homeplus/api-token)
api() { curl -s -H "x-homeplus-token: $T" -H 'Content-Type: application/json' -d "$2" "http://127.0.0.1:47823/api/$1"; }
api home  '{"settingsKey":true,"inputKey":true}'
api prefs '{"clock24":true,"iconLook":"default","topShelfDetails":"full"}'
api layout '{"order":["youtube.leanback.v4","com.tikwok.tv.ezq"],"hidden":["com.webos.app.sportsteamsettings"]}'
```

Big posters in the Top Shelf need a free [TMDB](https://www.themoviedb.org/settings/api) key:
`luna-send -n 1 luna://com.github.pbalazaar.homeplus.service/tmdbSetup '{"key":"…"}'`.

Back to LG's own Home: open Home Chooser and choose *LG Home (Fullscreen)*.

### Other apps on this TV

Installed 2026-12-12, each checked against the SHA-256 in its manifest:

| App | Why | Source |
|---|---|---|
| YouTube Cobalt AdFree 2.1.0 | YouTube without ads; the web AdFree fails on webOS 6 | this repository (`apps/youtube-adfree`) |
| Life's Good Without Spying 0.12.3 | stops LG ads, ACR, telemetry and voice capture | Homebrew Channel |
| Aerial webOS screensaver 1.0.3 | Apple TV aerial videos as the screensaver | Homebrew Channel |
| LG App Update Blocker 1.0.0 | installed, not armed (see below) | Homebrew Channel |

Uninstall the official YouTube app before installing YouTube (same app id):

```sh
ssh root@<TV_IP> "luna-send -n 1 luna://com.webos.appInstallService/remove '{\"id\":\"youtube.leanback.v4\"}'"
```

Life's Good Without Spying, set up without the remote (ads, ACR, telemetry and LG dashboard
blocked; SDP left open, because the LG Content Store needs it):

```sh
ssh root@<TV_IP> 'C=/media/developer/apps/usr/palm/applications/ooo.lew.lifesgoodwithoutspying/init/nospy-ctl.sh
for k in domains.acr domains.smartad domains.telemetry domains.dashboard; do sh $C set $k on; done
sh $C set domains.sdp off; sh $C enable'
```

It keeps the update-blocking lines Homebrew Channel puts in `/etc/hosts`. The remote's voice
button stops working while `voice.stop` is on.

Aerial screensaver (4K Dolby Vision source), the same as its **Enable** button:

```sh
ssh root@<TV_IP> 'A=/media/developer/apps/usr/palm/applications/org.rchalaaa.webos.custom-screensaver/assets
sed -i "s/\"sourceType\": *\"[^\"]*\"/\"sourceType\": \"url-4K-HDR\"/; s/\"sourceTypeIndex\": *[0-9]*/\"sourceTypeIndex\": 4/" $A/settings.json
sh $A/apply.sh && printf "%s\n" "#!/bin/sh" "sh $A/apply.sh" > /var/lib/webosbrew/init.d/50-custom-screensaver-aerial
chmod +x /var/lib/webosbrew/init.d/50-custom-screensaver-aerial'
```

LG App Update Blocker's **Add update domains** blocks every `*.lgtvsdp.com` host, which also
breaks the LG Content Store, so it is not used. When an app says it must be updated to start,
clear LG's list of forced updates and restart the TV instead:

```sh
ssh root@<TV_IP> "luna-send -n 1 luna://org.webosbrew.appupdateblocker.service/clearUpdateInfo '{}'; reboot"
```

### Picture

Filmmaker Mode for SDR and Cinema Home for Dolby Vision, for the apps and HDMI 1 to 4:

```sh
ssh root@<TV_IP> 'for i in default hdmi1 hdmi2 hdmi3 hdmi4; do
  for p in sdr:filmMaker dolbyHdr:dolbyHdrCinemaBright; do
    luna-send -n 1 luna://com.webos.settingsservice/setSystemSettings "{\"category\":\"picture\",\"dimension\":{\"input\":\"$i\",\"_3dStatus\":\"2d\",\"dynamicRange\":\"${p%%:*}\"},\"settings\":{\"pictureMode\":\"${p#*:}\"}}"
  done
done'
```

The HDR10 mode can't be set this way while no HDR video plays (`No matched extended item`):
start an HDR video and pick **Cinema Home** with the remote.

### Homebrew Channel repositories

Removing or reinstalling Homebrew Channel (rooting does that) empties its list of repositories.
Each of these opens the **Add repository** dialog with the address filled in:

```sh
for url in https://mailtoharutyunyan.github.io/webos-apps/hbrepo/apps.json; do
  ssh root@<TV_IP> "luna-send -n 1 luna://com.webos.applicationManager/launch '{\"id\":\"org.webosbrew.hbchannel\",\"params\":{\"launchMode\":\"addRepository\",\"url\":\"$url\"}}'"
done
```

Homebrew Channel loads the app list when it starts: close and open it after adding.

## If root is lost

- After a firmware update: check [CanI.RootMy.TV](https://cani.rootmy.tv/) for the new version
  and start again at step 1 with whatever exploit is listed as working. The apps in
  `/media/developer/apps` usually survive; reinstall what is missing with step 4.
- If Homebrew Channel was uninstalled: step 1 again, then the reboot.

## Never

- Overwrite system partitions (kernel, rootfs, tvservice): the TV is bricked. See
  [rootmy.tv/warning](https://rootmy.tv/warning).
- Turn telnet back on, or leave the default password in place.
