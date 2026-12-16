// Native observations may precede startup acknowledgement and splash removal.
// Keep this predicate self-contained: Playwright evaluates it in the real page.
export function ordinaryBrowserEntryReady(sceneSuffix) {
  const app=window.cybersand;
  if(!app?.scene?.endsWith(sceneSuffix)||!(app.process_frames>4))return false;
  const startup=window.CyberSandStartup;
  if(startup){
    let state;
    try{state=typeof startup.snapshot==='function'?startup.snapshot():null;}catch{return false;}
    if(state?.phase!=='ready'||state.terminal!==true)return false;
  }
  const canvas=document.querySelector('canvas');
  if(!canvas)return false;
  const rect=canvas.getBoundingClientRect();
  if(!(rect.width>0&&rect.height>0))return false;
  return document.elementFromPoint(rect.x+rect.width/2,rect.y+rect.height/2)===canvas;
}
