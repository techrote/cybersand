// Real WebGL2 differential control for the exact emitted offscreen blitter.
// It does not start Godot or count as an application/latency qualification.
import assert from 'node:assert/strict';
import {readFileSync,writeFileSync,mkdirSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {chromium,firefox} from 'playwright';

const args=new Map();
for(let i=2;i<process.argv.length;i+=2)args.set(process.argv[i],process.argv[i+1]);
const output=args.get('--output'),family=args.get('--browser');
if(!output||!['chromium','firefox'].includes(family))throw Error('Select browser and output');
mkdirSync(output,{recursive:true});
const loader=readFileSync(args.get('--loader'),'utf8');
const prefix='blitOffscreenFramebuffer:',tail='if(prevScissorTest)gl.enable(3089)}';
const first=loader.indexOf(prefix),last=loader.indexOf(tail,first);
assert(first>=0&&last>first&&loader.indexOf(prefix,first+1)<0,'Unique pinned blitter required');
const actual=loader.slice(first+prefix.length,last+tail.length);
const commandQuery='var prevScissorTest=gl.getParameter(3089);',cachedQuery='var prevScissorTest=gl.isEnabled(3089);';
const emittedQuery=actual.includes(commandQuery)?'getParameter':'isEnabled';
const selected=emittedQuery==='getParameter'?commandQuery:cachedQuery;
assert.equal(actual.split(selected).length,2,'Unique emitted scissor query required');
const original=emittedQuery==='getParameter'?actual:actual.replace(cachedQuery,commandQuery);
const candidate=emittedQuery==='isEnabled'?actual:actual.replace(commandQuery,cachedQuery);
const receipt={schema:'cybersand-frame-commit-scissor-gl-control-v1',status:'running',browser:family,
  host:{platform:process.platform,arch:process.arch,node:process.version},
  harness_sha256:createHash('sha256').update(readFileSync(new URL(import.meta.url))).digest('hex'),
  loader_sha256:createHash('sha256').update(loader).digest('hex'),emitted_query:emittedQuery,
  scope:'Actual emitted WebGL2 fast blit, scissor state, framebuffer restoration and exact pixels; no application, GPU timing or owner-hardware acceptance.',cases:[]};
let browser;
try{
  const options=family==='chromium'
    ?{headless:args.get('--headed')!=='true',args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']}
    :{headless:args.get('--headed')!=='true',firefoxUserPrefs:{'webgl.force-enabled':true,'webgl.disabled':false,'gfx.webrender.software':true}};
  browser=await(family==='chromium'?chromium:firefox).launch(options);
  receipt.browser_version=browser.version();
  const page=await browser.newPage();
  await page.setContent('<canvas width="16" height="16"></canvas>');
  receipt.cases=await page.evaluate(({original,candidate})=>{
    const gl=document.querySelector('canvas').getContext('webgl2',{antialias:false,preserveDrawingBuffer:true});
    if(!gl)throw Error('Actual WebGL2 context unavailable');
    const bytes=Uint8Array.from({length:16*16*4},(_,i)=>i%4===3?255:(Math.floor(i/4)*13+i%4*37)%256);
    const makeFbo=()=>{
      const fbo=gl.createFramebuffer(),texture=gl.createTexture();
      gl.bindTexture(gl.TEXTURE_2D,texture);gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MIN_FILTER,gl.NEAREST);
      gl.texParameteri(gl.TEXTURE_2D,gl.TEXTURE_MAG_FILTER,gl.NEAREST);
      gl.texImage2D(gl.TEXTURE_2D,0,gl.RGBA,16,16,0,gl.RGBA,gl.UNSIGNED_BYTE,bytes);
      gl.bindFramebuffer(gl.FRAMEBUFFER,fbo);gl.framebufferTexture2D(gl.FRAMEBUFFER,gl.COLOR_ATTACHMENT0,gl.TEXTURE_2D,texture,0);
      if(gl.checkFramebufferStatus(gl.FRAMEBUFFER)!==gl.FRAMEBUFFER_COMPLETE)throw Error('Control framebuffer incomplete');
      return fbo;
    };
    const source=makeFbo(),retained=makeFbo(),rows=[];
    const versions=[['command-query',Function('return ('+original+')')()],['cached-capability-query',Function('return ('+candidate+')')()]];
    for(const scissor of [false,true])for(const initial of [null,source,retained]){
      const results=[];
      for(const [name,blit]of versions){
        gl.bindFramebuffer(gl.FRAMEBUFFER,null);gl.disable(gl.SCISSOR_TEST);
        gl.clearColor(0,0,0,0);gl.clear(gl.COLOR_BUFFER_BIT);
        gl.bindFramebuffer(gl.FRAMEBUFFER,initial);gl.scissor(3,4,5,6);
        if(scissor)gl.enable(gl.SCISSOR_TEST);else gl.disable(gl.SCISSOR_TEST);
        blit({GLctx:gl,defaultFbo:source,defaultFboForbidBlitFramebuffer:false});
        const state={enabled:gl.isEnabled(gl.SCISSOR_TEST),box:[...gl.getParameter(gl.SCISSOR_BOX)],restored:gl.getParameter(gl.FRAMEBUFFER_BINDING)===initial};
        gl.bindFramebuffer(gl.READ_FRAMEBUFFER,null);
        const pixels=new Uint8Array(bytes.length);gl.readPixels(0,0,16,16,gl.RGBA,gl.UNSIGNED_BYTE,pixels);
        results.push({name,state,pixels:[...pixels],error:gl.getError()});
      }
      const [a,b]=results;
      const equal=JSON.stringify({...a,name:''})===JSON.stringify({...b,name:''});
      const expected=b.pixels.every((v,i)=>v===bytes[i]);
      if(!equal||!expected||b.error!==gl.NO_ERROR||!b.state.restored||b.state.enabled!==scissor||JSON.stringify(b.state.box)!=='[3,4,5,6]')throw Error('Blit pixel/state parity failed');
      rows.push({scissor,initial_framebuffer:initial===null?'default':initial===source?'source':'retained',equal,exact_pixels:expected,state:b.state});
    }
    return rows;
  },{original,candidate});
  assert.equal(receipt.cases.length,6);
  receipt.status='passed';
}catch(error){receipt.status='failed';receipt.failure=String(error?.stack||error);}
finally{
  writeFileSync(output+'/scissor-control.json',JSON.stringify(receipt,null,2)+'\n');
  if(browser)await browser.close().catch(()=>{});
}
console.log(JSON.stringify(receipt));
process.exitCode=receipt.status==='passed'?0:1;
