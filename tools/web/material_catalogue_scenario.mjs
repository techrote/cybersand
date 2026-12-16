import {sourceBoundPickerReceipt,materialPickerNavigation} from './material_catalogue_identity.mjs';

// This independent route retains the full source-bound picker predicate even
// when unrelated generator or advanced-authoring routes cannot be qualified.
// Input uses the ordinary Godot popup. Evaluation only reads the observer.
export async function runMaterialCatalogueScenario({page,report,deadline,
  clickControl,setPaused,snapshot,capture,check,setPhase}) {
  const limit=maximum=>({timeout:Math.min(deadline(),maximum)});
  const current=()=>page.evaluate(()=>window.cybersand);
  const findPicker=state=>state.controls?.find(item=>Array.isArray(item.options)&&
    Array.isArray(item.option_rows)&&item.options.some(label=>/ · 197$/.test(label))&&
    item.options.some(label=>/ · 0$/.test(label))&&!item.disabled);
  const escape=text=>text.replace(/[.*+?^${}()|[\]\\]/g,'\\$&');
  await setPaused(true);
  setPhase?.('material-catalogue-identity');
  await page.waitForFunction(()=>window.cybersand.controls?.some(item=>
    Array.isArray(item.options)&&Array.isArray(item.option_rows)&&
    item.options.some(label=>/ · 197$/.test(label))&&
    item.options.some(label=>/ · 0$/.test(label))&&!item.disabled),null,limit(30000));
  const before=await current();
  const original=findPicker(before);
  const receipt=sourceBoundPickerReceipt(original,report.build_info);
  check('catalogue-complete-source-bound-popup',receipt.slots===198&&
    receipt.valid_ids.length===197&&!receipt.valid_ids.includes(10)&&
    receipt.selected_index>=0&&receipt.selected_id===before.workbench.brush_material,receipt);
  const evidence={schema:'cybersand-browser-material-catalogue-v1',...receipt,
    selected_cases:[],restored:false,
    scope:'Complete native-source identity and actual popup roles; real keyboard selection across every category boundary, with exact initial selection restored. This does not claim per-material native physics qualification.'};
  report.material_catalogue=evidence;

  async function select(id) {
    const state=await current(),item=findPicker(state);
    const observed=sourceBoundPickerReceipt(item,report.build_info);
    const target=observed.popup_mapping.find(row=>row.id===id);
    if(!target)throw new Error('Source-bound material target is not selectable: '+id);
    if(item.selected_id!==id) {
      const navigation=materialPickerNavigation(item,target.index);
      await clickControl(new RegExp('^'+escape(item.text)+'$'));
      for(let index=0;index<navigation.presses;index++)await page.keyboard.press(navigation.key);
      await page.keyboard.press('Enter');
      await page.waitForFunction(({path,index,id})=>window.cybersand.controls?.some(
        row=>row.path===path&&row.selected===index&&row.selected_id===id)&&
        window.cybersand.workbench?.brush_material===id,
        {path:item.path,index:target.index,id},limit(30000));
    }
    const selected=await current(),picker=findPicker(selected);
    check('catalogue-real-keyboard-native-id-'+id,picker.selected===target.index&&
      picker.selected_id===id&&selected.workbench.brush_material===id,
      {index:picker.selected,id:picker.selected_id,brush_material:selected.workbench.brush_material});
    return {index:picker.selected,id:picker.selected_id};
  }

  try {
    // Include both sides of the historical 132-slot boundary and every current
    // group boundary, the first botanical successor and the final material.
    for(const id of [0,1,2,3,131,132,139,150,157,161,166,167,197]) {
      setPhase?.('material-catalogue-select-'+id);
      evidence.selected_cases.push(await select(id));
    }
    await snapshot('material-catalogue-last-identity');
    await capture('material-catalogue-last-identity');
  } catch(error) {
    evidence.failure=error.stack||String(error);
    throw error;
  } finally {
    try {
      setPhase?.('material-catalogue-restore');
      await select(receipt.selected_id);
      const restored=await current(),picker=findPicker(restored);
      evidence.restored=picker.selected===receipt.selected_index&&
        picker.selected_id===receipt.selected_id&&restored.workbench.brush_material===receipt.selected_id;
      check('catalogue-exact-initial-selection-restored',evidence.restored,
        {index:picker.selected,id:picker.selected_id});
    } catch(error) {
      evidence.restore_failure=error.stack||String(error);
      if(!evidence.failure)throw error;
    }
  }
  const after=await current();
  check('catalogue-selection-preserves-paused-owner',after.main_paused&&after.native.paused&&
    !after.native.failed&&after.native.generation===before.native.generation&&
    after.native.tick===before.native.tick,{before:before.native,after:after.native});
  check('catalogue-all-boundary-cases-observed',evidence.selected_cases.length===13,
    {cases:evidence.selected_cases});
}
