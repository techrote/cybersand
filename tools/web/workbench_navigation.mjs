// Ordinary navigation for the admitted grouped Workbench. No application writes.
import {performance} from 'node:perf_hooks';
export const PACING_OPTIONS=['Responsive · 2 catch-up steps','Input priority · 1 step','Maximum ticks · 8 steps'];
export function pacingControl(state){
  return state.controls?.find(item=>!item.disabled&&JSON.stringify(item.options)===JSON.stringify(PACING_OPTIONS));
}
export async function waitForPacingControl({page,deadline,afterSequence,maximum=30000}){
  // Pointer positioning can advance frames before the disclosure's release is
  // handled. Require the real control in a subsequent published observation.
  await page.waitForFunction(({options,sequence})=>{
    const state=window.cybersand;
    return state?.observation_clock?.sequence>sequence&&state.controls?.some(item=>
      !item.disabled&&JSON.stringify(item.options)===JSON.stringify(options));
  },{options:PACING_OPTIONS,sequence:afterSequence},
  {timeout:Math.min(deadline(),maximum),polling:100});
}
export async function returnToLauncher({page,deadline,clickControl,report,label='ordinary-workbench-return'}){
  const started=performance.now(),end=started+Math.min(deadline(),90000);
  const remaining=()=>Math.max(1,Math.min(deadline(),end-performance.now()));
  const before=await page.evaluate(()=>window.cybersand);
  if(before.scene?.endsWith('feature_launcher.tscn'))return;
  if(before.persistent_areas)throw new Error('Persistent ownership must retire through Save & Menu');
  await page.keyboard.press('F2');
  await page.waitForFunction(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn')||
    window.cybersand?.controls?.some(item=>item.text==='Return without saving'&&!item.disabled),
    null,{timeout:remaining(),polling:100});
  const pending=await page.evaluate(()=>window.cybersand);
  const confirmed=!pending.scene?.endsWith('feature_launcher.tscn');
  if(confirmed)await clickControl(/^Return without saving$/);
  await page.waitForFunction(()=>window.cybersand?.scene?.endsWith('feature_launcher.tscn'),
    null,{timeout:remaining(),polling:100});
  report.ordinary_navigation||=[];
  report.ordinary_navigation.push({label,from_scene:before.scene,confirmed_discard:confirmed,
    elapsed_ms:performance.now()-started,budget_ms:90000,
    scope:'Ordinary F2 and explicit current Workbench discard confirmation. Persistent Save & Menu is a separate transaction route.'});
}
