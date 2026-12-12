# YouTube AdFree (Cobalt)

An unchanged mirror of [YouTube Cobalt AdFree](https://github.com/RF1705/youtube-webos-cobalt-adfree)
v2.1.0: YouTube without ads, with SponsorBlock, built on Cobalt (the engine of the official app).

Until December 2026 this folder rebuilt the web-based [YouTube AdFree](https://github.com/webosbrew/youtube-webos)
0.5.3. On webOS 6 that one stops every video after a few seconds with a QR "Something went wrong"
screen (webosbrew/youtube-webos#464, #480); the Cobalt build plays.

Uninstall the official YouTube app before installing it (same app id `youtube.leanback.v4`).

Build and publish with `tools/release.sh youtube-adfree`. `tile.svg` is only used for the repository icon.
