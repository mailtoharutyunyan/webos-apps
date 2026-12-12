# TikWok TV

[TikWok TV](https://github.com/EZQ-ER/TikWok-TV) (MIT) with one change: **Armenia** is added to
the For You regions and is the default. Upstream's default, "Auto (all countries)", picks a random
country for every batch of videos, and its list has no Armenia. A region saved by an earlier
install is reset to Armenia once. The region can still be changed in **More → For You region**.

`build.sh` downloads the upstream release, checks its sha256 and patches `app.js`.

To update: change `VERSION` and `SHA256` in `build.sh`, then `tools/release.sh tikwok-tv`.
