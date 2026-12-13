import {readFileSync} from 'node:fs';
import {createHash} from 'node:crypto';
import {runModernFeatureScenarios,runMaterialAuditionScenario,runAdvancedFeatureScenarios} from './modern_feature_scenarios.mjs';
const scenarioSha256=createHash('sha256').update(readFileSync(new URL(import.meta.url))).digest('hex');
const EXCLUDED={
  mechanical_actors:'Unsupported by this cellular-only producer; original Rapier progression scenarios remain separate and unchanged.',
  strata_actor_examples:'Original examples include a physical Midge and are not substituted by a decorative-only pass.',
  external_model_provider:'Unavailable in the browser; offline host-authored examples do not qualify a provider or model creativity.',
  whole_desktop_parity:'Not claimed by these bounded capability cases.'
};
function scope(report,text){report.qualification_scope=text+(report.core_interaction?.omitted?'; basic interaction explicitly omitted':'');}
export async function prepareCellular(context,kind){
  const {page,report,deadline,clickControl,setPaused,snapshot,check}=context;
  await setPaused(true);
  const before=await snapshot(kind+'-cellular-owner');
  check(kind+'-source-capabilities-and-native-owner',before.capabilities?.native_available===true&&
    before.capabilities?.rapier_available===false&&before.native?.backend==='native-phased'&&
    !before.native.failed&&before.native.paused&&before.main_paused,
    {capabilities:before.capabilities,native:before.native});
  report.cellular_case={schema:'cybersand-web-cellular-capability-case-v1',kind,
    scenario_sha256:scenarioSha256,source_commit:report.build_info.source_commit,
    profile:report.build_info.profile,excluded_obligations:EXCLUDED,
    scope:'Ordinary current Workbench UI and actual native ownership. Original full-feature scenario predicates remain unchanged and are not reclassified by this case.'};
  let state=await page.evaluate(()=>window.cybersand);
  if(!state.controls?.some(item=>item.type==='Tab'&&item.text==='Tools & settings')){
    await clickControl(/^▸ Controls$/);
    await page.waitForFunction(()=>window.cybersand.controls?.some(item=>item.type==='Tab'&&item.text==='Tools & settings'),
      null,{timeout:Math.min(deadline(),30000)});
  }
  const frame=(await page.evaluate(()=>window.cybersand)).process_frames;
  await clickControl(/^Tools & settings$/);
  await page.waitForFunction(previous=>window.cybersand.process_frames>previous,
    frame,{timeout:Math.min(deadline(),30000)});
}
export async function runCellularArtScenario(context){
  await prepareCellular(context,'cellular-art');
  scope(context.report,'cellular-only-ordinary-direct-json-and-offline-art-native-authoring');
  // Reuse every original Direct JSON, bounded native focus, zero-write preview,
  // approved-stage readback and original traffic-download predicate verbatim.
  await runAdvancedFeatureScenarios({...context,cellularArtOnly:true});
}
export async function runCellularGeneratorScenario(context){
  await prepareCellular(context,'cellular-generator');
  scope(context.report,'cellular-only-ordinary-gen007-native-preview-install-and-progression');
  await runModernFeatureScenarios({...context,generatorOnly:true});
}
export async function runCellularMaterialsScenario(context){
  await prepareCellular(context,'cellular-materials');
  await runMaterialAuditionScenario(context);
  scope(context.report,'cellular-only-current-native-material-audition-and-original-profile-roundtrip');
}
