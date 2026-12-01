#!/usr/bin/env node
/** Run the isolated renderer PCK with a real browser, retaining original results. */
import {createServer} from 'node:http';
import {createReadStream, existsSync, mkdirSync, readFileSync, writeFileSync} from 'node:fs';
import {resolve, sep, extname} from 'node:path';
import {createHash} from 'node:crypto';
import {chromium, firefox} from 'playwright';

const args = new Map(process.argv.slice(2).map(value => {
  const split = value.indexOf('=');
  return split < 0 ? [value, 'true'] : [value.slice(0, split), value.slice(split + 1)];
}));
const directory = resolve(args.get('--directory') || '');
const output = resolve(args.get('--output') || '');
if (!args.has('--directory') || !args.has('--output')) throw new Error('--directory=... and --output=... are required');
if (existsSync(output)) throw new Error('Refusing to replace a retained report directory');
mkdirSync(output, {recursive: true});
const browserName = args.get('--browser') || 'chromium';
if (!['chromium', 'firefox'].includes(browserName)) throw new Error('Browser must be chromium or firefox');
const timeout = Number(args.get('--timeout-ms') || 240000);
const report = {schema: 'cybersand-render-browser-run-v1', status: 'running',
  browser: browserName, started_utc: new Date().toISOString(),
  scope: 'Isolated source-bound Godot palette raster or RG8/RGBA8 texture-upload apparatus; no native World or whole-application speed claim',
  host: {platform: process.platform, arch: process.arch, node: process.version},
  loadavg_before: readFileSync('/proc/loadavg', 'utf8').trim(),
  console: [], page_errors: [], request_failures: [], resource_sha256: {}};
const save = () => writeFileSync(resolve(output, 'report.json'), JSON.stringify(report, null, 2) + '\n');
async function sha256(path) {
  const hash = createHash('sha256');
  for await (const chunk of createReadStream(path)) hash.update(chunk);
  return hash.digest('hex');
}
for (const name of ['index.html','index.pck','index.js','index.wasm','index.side.wasm']) {
  report.resource_sha256[name] = await sha256(resolve(directory,name));
}
report.runner_sha256 = await sha256(new URL(import.meta.url));
save();
const mime = {'.html':'text/html','.js':'text/javascript','.wasm':'application/wasm','.pck':'application/octet-stream'};
const server = createServer((request, response) => {
  const pathname = new URL(request.url, 'http://localhost').pathname;
  const path = resolve(directory, '.' + (pathname === '/' ? '/index.html' : pathname));
  if (!path.startsWith(directory + sep) || !existsSync(path)) {response.writeHead(404).end(); return;}
  response.setHeader('Content-Type', mime[extname(path)] || 'application/octet-stream');
  response.setHeader('Cache-Control', 'no-store');
  createReadStream(path).pipe(response);
});
await new Promise((resolveListen, reject) => {
  server.once('error', reject);
  server.listen(0, '127.0.0.1', resolveListen);
});
let browser;
const started = performance.now();
try {
  const launch = {headless: true};
  if (browserName === 'chromium') launch.args = ['--no-sandbox','--use-angle=swiftshader','--enable-unsafe-swiftshader','--disable-dev-shm-usage'];
  if (args.has('--executable')) launch.executablePath = args.get('--executable');
  report.launch = launch;
  browser = await (browserName === 'chromium' ? chromium : firefox).launch(launch);
  report.browser_version = browser.version();
  const context = await browser.newContext({viewport:{width:960,height:540},deviceScaleFactor:1});
  const page = await context.newPage();
  let rejectFatal;
  const fatal = new Promise((_,reject) => {rejectFatal = reject;});
  fatal.catch(() => {});
  await page.exposeFunction('__retainRenderLab', value => {
    report.latest_original_receipt = value;
    save();
  });
  await page.addInitScript(() => {
    let original;
    Object.defineProperty(window,'cybersandRenderLab',{
      configurable:true,
      get(){return original;},
      set(value){original=value;window.__retainRenderLab(value).catch(()=>{});},
    });
  });
  page.on('console', message => report.console.push({type:message.type(),text:message.text()}));
  page.on('pageerror', error => report.page_errors.push(String(error)));
  page.on('requestfailed', request => report.request_failures.push({url:request.url(),error:request.failure()}));
  page.on('crash', () => {report.crashed = true; save(); rejectFatal(new Error('Browser page crashed'));});
  const query = new URLSearchParams({frames: args.get('--frames') || '32'});
  if (args.get('--parity-only') === 'true') query.set('parity_only','1');
  if (args.get('--detailed') === 'true') query.set('detailed','1');
  if (args.has('--case')) query.set('case',args.get('--case'));
  if (args.has('--format')) query.set('format',args.get('--format'));
  const url = `http://127.0.0.1:${server.address().port}/?${query}`;
  report.url = url;
  await Promise.race([page.goto(url,{waitUntil:'domcontentloaded',timeout:30000}),fatal]);
  await Promise.race([page.waitForFunction(() => window.cybersandRenderLab?.terminal === true || window.cybersandRenderLabStartup?.error, null, {timeout,polling:500}),fatal]);
  report.result = await page.evaluate(() => window.cybersandRenderLab ?? null);
  report.startup = await page.evaluate(() => window.cybersandRenderLabStartup ?? null);
  report.browser_observations = await page.evaluate(() => {
    const canvas = document.querySelector('canvas'), gl = canvas?.getContext('webgl2');
    const debug = gl?.getExtension('WEBGL_debug_renderer_info');
    return {user_agent:navigator.userAgent,hardware_concurrency:navigator.hardwareConcurrency,
      renderer:debug?gl.getParameter(debug.UNMASKED_RENDERER_WEBGL):null,
      wasm_linear_capacity_bytes:typeof engine !== 'undefined'?engine.rtenv?.HEAPU8?.buffer?.byteLength??null:null,
      scope:'WASM linear capacity is not native live bytes or process RSS; renderer identity is browser-reported'};
  });
  const errors = report.console.filter(row => row.type === 'error' || /SCRIPT ERROR|SHADER ERROR/.test(row.text));
  report.status = report.result?.ok && !report.startup?.error && !report.page_errors.length && !errors.length ? 'passed' : 'failed';
} catch (error) {
  report.status = 'failed';
  report.error = String(error);
} finally {
  report.elapsed_seconds = (performance.now()-started)/1000;
  report.loadavg_after = readFileSync('/proc/loadavg','utf8').trim();
  save();
  if (browser) await browser.close().catch(() => {});
  server.closeAllConnections();
  await new Promise(resolveClose => server.close(resolveClose));
}
console.log(JSON.stringify({status:report.status,browser:browserName,elapsed_seconds:report.elapsed_seconds,
  parity:report.result?.parity?.length??0,trials:report.result?.render_trials?.length??0,
  upload_trials:report.result?.upload_trials?.length??0,error:report.error??null}));
process.exitCode = report.status === 'passed' ? 0 : 1;
