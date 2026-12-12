# Chromium Browser

Unchanged mirror of [Chromium Browser](https://github.com/sarahahzub/WebOS-Chromium) (BSD-3-Clause),
so it is installable from this repository. `build.sh` downloads the upstream release and checks its sha256.

The IPK is about 118 MB, over GitHub's 100 MB limit for files in git, so it is not in
`hbrepo/ipk/`. It is an asset of this repository's release `chromium-<version>`
(release assets may be up to 2 GB), and `ipkUrl` in `hbrepo.json` points at it.

To update:

1. Change `VERSION` and `SHA256` in `build.sh` and the version (twice) in `ipkUrl` in `hbrepo.json`.
2. `tools/release.sh chromium`
3. Upload the IPK as a release asset:

   ```sh
   gh release create chromium-<version> dist/chromium/*.ipk --title "Chromium Browser <version>" \
       --notes "Unchanged mirror of https://github.com/sarahahzub/WebOS-Chromium"
   ```

4. Commit and push.
