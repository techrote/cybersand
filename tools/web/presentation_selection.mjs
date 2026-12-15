// Select an explicitly identified presentation contract through ordinary UI.
// This changes the next Main only; it never assigns application/bridge state.
export const PRESENTATIONS=['reference','desktop-angle-experimental'];
const LABELS=['Reference · full shader','Experimental · desktop ANGLE contract'];

export async function selectPresentation({page,requested='reference',deadline,clickControl,report,save=()=>{},label='initial-launcher'}){
  const record=selection=>{
    const labelled={label,...selection};
    report.presentation_selection||=labelled;
    report.presentation_selections||=[];report.presentation_selections.push(labelled);
    save();return labelled;
  };
  if(!PRESENTATIONS.includes(requested))throw new Error('Unknown presentation contract: '+requested);
  const before=await page.evaluate(()=>window.cybersand);
  const control=before.controls?.find(item=>item.path?.endsWith('/BrowserPresentationRoute')&&Array.isArray(item.options));
  if(!control){
    if(requested!=='reference')throw new Error('This application source has no ordinary experimental presentation selector');
    return record({requested,status:'source-fixed-reference',
      scope:'This earlier source has no presentation selector. Its existing presentation remains unchanged; no experimental route was requested or inferred.'});
  }
  if(JSON.stringify(control.options)!==JSON.stringify(LABELS))throw new Error('Unexpected presentation selector catalogue');
  const count=before.input_focus?.embedded_window_count??0,index=PRESENTATIONS.indexOf(requested);
  await clickControl(/^(Reference · full shader|Experimental · desktop ANGLE contract)$/);
  await page.waitForFunction(previous=>(window.cybersand?.input_focus?.embedded_window_count??0)>previous,
    count,{timeout:Math.min(deadline(),30000),polling:100});
  // Pinned Godot PopupMenu has no Home action. A pointer-opened menu
  // starts unfocused; the first Down selects row zero.
  for(let step=0;step<=index;step++)await page.keyboard.press('ArrowDown');
  await page.keyboard.press('Enter');
  await page.waitForFunction(({requested,index,count,sequence})=>{
    const state=window.cybersand,route=state?.presentation_route;
    const control=state?.controls?.find(item=>item.path?.endsWith('/BrowserPresentationRoute'));
    return state?.observation_clock?.sequence>sequence&&route?.selected_contract===requested&&
      route.request_accepted===true&&control?.selected===index&&
      (state.input_focus?.embedded_window_count??0)===count;
  },{requested,index,count,sequence:before.observation_clock.sequence},
  {timeout:Math.min(deadline(),30000),polling:100});
  const selected=await page.evaluate(()=>window.cybersand.presentation_route);
  return record({requested,status:'selected-through-ordinary-popup-keyboard',selected,
    scope:'Launcher readback. Main consumption and its actual shader/driver are recorded separately in subsequent observations.'});
}

export function requireMainPresentation(state,requested='reference'){
  const route=state.presentation_route;
  if(!route){
    if(requested!=='reference')throw new Error('The observed Main does not attest the requested experimental presentation contract');
    return {requested,status:'source-fixed-reference',palette_shader:state.palette_shader||null};
  }
  if(route.selected_contract!==requested||route.request_accepted!==true||
    route.experimental!==(requested==='desktop-angle-experimental')||
    (requested==='desktop-angle-experimental'&&
      (route.effective_driver!=='opengl3_angle'||route.certificate_policy!=='measured')))
    throw new Error('Main presentation contract does not match the ordinary launcher selection');
  return {requested,status:'observed-in-main',route,palette_shader:state.palette_shader||null};
}
