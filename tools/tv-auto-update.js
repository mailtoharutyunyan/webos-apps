// Runs on a rooted TV: once a day installs newer versions of the apps in this repository,
// without asking. Put there and started at boot by tools/tv-auto-update.sh.
// The TV runs Node 8.
'use strict';

const childProcess = require('child_process');
const fs = require('fs');
const https = require('https');
const path = require('path');
const url = require('url');

const HOUR = 60 * 60 * 1000;
const config = {
  repository: 'https://mailtoharutyunyan.github.io/webos-apps/hbrepo/apps.json',
  apps: '/media/developer/apps/usr/palm/applications',
  state: '/var/lib/webosbrew/webos-apps-update.json',
  temp: '/tmp',
  installTimeout: 20 * 60 * 1000,
};

function log(text) {
  console.log(`${new Date().toISOString()} ${text}`);
}

function getJson(address) {
  return new Promise((resolve, reject) => {
    const options = Object.assign(url.parse(address), { timeout: 30000 });
    const request = https.get(options, (response) => {
      let body = '';
      response.setEncoding('utf8');
      response.on('data', (chunk) => { body += chunk; });
      response.on('error', reject);
      response.on('end', () => {
        if (response.statusCode !== 200) {
          reject(new Error(`${address} answered HTTP ${response.statusCode}`));
          return;
        }
        try {
          resolve(JSON.parse(body));
        } catch (error) {
          reject(new Error(`${address} is not JSON`));
        }
      });
    });
    request.on('timeout', () => request.abort());
    request.on('error', reject);
  });
}

// Calls a luna service and resolves with the first answer that `done` accepts.
function luna(uri, params, timeout, done) {
  return new Promise((resolve, reject) => {
    const child = childProcess.spawn('luna-send', ['-i', uri, JSON.stringify(params)], { stdio: ['ignore', 'pipe', 'ignore'] });
    let rest = '';
    const finish = (settle, value) => {
      clearTimeout(timer);
      child.kill();
      settle(value);
    };
    const timer = setTimeout(() => finish(reject, new Error(`${uri}: no answer in time`)), timeout);
    child.on('error', (error) => finish(reject, error));
    child.on('close', () => finish(reject, new Error(`${uri}: ended without a result`)));
    child.stdout.setEncoding('utf8');
    child.stdout.on('data', (chunk) => {
      const lines = (rest + chunk).split('\n');
      rest = lines.pop();
      lines.forEach((line) => {
        let answer;
        try { answer = JSON.parse(line); } catch (error) { return; }
        if (answer.returnValue === false) {
          finish(reject, new Error(answer.errorText || line));
        } else if (done(answer)) {
          finish(resolve, answer);
        }
      });
    });
  });
}

function foregroundApp() {
  return luna('luna://com.webos.applicationManager/getForegroundAppInfo', {}, 10000, () => true).then((answer) => answer.appId);
}

function downloads() {
  return fs.readdirSync(config.temp).filter((name) => /^\.hbchannel-incoming-\d+\.ipk$/.test(name));
}

// Homebrew Channel downloads the IPK, checks its sha256 and installs it.
async function install(manifest) {
  const before = downloads();
  try {
    await requestInstall(manifest);
  } finally {
    // It leaves the IPK in /tmp, which is the TV's memory: over 100 MB for Chromium.
    downloads().filter((name) => !before.includes(name)).forEach((name) => fs.unlinkSync(path.join(config.temp, name)));
  }
}

function requestInstall(manifest) {
  return luna('luna://org.webosbrew.hbchannel.service/install',
    { id: manifest.id, ipkUrl: manifest.ipkUrl, ipkHash: manifest.ipkHash.sha256, subscribe: true },
    config.installTimeout, (answer) => answer.finished);
}

function installedVersion(id) {
  try {
    return JSON.parse(fs.readFileSync(path.join(config.apps, id, 'appinfo.json'), 'utf8')).version;
  } catch (error) {
    return null;
  }
}

function isNewer(version, installed) {
  const a = version.split(/\D+/).map(Number);
  const b = installed.split(/\D+/).map(Number);
  for (let i = 0; i < Math.max(a.length, b.length); i += 1) {
    if ((a[i] || 0) !== (b[i] || 0)) return (a[i] || 0) > (b[i] || 0);
  }
  return false;
}

// Returns true when the check is complete, false when it has to be repeated in an hour.
async function check() {
  const packages = (await getJson(config.repository)).packages;
  let complete = true;
  let newer = 0;
  for (const manifest of packages.map((item) => item.manifest)) {
    const installed = installedVersion(manifest.id);
    if (!installed || !isNewer(manifest.version, installed)) continue;
    newer += 1;
    const change = `${manifest.id} ${installed} -> ${manifest.version}`;
    try {
      // Installing closes the app, so never do it to the one being watched.
      if (await foregroundApp() === manifest.id) {
        log(`${change}: in use, later`);
        complete = false;
        continue;
      }
      await install(manifest);
      const now = installedVersion(manifest.id);
      if (now !== manifest.version) throw new Error(`the TV still has ${now}`);
      log(`${change}: updated`);
    } catch (error) { // tried again tomorrow; the other apps still update
      log(`${change}: FAILED: ${error.message}`);
    }
  }
  if (!newer) log('all apps are up to date');
  return complete;
}

function lastCheck() {
  try {
    return JSON.parse(fs.readFileSync(config.state, 'utf8')).lastCheck;
  } catch (error) {
    return 0;
  }
}

async function tick() {
  // abs(): the clock may be wrong right after the TV starts.
  if (Math.abs(Date.now() - lastCheck()) < 24 * HOUR) return;
  try {
    if (await check()) fs.writeFileSync(config.state, JSON.stringify({ lastCheck: Date.now() }));
  } catch (error) {
    log(`check failed, again in an hour: ${error.message}`);
  }
}

async function main() {
  if (process.argv[2] === '--now') {
    await check();
    return;
  }
  log('started');
  for (;;) {
    await new Promise((resolve) => setTimeout(resolve, 5 * 60 * 1000)); // let the TV start and find the network
    await tick();
    await new Promise((resolve) => setTimeout(resolve, 55 * 60 * 1000));
  }
}

if (require.main === module) {
  main().catch((error) => {
    log(`FAILED: ${error.message}`);
    process.exit(1);
  });
} else {
  module.exports = { config, check, tick, isNewer, lastCheck };
}
