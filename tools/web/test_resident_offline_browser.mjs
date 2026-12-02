#!/usr/bin/env node
// Synthetic helper controls only. No Godot or native World is loaded.
import {chromium, firefox} from 'playwright';
import {createServer} from 'node:http';
import {createHash} from 'node:crypto';
import {mkdirSync, readFileSync, writeFileSync, existsSync} from 'node:fs';
import {join, resolve} from 'node:path';
import {releaseIdentityDigest, withResidentOffline, readBrowserReleaseIdentity,
  probeResidentOfflineHttp, isExpectedResidentOfflineConsole} from './resident_offline_scenario.mjs';

const args = new Map();
for (let i=2; i<process.argv.length; i+=2) args.set(process.argv[i], process.argv[i+1]);
const browserName = args.get('--browser') || 'chromium';
if (!['chromium', 'firefox'].includes(browserName) || !args.has('--output'))
  throw new Error('Use --browser chromium|firefox --output NEW_DIRECTORY');
const output = resolve(args.get('--output'));
if (existsSync(join(output, 'report.json'))) throw new Error('Refusing to overwrite an offline-helper report.');
mkdirSync(output, {recursive: true});
const sha256 = bytes => createHash('sha256').update(bytes).digest('hex');
const hashes = () => Object.fromEntries(['resident_offline_scenario.mjs', 'test_resident_offline_browser.mjs']
  .map(name => [name, sha256(readFileSync(new URL(name, import.meta.url)))]));
const report = {schema: 'cybersand-resident-offline-helper-browser-v1', status: 'running', browser: browserName,
  source_hashes: hashes(), host: {platform: process.platform, arch: process.arch, node: process.version},
  scope: 'Owned loopback HTML/JSON/Blob fixture. Browser offline emulation, failure cleanup and exact identity helper controls only. No CyberSand/Godot/native execution, cold offline, PWA or OS-disconnection evidence.',
  context_options: {serviceWorkers: 'block', acceptDownloads: true}, checks: [], console: [], page_errors: [],
  resident_offline: {network_restoration: {}}};
const save = () => writeFileSync(join(output, 'report.json'), JSON.stringify(report, null, 2)+'\n');
const check = (name, ok, detail = {}) => {
  report.checks.push({name, ok: !!ok, ...detail}); save();
  if (!ok) throw new Error(name);
};
const originalIdentity = {source_commit: 'a'.repeat(40), source_identity_kind: 'synthetic-fixture',
  profile: 'compat', specimen: 'resident helper only', nested: {ordered: ['first', 'second']}};
let servedIdentity = originalIdentity;
const serverRequests = [];
const html = `<!doctype html><html lang="en"><title>Resident session helper fixture</title>
<h1>Helper fixture · no native application</h1><button id="increment">Edit resident value</button>
<output id="value">0</output><button id="download">Download fixture bytes</button><script>
window.fixtureCount=0;document.querySelector('#increment').onclick=()=>{
 document.querySelector('#value').textContent=++window.fixtureCount;};
document.querySelector('#download').onclick=()=>{
 const blob=new Blob([JSON.stringify({schema:'owned-resident-fixture',count:window.fixtureCount})],{type:'application/json'});
 const url=URL.createObjectURL(blob),a=document.createElement('a');a.href=url;a.download='resident-fixture.json';a.click();
 setTimeout(()=>URL.revokeObjectURL(url),1000);};</script></html>`;
const server = createServer((request, response) => {
  serverRequests.push(request.url);
  const url = new URL(request.url, 'http://localhost');
  const headers = {'Cache-Control': 'no-store'};
  if (url.pathname === '/build-info.json') {
    response.writeHead(200, {...headers, 'Content-Type': 'application/json'}).end(JSON.stringify(servedIdentity));
  } else if (url.pathname === '/') {
    response.writeHead(200, {...headers, 'Content-Type': 'text/html; charset=utf-8'}).end(html);
  } else if (url.pathname === '/favicon.ico') response.writeHead(204, headers).end();
  else response.writeHead(404, headers).end();
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
const origin = `http://127.0.0.1:${server.address().port}`, identityURL = origin+'/build-info.json';
let browser, context, page, phase = 'precondition';
try {
  browser = await ({chromium, firefox}[browserName]).launch({headless: true});
  report.browser_version = browser.version();
  context = await browser.newContext(report.context_options);
  page = await context.newPage();
  page.on('console', message => report.console.push({type: message.type(), text: message.text(),
    location: message.location(), phase}));
  page.on('pageerror', error => report.page_errors.push(String(error)));
  await page.goto(origin+'/', {waitUntil: 'load'});
  const before = await readBrowserReleaseIdentity(page, identityURL, 5000);
  check('online-original-identity-readback', before.sha256 === releaseIdentityDigest(originalIdentity));
  const onlineProbe = await probeResidentOfflineHttp(page, identityURL, 5000);
  report.online_control = onlineProbe;
  check('online-request-cannot-count-as-offline-proof', !onlineProbe.rejected && !onlineProbe.request_failed &&
    onlineProbe.online && onlineProbe.status === 200);
  const originalURL = page.url();
  await withResidentOffline(context, report.resident_offline.network_restoration, async () => {
    phase = 'resident-offline-http-control';
    await page.waitForFunction(() => navigator.onLine === false);
    const probe = await probeResidentOfflineHttp(page, identityURL, 5000);
    report.resident_offline.http_probe = probe;
    check('offline-fresh-http-rejects-with-observed-request-failure', probe.rejected && probe.request_failed &&
      probe.error_name === 'TypeError' && !probe.online && !probe.timed_out, probe);
    const requested = new URL(probe.url);
    check('offline-probe-never-reaches-owned-server', !serverRequests.includes(requested.pathname+requested.search));
    phase = 'resident-offline-fixture-interaction';
    await page.locator('#increment').click();
    check('resident-fixture-interaction-continues', await page.locator('#value').textContent() === '1');
    const [download] = await Promise.all([page.waitForEvent('download'), page.locator('#download').click()]);
    await download.saveAs(join(output, 'resident-fixture.json'));
    const bytes = readFileSync(join(output, 'resident-fixture.json'));
    report.fixture_download = {bytes: bytes.length, sha256: sha256(bytes), native_artifact: false};
    check('resident-fixture-blob-download-completes', await download.failure() === null &&
      bytes.toString() === JSON.stringify({schema: 'owned-resident-fixture', count: 1}));
  });
  phase = 'online-identity-recovery';
  await page.waitForFunction(() => navigator.onLine === true);
  const after = await readBrowserReleaseIdentity(page, identityURL, 5000);
  check('online-restoration-fetches-the-identical-release', report.resident_offline.network_restoration.online_restored &&
    before.sha256 === after.sha256 && before.response_sha256 === after.response_sha256);
  check('resident-session-was-not-reloaded', page.url() === originalURL &&
    await page.evaluate(() => window.fixtureCount) === 1);
  servedIdentity = {...originalIdentity, source_commit: 'b'.repeat(40)};
  const changed = await readBrowserReleaseIdentity(page, identityURL, 5000);
  check('changed-served-release-fails-full-identity-comparison', changed.sha256 !== before.sha256);
  servedIdentity = originalIdentity;
  const failedOperation = {};
  let propagated = false;
  try {
    await withResidentOffline(context, failedOperation, async () => {
      await page.waitForFunction(() => navigator.onLine === false);
      throw new Error('owned fixture operation failure');
    });
  } catch (error) { propagated = error.message === 'owned fixture operation failure'; }
  report.failed_operation_cleanup = failedOperation;
  const afterFailure = await readBrowserReleaseIdentity(page, identityURL, 5000);
  check('operation-failure-restores-online-before-propagating', propagated && failedOperation.online_restored &&
    await page.evaluate(() => navigator.onLine) && afterFailure.sha256 === before.sha256);
  report.expected_probe_console = report.console.filter(item => isExpectedResidentOfflineConsole(item, report));
  const otherErrors = report.console.filter(item => item.type === 'error' && !isExpectedResidentOfflineConsole(item, report));
  check('only-exact-proven-offline-probe-resource-errors-are-classified', otherErrors.length === 0,
    {expected_count: report.expected_probe_console.length, other_errors: otherErrors});
  check('no-unhandled-page-errors', report.page_errors.length === 0);
  report.source_hashes_after = hashes();
  check('helper-and-fixture-source-bytes-unchanged', JSON.stringify(report.source_hashes) === JSON.stringify(report.source_hashes_after));
  report.status = 'passed';
} catch (error) {
  report.status = 'failed'; report.failure = String(error.stack || error);
} finally {
  if (context) { try { await context.setOffline(false); } catch {} await context.close(); }
  if (browser) await browser.close();
  await new Promise(resolve => server.close(resolve));
  report.server_requests = serverRequests;
  save();
}
console.log(JSON.stringify({status: report.status, browser: browserName,
  passed: report.checks.filter(item => item.ok).length, total: report.checks.length,
  report: join(output, 'report.json'), failure: report.failure || null}, null, 2));
if (report.status !== 'passed') process.exitCode = 1;
