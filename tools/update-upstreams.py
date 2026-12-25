"""Updates the mirrored apps to their upstream's newest release that is at least a week old.

For each app below: reads the upstream's (non-pre-)releases on GitHub, takes the newest one whose IPK
was published at least --min-age days ago, and if it is newer than the version pinned in
apps/<app>/build.sh, downloads it, pins the new VERSION and SHA256 in build.sh and runs
tools/release.sh <app>. Newer releases that are still too young don't hold it back: an upstream that
releases more often than once a week would otherwise never be updated. The week leaves its author time
to pull a broken release. If an update fails, the app's folder and hbrepo/ are put back as they were.

Usage: python3 tools/update-upstreams.py [--min-age DAYS] [--dry-run] [app ...]
Prints one line per app; exits 1 if an update failed (the others still run).
Needs GITHUB_TOKEN (or GH_TOKEN) for the API rate limit; gh for the Chromium release asset.
"""
import argparse
import contextlib
import datetime
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent

UPSTREAMS = {
    'youtube-adfree': ('RF1705/youtube-webos-cobalt-adfree', r'youtube\.leanback\.v4_(.+)_arm\.ipk'),
    'chromium': ('sarahahzub/WebOS-Chromium', r'io\.github\.sarahahzub\.chromium_(.+)_arm\.ipk'),
    'tikwok-tv': ('EZQ-ER/TikWok-TV', r'TikWok_TV_(.+)\.ipk'),
}


def api(path):
    request = urllib.request.Request(f'https://api.github.com/{path}', headers={'Accept': 'application/vnd.github+json'})
    token = os.environ.get('GITHUB_TOKEN') or os.environ.get('GH_TOKEN')
    if token:
        request.add_header('Authorization', f'Bearer {token}')
    with urllib.request.urlopen(request, timeout=30) as response:
        return json.load(response)


def version_key(version):
    return tuple(int(part) for part in re.findall(r'\d+', version))


def pinned(build_sh, name):
    values = re.findall(rf'^{name}=(\S+)$', build_sh, re.M)
    if len(values) != 1:
        raise ValueError(f'expected one {name}= line in build.sh, found {len(values)}')
    return values[0]


def stable_releases(repo, pattern):
    """Returns the upstream's releases as (version, IPK url, publication time), newest version first."""
    releases = [r for r in api(f'repos/{repo}/releases?per_page=100') if not r['draft'] and not r['prerelease']]
    if not releases:
        raise ValueError(f'{repo} has no releases')
    latest = max(releases, key=lambda r: r['published_at'])
    found = []
    for release in releases:
        assets = [(a, re.fullmatch(pattern, a['name'])) for a in release['assets']]
        assets = [(a, m) for a, m in assets if m]
        if len(assets) != 1:
            if release is latest:  # the IPK was renamed: report it, or updates would stop silently
                raise ValueError(f'{repo} {release["tag_name"]}: expected one asset matching {pattern}, found {len(assets)}')
            continue
        asset, match = assets[0]
        # The asset's own date: TikWok replaces the IPK under a fixed "Stable" release.
        published = max(release['published_at'], asset['updated_at'])
        found.append((match.group(1), asset['browser_download_url'],
                      datetime.datetime.fromisoformat(published.replace('Z', '+00:00'))))
    return sorted(found, key=lambda r: version_key(r[0]), reverse=True)


def download(url):
    with urllib.request.urlopen(url, timeout=600) as response:
        return response.read()


@contextlib.contextmanager
def restored_on_failure(*folders):
    """Puts the folders back as they were if the block fails, so half an update is never committed."""
    with tempfile.TemporaryDirectory() as backup:
        copies = [(folder, Path(backup) / str(i)) for i, folder in enumerate(folders)]
        for folder, copy in copies:
            shutil.copytree(folder, copy, symlinks=True)
        try:
            yield
        except BaseException:
            for folder, copy in copies:
                shutil.rmtree(folder)
                shutil.copytree(copy, folder, symlinks=True)
            raise


def update(app, version, url, dry_run):
    build_path = ROOT / 'apps' / app / 'build.sh'
    build_sh = build_path.read_text()
    old = pinned(build_sh, 'VERSION')
    sha256 = hashlib.sha256(download(url)).hexdigest()
    if dry_run:
        return f'would update {old} -> {version} (sha256 {sha256[:12]})'
    with restored_on_failure(ROOT / 'apps' / app, ROOT / 'hbrepo'):
        release(app, old, version, sha256)
    return f'updated {old} -> {version}'


def release(app, old, version, sha256):
    build_path = ROOT / 'apps' / app / 'build.sh'
    build_sh = build_path.read_text()
    build_sh = re.sub(r'^VERSION=\S+$', f'VERSION={version}', build_sh, flags=re.M)
    build_sh = re.sub(r'^SHA256=\S+$', f'SHA256={sha256}', build_sh, flags=re.M)
    build_path.write_text(build_sh)

    meta_path = ROOT / 'apps' / app / 'hbrepo.json'
    meta = json.loads(meta_path.read_text())
    if 'ipkUrl' in meta:  # hosted as a release asset of this repository (over 100 MB)
        meta['ipkUrl'] = meta['ipkUrl'].replace(old, version)
        if old in meta['ipkUrl'] or version not in meta['ipkUrl']:
            raise ValueError(f'could not move ipkUrl from {old} to {version}: {meta["ipkUrl"]}')
        meta_path.write_text(json.dumps(meta, indent=2) + '\n')

    subprocess.run(['sh', str(ROOT / 'tools' / 'release.sh'), app], check=True)
    if 'ipkUrl' in meta:
        tag = meta['ipkUrl'].split('/releases/download/')[1].split('/')[0]
        ipks = sorted((ROOT / 'dist' / app).glob('*.ipk'))
        subprocess.run(['gh', 'release', 'create', tag, *map(str, ipks), '--title', f'{app} {version}',
                        '--notes', f'Unchanged mirror of https://github.com/{UPSTREAMS[app][0]}'], check=True, cwd=ROOT)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--min-age', type=float, default=7, help='days a release must be out (default 7)')
    parser.add_argument('--dry-run', action='store_true')
    parser.add_argument('apps', nargs='*', default=list(UPSTREAMS))
    args = parser.parse_args()

    now = datetime.datetime.now(datetime.timezone.utc)
    failed = False
    for app in args.apps:
        try:
            repo, pattern = UPSTREAMS[app]
            current = pinned((ROOT / 'apps' / app / 'build.sh').read_text(), 'VERSION')
            newer = [(version, url, (now - published).total_seconds() / 86400)
                     for version, url, published in stable_releases(repo, pattern)
                     if version_key(version) > version_key(current)]
            ready = [(version, url) for version, url, age in newer if age >= args.min_age]
            if ready:
                result = update(app, *ready[0], args.dry_run)
            elif newer:
                version, _, age = max(newer, key=lambda r: r[2])
                result = f'{version} is out, {age:.1f} of {args.min_age:g} days old: waiting'
            else:
                result = f'up to date ({current})'
        except Exception as error:  # one app failing must not stop the others
            failed = True
            result = f'FAILED: {error}'
        print(f'{app}: {result}', flush=True)
    sys.exit(1 if failed else 0)


if __name__ == '__main__':
    main()
