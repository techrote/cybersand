#!/usr/bin/env node
// Fast DOM regression before a full Godot browser campaign. The native/runtime
// fixture is deliberately synthetic; its receipts never claim World execution.
import {chromium, firefox} from 'playwright';
import {readFileSync, writeFileSync, mkdirSync, mkdtempSync, rmSync} from 'node:fs';
import {createServer} from 'node:http';
import {tmpdir} from 'node:os';
import {join, resolve} from 'node:path';
import {createHash} from 'node:crypto';
import {performance} from 'node:perf_hooks';

const args = new Map();
for (let i = 2; i < process.argv.length; i += 2) args.set(process.argv[i], process.argv[i + 1]);
const browserName = args.get('--browser') || 'chromium';
if (!['chromium', 'firefox'].includes(browserName)) throw new Error('Expected --browser chromium or firefox');
const preserve = args.has('--output');
const output = preserve ? resolve(args.get('--output')) : mkdtempSync(join(tmpdir(), 'cybersand-shell-dom-'));
mkdirSync(output, {recursive: true});
const started = performance.now();
const sha = bytes => createHash('sha256').update(bytes).digest('hex');
const script = readFileSync(new URL('browser_shell.mjs', import.meta.url));
const style = readFileSync(new URL('browser_shell.css', import.meta.url));
const identity = {schema: 'cybersand-web-browser-identity-v1', profile: 'compat',
  source_commit: 'a'.repeat(40), source_tree: 'b'.repeat(40), source_dirty: false,
  application_inputs_sha256: 'c'.repeat(64), native_sha256: 'd'.repeat(64), godot: 'synthetic-dom-fixture'};
const html = `<!doctype html><html><head><meta name="viewport" content="width=device-width, initial-scale=1">
<title>CyberSand browser controls — synthetic DOM fixture</title>
<link rel="stylesheet" href="cybersand-browser.css">
<style>html,body{margin:0;height:100%;background:#08151a}canvas{display:block;width:100vw;height:100vh}</style>
</head><body><canvas id="canvas" width="1280" height="800" tabindex="0"></canvas>
<script>
window.CyberSandBrowserIdentity = Object.freeze(${JSON.stringify(identity)});
const caps = {secure_context:true,indexed_db:true,web_locks:true,storage:{available:true,persisted:false}};
window.CyberSandPlatform = {capabilities:()=>JSON.stringify(caps),refreshStorage:async(request)=>{
  window.protectionRequests=(window.protectionRequests||0)+Number(request);
  await new Promise(resolve=>setTimeout(resolve,30)); caps.storage.persisted=true;
}};
window.cybersand = {uptime_ms:12500,process_frames:30,fps:3,main_paused:true,extent:[512,512],capabilities:caps};
</script><script type="module" src="cybersand-browser.js"></script></body></html>`;
const assets = new Map([
  ['/', ['text/html; charset=utf-8', html]],
  ['/cybersand-browser.js', ['text/javascript', script]],
  ['/cybersand-browser.css', ['text/css', style]],
]);
const report = {schema: 'cybersand-browser-shell-dom-fixture-v1', status: 'running', browser: browserName,
  host: {platform: process.platform, arch: process.arch, node: process.version},
  scope: 'Synthetic capability/observer fixture with the actual browser shell. Real DOM, fullscreen, focus, resize and download; no Godot/WASM execution, native correctness, IndexedDB durability or physical owner acceptance.',
  shell_sha256: sha(script), stylesheet_sha256: sha(style), checks: [], page_errors: [], console_errors: []};
const save = () => writeFileSync(join(output, 'report.json'), JSON.stringify(report, null, 2) + '\n');
const check = (name, ok, detail = {}) => {
  report.checks.push({name, ok: !!ok, ...detail});
  save();
  if (!ok) throw new Error(name);
};
const server = createServer((request, response) => {
  const pathname = new URL(request.url, 'http://localhost').pathname;
  if (pathname === '/favicon.ico') { response.writeHead(204).end(); return; }
  const asset = assets.get(pathname);
  if (!asset) { response.writeHead(404).end(); return; }
  response.writeHead(200, {'Content-Type': asset[0], 'Cache-Control': 'no-store'}).end(asset[1]);
});
await new Promise(resolve => server.listen(0, '127.0.0.1', resolve));
let browser, page;
try {
  browser = await ({chromium, firefox}[browserName]).launch({headless: args.get('--headed') !== 'true'});
  report.browser_version = browser.version();
  const context = await browser.newContext({viewport: {width: 1600, height: 1000}, acceptDownloads: true});
  page = await context.newPage();
  page.on('pageerror', error => report.page_errors.push(String(error)));
  page.on('console', message => { if (message.type() === 'error') report.console_errors.push(message.text()); });
  await page.goto(`http://127.0.0.1:${server.address().port}/`, {waitUntil: 'load'});
  await page.waitForFunction(() => window.CyberSandBrowser);
  check('crisp-default', await page.locator('canvas').evaluate(canvas => getComputedStyle(canvas).imageRendering) === 'pixelated');
  await page.locator('#cybersand-browser-tools > summary').click();
  check('ordinary-open', await page.locator('#cybersand-browser-panel').isVisible());
  check('evictable-initial-status', await page.locator('#cybersand-browser-storage-heading').textContent() === 'Browser data may be evicted');
  const dimensions = () => page.locator('canvas').evaluate(canvas => {
    const rect = canvas.getBoundingClientRect(); return [canvas.width, canvas.height, rect.width, rect.height];
  });
  const original = await dimensions();
  await page.locator('#cybersand-browser-filter').selectOption('smooth');
  check('smooth-choice', await page.locator('canvas').evaluate(canvas => getComputedStyle(canvas).imageRendering) === 'auto');
  check('interpolation-preserves-canvas-and-css-dimensions', JSON.stringify(original) === JSON.stringify(await dimensions()));
  await page.locator('#cybersand-browser-filter').selectOption('crisp');
  const fullscreen = page.locator('#cybersand-browser-fullscreen');
  if (await fullscreen.isEnabled()) {
    await fullscreen.click();
    await page.waitForFunction(() => !!document.fullscreenElement);
    check('fullscreen-user-gesture', true);
    await fullscreen.click();
    await page.waitForFunction(() => !document.fullscreenElement);
    check('fullscreen-exit', true);
  } else {
    check('fullscreen-explicitly-unavailable', await page.evaluate(() =>
      !document.documentElement.requestFullscreen || document.fullscreenEnabled === false));
  }
  await page.locator('#cybersand-browser-protect').click();
  await page.waitForFunction(() => window.protectionRequests === 1 &&
    document.getElementById('cybersand-browser-storage-heading').textContent === 'Eviction protection granted');
  check('one-explicit-protection-request', true);
  check('protection-is-not-a-save', await page.locator('#cybersand-browser-save-heading').textContent() === 'No persistent profile open');
  const downloadPending = page.waitForEvent('download');
  await page.locator('#cybersand-browser-download').click();
  const download = await downloadPending;
  const downloadPath = join(output, 'browser-details-original.json');
  await download.saveAs(downloadPath);
  const downloaded = readFileSync(downloadPath);
  const details = JSON.parse(downloaded.toString('utf8'));
  report.download = {file: 'browser-details-original.json', sha256: sha(downloaded), bytes: downloaded.length};
  check('original-download-identity-and-observation', details.identity.native_sha256 === identity.native_sha256 &&
    details.identity.source_commit === identity.source_commit && details.last_application_observation.process_callbacks === 30);
  for (const size of [{width: 960, height: 700}, {width: 320, height: 640}]) {
    await page.setViewportSize(size);
    const rect = await page.locator('#cybersand-browser-panel').boundingBox();
    check(`panel-reachable-${size.width}`, rect.x >= 0 && rect.y >= 0 &&
      rect.x + rect.width <= size.width && rect.y + rect.height <= size.height, {rect});
    await page.screenshot({path: join(output, `panel-${size.width}.png`)});
  }
  await page.locator('#cybersand-browser-resume').click();
  check('return-focus-without-resuming', await page.evaluate(() =>
    document.activeElement === document.querySelector('canvas') &&
    !document.getElementById('cybersand-browser-tools').open && window.cybersand.main_paused === true));
  await page.reload();
  await page.waitForFunction(() => window.CyberSandBrowser);
  check('preference-survives-reload', await page.locator('#cybersand-browser-filter').inputValue() === 'crisp');
  check('no-runtime-or-console-errors', !report.page_errors.length && !report.console_errors.length);
  report.status = 'passed';
} catch (error) {
  report.status = 'failed'; report.failure = error.stack || String(error);
  if (page) try { await page.screenshot({path: join(output, 'failure.png'), timeout: 10000}); } catch {}
} finally {
  report.elapsed_ms = performance.now() - started;
  save();
  if (browser) await browser.close();
  await new Promise(resolve => server.close(resolve));
}
console.log(JSON.stringify({status: report.status, browser: browserName, checks: report.checks.length,
  scope: report.scope, report: join(output, 'report.json'), failure: report.failure}, null, 2));
if (report.status === 'passed' && !preserve) rmSync(output, {recursive: true});
process.exitCode = report.status === 'passed' ? 0 : 1;
