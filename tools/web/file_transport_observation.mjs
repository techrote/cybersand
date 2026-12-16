// Passive browser-side diagnostic only. Never requests a chooser, clicks a
// control, changes application state, or reads file names/contents/input values.
export function installFileTransportObservation() {
  const events=[];
  let dropped=0,retired=false;
  const activation=()=>({active:navigator.userActivation?.isActive??null,
    ever_active:navigator.userActivation?.hasBeenActive??null});
  const state=()=>({activation:activation(),document_focused:document.hasFocus(),
    visibility:document.visibilityState,
    platform_sequence:window.CyberSandPlatform?.sequence??null,
    platform_pending:!!window.CyberSandPlatform?.pending,
    pending_input_connected:window.CyberSandPlatform?.pending?.element?.isConnected??null,
    file_input_count:document.querySelectorAll('input[type="file"]').length});
  const record=(kind,detail={})=>{
    if(events.length>=128){++dropped;retire();return;}
    events.push({kind,at_ms:performance.now(),...detail,...state()});
  };
  const clicked=event=>{
    const target=event.target,tag=target?.tagName?.toLowerCase();
    if(tag==='canvas'||(tag==='input'&&target.type==='file'))
      record('click',{target:tag==='canvas'?'canvas':'file-input',trusted:!!event.isTrusted,
        ...(tag==='canvas'?{point:[event.clientX,event.clientY]}:{})});
  };
  const selected=event=>{
    if(event.target?.tagName?.toLowerCase()==='input'&&event.target.type==='file')
      record(event.type,{trusted:!!event.isTrusted});
  };
  const observer=new MutationObserver(records=>{
    for(const row of records)for(const node of row.addedNodes)
      if(node.nodeType===1&&node.tagName?.toLowerCase()==='input'&&node.type==='file')
        record('file-input-added');
  });
  function retire(){
    if(retired)return;
    retired=true;observer.disconnect();
    document.removeEventListener('click',clicked,true);
    document.removeEventListener('change',selected,true);
    document.removeEventListener('cancel',selected,true);
  }
  document.addEventListener('click',clicked,{capture:true,passive:true});
  document.addEventListener('change',selected,{capture:true,passive:true});
  document.addEventListener('cancel',selected,{capture:true,passive:true});
  observer.observe(document,{childList:true,subtree:true});
  window.__cybersandFileTransportObservation={snapshot:()=>({
    schema:'cybersand-passive-file-transport-v1',events:events.slice(),dropped,retired,
    current:state(),scope:'Passive DOM/activation observations only; no proof of Godot button delivery or file-byte validation.'})};
}
