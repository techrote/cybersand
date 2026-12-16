// Ordinary canvas UI preparation and one real activation. Read-only observations
// and the existing bounded wheel path; no injected application commands.
const intersectRects = (a,b) => {
  const left=Math.max(a[0],b[0]),top=Math.max(a[1],b[1]);
  return [left,top,Math.max(0,Math.min(a[0]+a[2],b[0]+b[2])-left),Math.max(0,Math.min(a[1]+a[3],b[1]+b[3])-top)];
};

export async function prepareControlClick({pattern,page:observedPage,deadline,report}) {
  const begun=performance.now();
  // Canvas UI has no DOM locator auto-wait. Allow the real input handler and
  // bounded observer to publish newly opened panels before resolving a target.
  await observedPage.waitForFunction(({source,flags})=>window.cybersand?.controls?.some(item=>
    new RegExp(source,flags).test(item.text)&&!item.disabled&&item.rect?.[2]>0&&item.rect?.[3]>0),
    {source:pattern.source,flags:pattern.flags},{timeout:Math.min(deadline(),20000),polling:250});
  let state = await observedPage.evaluate(()=>window.cybersand);
  let control = state.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
  if(!control) throw new Error('Visible enabled control not found: '+pattern);
  let canvas = await observedPage.locator('canvas').boundingBox();
  // The first recovery export used the explicit 1280x800 staged viewport.
  // Current exports report the actual logical viewport to survive stretch/DPI.
  let viewport = state.viewport || [1280,800];
  // Browser wheel units are not Godot scroll pixels. Large fixed wheel steps
  // can jump a whole page and oscillate across a short target indefinitely.
  // Start with bounded input, then learn the observed displacement per wheel
  // unit. This still uses the ordinary wheel path and read-only control bounds.
  let wheelScaleX=2,wheelScaleY=2;
  for(let attempt=0;attempt<16;attempt++){
    const bounds=control.clip_rect||[0,0,...viewport],cx=control.rect[0]+control.rect[2]/2,cy=control.rect[1]+control.rect[3]/2;
    if(cx>bounds[0]&&cx<bounds[0]+bounds[2]&&cy>bounds[1]&&cy<bounds[1]+bounds[3])break;
    const scroll=intersectRects(control.scroll_rect||bounds,bounds);
    if(scroll[2]<=0||scroll[3]<=0)throw new Error('Control has no visible scroll surface: '+control.text);
    await observedPage.mouse.move(canvas.x+(scroll[0]+scroll[2]*.85)*canvas.width/viewport[0],
      canvas.y+(scroll[1]+scroll[3]/2)*canvas.height/viewport[1]);
    const delta=(center,start,size,scale)=>center>start&&center<start+size?0:
      Math.sign(center-(start+size/2))*Math.min(80,Math.max(8,size*.3),
        Math.max(8,Math.abs(center-(start+size/2))/scale));
    const dx=delta(cx,bounds[0],bounds[2],wheelScaleX),dy=delta(cy,bounds[1],bounds[3],wheelScaleY);
    const beforeRect=[...control.rect];
    await observedPage.mouse.wheel(dx,dy);
    const inputFrame=await observedPage.evaluate(()=>window.cybersand.process_frames);
    await observedPage.waitForFunction(frame=>window.cybersand.process_frames>frame,inputFrame,
      {timeout:Math.min(deadline(),15000)});
    state=await observedPage.evaluate(()=>window.cybersand);viewport=state.viewport||[1280,800];
    control=state.controls?.find(item=>pattern.test(item.text)&&!item.disabled);
    if(!control)throw new Error('Control disappeared while scrolling: '+pattern);
    const movedX=beforeRect[0]-control.rect[0],movedY=beforeRect[1]-control.rect[1];
    if(dx&&movedX/dx>.05)wheelScaleX=Math.min(100,movedX/dx);
    if(dy&&movedY/dy>.05)wheelScaleY=Math.min(100,movedY/dy);
    report.control_scroll_actions||=[];
    report.control_scroll_actions.push({text:control.text,delta:[dx,dy],before_rect:beforeRect,
      after_rect:control.rect,clip_rect:control.clip_rect});
  }
  const [x,y,w,h]=intersectRects(control.rect,control.clip_rect||[0,0,...viewport]);
  if(w<=0||h<=0) throw new Error('Control is clipped outside its actual visible viewport: '+control.text);
  report.control_click_preparations ||= [];
  report.control_click_preparations.push({text:control.text,path:control.path,
    elapsed_ms:performance.now()-begun,remaining_route_budget_ms:deadline(),
    rect:control.rect,clip_rect:control.clip_rect,
    scope:'Bounded ordinary control discovery/scroll before event registration; route deadline is unchanged.'});
  // Preparation performs only ordinary pointer/wheel input and observation.
  // The returned action is the one real activation, after event registration.
  let activated=false;
  return async () => {
    if(activated)throw new Error("Prepared control activation is single-use");
    activated=true;
    if(deadline()<=1)throw new Error("Original route deadline exhausted before control activation");
    await observedPage.mouse.click(canvas.x+(x+w/2)*canvas.width/viewport[0],canvas.y+(y+h/2)*canvas.height/viewport[1]);
    return control;
  };
}
