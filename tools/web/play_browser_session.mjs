// Drive an isolated browser context by ordinary pointer and keyboard events.
// Coordinates use read-only Godot observations at ?web_test=1.
import { chromium, firefox } from 'playwright';
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve, join } from 'node:path';
import { createHash } from 'node:crypto';
import { parseArgs } from 'node:util';

const {values: args} = parseArgs({options: {
  url:{type:'string'}, output:{type:'string'}, browser:{type:'string',default:'chromium'},
  headed:{type:'boolean'}, screenshots:{type:'boolean'}, angle:{type:'string'}
}});
const browserType = {chromium,firefox}[args.browser];
if (!browserType || !args.url || !args.output) throw Error('Specify --url URL --output DIR [--browser chromium|firefox]');
const url = new URL(args.url);
if (!['localhost','127.0.0.1','[::1]'].includes(url.hostname)) throw Error('Use a loopback evaluator URL');
url.searchParams.set('web_test','1');
const dir = resolve(args.output);
mkdirSync(dir,{recursive:true});
const hash = bytes=>createHash('sha256').update(bytes).digest('hex');
const start = Date.now();
const report = {schema:'',url:url.href,status:'running',browser:args.browser,
  host:process.platform,headless:!args.headed,viewport:{width:1280,height:800},
  helper_sha256:hash(readFileSync(new URL(import.meta.url))),checks:[],errors:[],actions:[]};
const record = () => writeFileSync(join(dir,'report.json'),JSON.stringify(report,null,2)+'\n');
const log = label => {
  const ms=Date.now()-start;
  console.log(ms,label);
  report.actions.push({ms,label});
  record();
};
const check = (label,ok,detail={})=>{
  report.checks.push({label,ok:!!ok,detail});
  if (!ok) throw Error(label+' '+JSON.stringify(detail));
  log(label);
};
let browser,page;
const budget=async(promise,ms,label)=>{
  let timer;
  try {
    return await Promise.race([promise,new Promise((_,reject)=>{
      timer=setTimeout(()=>reject(new Error('Expired '+label+' after '+ms+' ms')),ms);
    })]);
  } finally {clearTimeout(timer);}
};
const snapshot=async(label)=>{
  const state=await page.evaluate(()=>({c:window.cybersand,a:window.CyberSandStartup?.snapshot()}));
  writeFileSync(join(dir,label+'.json'),JSON.stringify(state,null,2)+'\n');
  if(args.screenshots) await page.screenshot({path:join(dir,label+'.png'),timeout:15000});
  return state.c;
};
const wait=async(label,condition,argument,timeout=30000)=>{
  log('Wait for '+label);
  await budget(page.waitForFunction(condition,argument,{timeout}),timeout+1000,label);
};
const controls=()=>page.evaluate(()=>window.cybersand?.controls||[]);
const find=async id=>(await controls()).find(c=>c.text===id||c.path.endsWith('/'+id));
const point=async([x,y])=>page.evaluate(([x,y])=>{
  const [vw,vh]=cybersand.viewport;
  const canvas=document.querySelector('#canvas'),box=canvas.getBoundingClientRect();
  // The root's canvas_items stretch keeps aspect. Its centered black bars
  // belong to the backing canvas, not to the Godot logical viewport.
  const scale=Math.min(canvas.width/vw,canvas.height/vh);
  return [box.left+box.width*(0.5+(x-vw/2)*scale/canvas.width),
          box.top+box.height*(0.5+(y-vh/2)*scale/canvas.height)];
},[x,y]);
async function target(id) {
  for(let attempt=0;attempt<8;attempt++){
    const row=await find(id);
    if (!row||row.disabled) throw Error('Unavailable control '+id);
    const [x,y,w,h]=row.rect,[cx,cy,cw,ch]=row.clip_rect;
    const top=Math.max(y,cy),bottom=Math.min(y+h,cy+ch);
    const left=Math.max(x,cx),right=Math.min(x+w,cx+cw);
    if(bottom-top>=Math.min(h,15)&&right-left>=Math.min(w,25))
      return point([(left+right)/2,(top+bottom)/2]);
    if(!row.scroll_rect) break;
    const [sx,sy,sw,sh]=row.scroll_rect;
    const pos=await point([sx+sw*0.72,sy+sh*0.5]);
    await page.mouse.move(...pos);
    await page.mouse.wheel(0,y<cy?-100:100);
    await wait('shelf scroll',({id,y})=>cybersand.controls.some(r=>r.text===id&&r.rect[1]!==y),{id,y},3000);
  }
  throw Error('Clipped control '+id);
}
async function click(id) {
  const pos=await target(id);
  log('Click '+id);
  await page.mouse.click(...pos);
}

async function choose(bytes,filename,control) {
  const pos=await target(control);
  log('Choose '+filename);
  const [chooser]=await Promise.all([
    page.waitForEvent('filechooser',{timeout:30000}),page.mouse.click(...pos)
  ]);
  await chooser.setFiles({name:filename,mimeType:'application/octet-stream',buffer:bytes});
}

async function newTab() {
  select(await context.newPage());
  page.on('filechooser',()=>{}); // Subscribe before navigation, including Firefox.
  page.on('pageerror',error=>report.errors.push(String(error).slice(0,500)));
  page.on('console',msg=>{
    if(msg.type()==='error'&&report.errors.length<20)report.errors.push(msg.text().slice(0,500));
  });
  await page.goto(url.href);
  await wait('native launcher',()=>window.CyberSandStartup?.snapshot().terminal &&
    window.cybersand?.controls.some(c=>c.text==='New Workbench'),undefined,60000);
  if(!report.renderer) report.renderer=await page.evaluate(()=>
    cybersand.controls.find(c=>c.text?.includes('WebGL 2'))?.text||'not reported');
  return page;
}
let context;
function select(tab){page=tab;}
async function startBrowser() {
  const launch={headless:!args.headed};
  if(args.browser==='chromium') {
    launch.channel='chromium';
    launch.args=['--enable-webgl','--ignore-gpu-blocklist'];
    if(args.angle) launch.args.push('--use-angle='+args.angle);
  } else launch.firefoxUserPrefs={'webgl.force-enabled':true};
  report.launchOptions=launch;
  browser=await browserType.launch(launch);
  report.version=browser.version();
  context=await browser.newContext({viewport:report.viewport,acceptDownloads:true});
  const info=await context.request.get(new URL('build-info.json',url).href,{timeout:10000,maxRedirects:0});
  if(!info.ok()) throw Error('Cannot identify evaluator source: '+info.status());
  report.build=await info.json();
  return newTab();
}

async function run(schema,source,exercise) {
  report.schema=schema;
  report.harness_sha256=hash(readFileSync(new URL(source)));
  try {
    await budget(startBrowser().then(exercise),360000,'complete '+schema);
    report.status='passed';
  } catch(error) {
    report.status='failed';
    report.failure=String(error.stack||error);
    console.error(report.failure);
    if(page)await budget(snapshot('failure'),8000,'failure screenshot').catch(()=>{});
    process.exitCode=1;
  } finally {
    report.elapsed_ms=Date.now()-start;
    record();
    if(browser)await budget(browser.close(),8000,'browser close').catch(()=>{process.exit(1);});
  }
}

export {page,dir,hash,report,log,check,snapshot,wait,find,point,target,click,choose,newTab,select,run};
