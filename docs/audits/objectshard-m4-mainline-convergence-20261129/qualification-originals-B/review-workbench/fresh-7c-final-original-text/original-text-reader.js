// Pure original-text reader used in B's bounded review; never an application runner.
// Supply parseLosslessJson(original).parsed for both JSON inputs.

function parseLosslessJson(raw) {
 if(raw.includes('"$lossless_integer"'))throw Error("Reserved parser tag exists in original JSON");
 let i=0,out="",ints=0,floats=0,wide=[];
 while(i<raw.length) {
  const start=i;
  if(raw[i]==='"'){i++;while(i<raw.length){if(raw[i]==="\\"){i+=2;continue;}if(raw[i++]==='"')break;}out+=raw.slice(start,i);continue;}
  if(raw[i]==="-" || /[0-9]/.test(raw[i])) {
   const m=raw.slice(i).match(/^-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?/);
   if(!m)throw Error("Bad numeric token at "+i);
   const n=m[0];
   if(/[.eE]/.test(n)){floats++;out+=n;}else{
    ints++;const x=BigInt(n);
    if(x>BigInt(Number.MAX_SAFE_INTEGER)||x<BigInt(Number.MIN_SAFE_INTEGER)){wide.push(n);out+='{"$lossless_integer":'+JSON.stringify(n)+'}';} else out+=n;
   }
   i+=n.length;
  }else out+=raw[i++];
 }
 return {parsed:JSON.parse(out),numeric_audit:{integer_count:ints,float_count:floats,wide_integer_tokens:wide,encoding:"Safe integers remain numeric; unsafe integer lexemes retained exactly in tagged objects; original text preserved"}};
}

function reviewOriginalTexts(actor, identity, actorRaw) {
 const need=(b,s)=>{if(!b)throw Error(s);};
 const eq=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
 const ik=x=>{if(Number.isSafeInteger(x))return String(x);if(x&&typeof x==="object"&&Object.keys(x).length===1&&/^-?[0-9]+$/.test(x.$lossless_integer))return x.$lossless_integer;throw Error("Expected exact integer");};
 const scalar=(x,keys)=>Object.fromEntries(keys.map(k=>[k,ik(x[k])]));
 const source="7c247eb927c474c33d4fb7fd9e16697e3b959f67";
 need(actor.source_commit===source&&identity.source_commit===source,"Original source mismatch");
 need(actor.checks===225&&actor.failures.length===0&&identity.checks===88&&identity.failures.length===0,"Original result mismatch");
 const a=actor.evidence, i=identity.evidence;
 const fields=["owner","bridge","session","epoch","world_generation","step","completed_usec","manual_steps","m4_steps","m4_intervals","m4_owner","m4_replacements"];
 const before=a.paused_actor_boundary_before_apply, after=a.paused_actor_boundary_after_apply, rec=a.paused_actor_receipt;
 const wanted=scalar(rec,fields);
 for(const [name,row] of Object.entries({before_applied:before.applied,before_captured:before.captured,after_applied:after.applied,after_captured:after.captured})) {
  need(Object.keys(row).length===12,"Wrong scalar population "+name);need(eq(scalar(row,fields),wanted),"Scalar mismatch "+name);
 }
 const clocks={actor_tick:"step",manual_steps:"manual_steps",m4_steps:"m4_steps",m4_intervals:"m4_intervals",completed_usec:"completed_usec"};
 for(const b of [before,after])for(const [k,r]of Object.entries(clocks))need(ik(b[k])===wanted[r],"Current clock mismatch "+k);
 need(after.observed_usec>=before.observed_usec,"Pause observation order");
 const ridRows=a.paused_actor_rid_readbacks;
 need(ridRows.length===7&&Object.keys(rec.instances).length===7,"Wrong RID population");
 need(new Set(ridRows.map(x=>ik(x.rid))).size===7,"Duplicate RID");
 const poses=[];
 for(const [slot,actual]of ridRows.entries()){
  const row=rec.instances[ik(actual.instance_id)];
  need(row&&row.slot===slot&&ik(row.instance_id)===ik(actual.instance_id)&&ik(row.generation)===ik(actual.generation)&&ik(row.rid)===ik(actual.rid),"RID identity mismatch");
  need(ik(row.step)===wanted.step&&ik(row.completed_usec)===wanted.completed_usec,"Member completion mismatch");
  const tokens=row.pose.match(/[-+]?(?:[0-9]+(?:\.[0-9]+)?|\.[0-9]+)(?:[eE][-+]?[0-9]+)?/g);
  need(tokens?.length===6&&actual.transform.length===6,"Pose shape");
  const errors=tokens.map((t,n)=>Math.abs(Number(t)-actual.transform[n]));
  for(let n=0;n<6;n++){
   const tok=tokens[n],m=tok.match(/^[+-]?[0-9]+(?:\.([0-9]+))?(?:[eE]([+-]?[0-9]+))?$/);
   need(m&&Number.isFinite(actual.transform[n]),"Pose numeric framing");
   const halfLastDigit=0.5*Math.pow(10,Number(m[2]||0)-(m[1]?.length||0));
   need(errors[n]<=halfLastDigit+1e-10,"Serialized pose incompatible with its printed precision");
  }
  poses.push({instance_id:actual.instance_id,generation:actual.generation,rid:actual.rid,slot,max_basis_printing_difference:Math.max(...errors.slice(0,4)),max_origin_printing_difference:Math.max(...errors.slice(4))});
 }
 const lines=actorRaw.split(/\r?\n/);
 const originalPosePass=lines.filter(l=>l==="M4_WORKBENCH PASS: accepted paused actor pose equals independent real Rapier RID readback").length;
 const originalPickPass=lines.filter(l=>l==="M4_WORKBENCH PASS: a rendered actor part remains pickable beside detached structural material").length;
 need(originalPosePass===7&&originalPickPass===7&&!lines.some(l=>l.startsWith("M4_WORKBENCH FAIL")),"Original pose/pick outcomes");
 need(lines.filter(l=>l.startsWith("M4_WORKBENCH PASS:")).length===225,"Actor assertion-line census");
 for(const x of [a.before,a.after])need(x.material_publication.backend==="full"&&x.material_publication.full_image_slots===2,"Full publication policy");
 const edits=a.material_edits;
 need(edits.length===3,"Sand mutation population");
 const material=edits.map((e,n)=>{
  need(e.queue_admitted===true&&e.added_cells===13&&e.empty_footprint_cells===13&&e.visible_sand_cells===(n+1)*13,"Sand admission/count");
  need(e.in_flight_before.count===0&&e.in_flight_after.count===13&&e.in_flight_after.minimum_y<272,"Sand airborne witness");
  need(e.after.coherent===true&&e.after.visible_world_revision===e.after.uploaded_world_revision,"Displayed material identity");
  need(e.before.native_world_generation===e.after.native_world_generation&&e.before.uploaded_world_generation===e.after.uploaded_world_generation,"Material generation");
  need(e.after.native_world_revision>e.before.native_world_revision&&e.after.uploaded_world_revision>e.before.uploaded_world_revision&&e.after.uploaded_render_serial>e.before.uploaded_render_serial,"Independent native/upload progress");
  need(e.paint_state.legacy_busy===false&&e.paint_state.queued===false&&e.paint_state.executing===false,"Paint drain");
  need(e.coherent_observed_usec-e.queue_admitted_usec===e.admission_to_coherent_observation_usec,"Observation span");
  return {point:e.point,visible_sand_cells:e.visible_sand_cells,airborne_cells:e.in_flight_after.count,native_revision_before:e.before.native_world_revision,native_revision_after:e.after.native_world_revision,uploaded_revision_before:e.before.uploaded_world_revision,uploaded_revision_after:e.after.uploaded_world_revision,uploaded_serial:e.after.uploaded_render_serial,acknowledged_serial:e.after.render_acknowledged_serial,observed_span_usec:e.admission_to_coherent_observation_usec};
 });
 need(a.actor_observation_scope==="actual submitted frame and picking"&&a.actor_observations.invalid_frames===0,"Actor authority");
 need(a.display_coherence.incoherent_observations===0&&a.display_coherence.foreign_draw_callbacks===0&&a.display_coherence.draw_observations>0,"Original renderer observations");
 need(a.inventory_witnesses.length===1,"Actor inventory count");
 const actorInventory=a.inventory_witnesses[0];
 need(actorInventory.raw_world_material_counts[2]===39&&actorInventory.total_material_counts[2]===39&&actorInventory.total_material_counts[7]===2184&&actorInventory.total_material_counts[43]===2232,"Actor reported inventory totals");
 const lifetime=["port_generation","world_generation","session","world_incarnation","owner_epoch","shard_session","transport_generation"];
 const prior=i.previous_completion,retired=i.after_retirement,pre=i.before_press,press=i.after_press,release=i.after_release,done=i.after_real_completion,final=i.final;
 need(prior.last_presented_action===1&&retired.last_presented_action===0&&retired.current_identity.port_generation>prior.current_identity.port_generation,"Lifetime latch retirement");
 need(Object.keys(retired.diagnostic_identity).length===0&&Object.keys(retired.editing.counts).length===0&&Object.keys(retired.last_native_delivery).length===0,"Retired diagnostic state");
 need(!eq(pre.current_identity,pre.diagnostic_identity)&&pre.bench_processing===false,"Authentic stale child boundary");
 need(eq(scalar(press.current_identity,lifetime),scalar(press.diagnostic_identity,lifetime))&&eq(press.current_identity,press.editing.identity),"Input identity sync");
 need(press.editing.epoch>pre.editing.epoch&&press.editing.epoch===final.editing.epoch,"Diagnostic epoch");
 need(press.editing.counts.attempt===1&&press.editing.counts.admitted===1&&press.pending_count===1&&press.editing.pending["2"]?.status==="admitted_awaiting_receipt","Genuine bounded admission");
 need(press.last_presented_action===0&&release.last_presented_action===0&&release.pending_count===1,"Pending action not falsely completed");
 need(press.bench_processing===false&&release.bench_processing===false&&done.bench_processing===true,"Controlled callback order");
 const eventKinds=["attempt","admitted","cancel","receipt","presented"];
 need(eq(final.editing.recent.map(x=>x.kind),eventKinds),"Event chronology");
 for(const [n,e]of final.editing.recent.entries())need(e.sequence===n+1&&e.epoch===press.editing.epoch&&(n===0||e.time_usec>=final.editing.recent[n-1].time_usec),"Event epoch/time");
 for(const k of eventKinds)need(final.editing.counts[k]===1,"Event counted once");
 need(final.editing.recent[2].status==="future_admission_cancelled"&&final.editing.recent[2].detail.pending===1,"Release only cancels future admission");
 need(Object.keys(final.editing.pending).length===0&&final.pending_count===0&&final.last_presented_action===2,"New terminal latch");
 need(final.results.length===2&&final.results[0].action_id===1&&final.results[0].port_generation===4,"Retained old result remains old");
 const owned=final.results.filter(r=>r.port_generation===final.current_identity.port_generation);
 need(owned.length===1&&owned[0].action_id===2&&owned[0].ok===true&&owned[0].outcome==="Applied","Exact current result");
 const native=owned[0].native_receipt;
 for(const k of lifetime)need(ik(native[k])===ik(final.current_identity[k]),"Native lifetime mismatch "+k);
 need(eq(native.native_instance_id,final.capabilities.native_instance_id)&&eq(native.native_instance_id,final.last_native_delivery.native_instance_id),"Native handle identity");
 for(const k of ["requested_cells","unique_cells","eligible_cells","changed_cells","removed_cells"])need(native[k]===46,"Native debit "+k);
 need(native.domain==="terrain"&&native.atomicity==="one_owner"&&native.changed_owners===1&&native.geometry_rebuilds===0&&native.replayed===false&&native.partial===false,"Native execution scope");
 need(native.transaction_id===1&&final.publication.next_transaction>native.transaction_id,"Later transaction fence");
 for(const k of lifetime)if(k!=="port_generation")need(ik(final.publication[k])===ik(final.current_identity[k]),"Visible owner "+k);
 need(final.physics_ready===true&&final.coherent===true&&final.port_latest_edit_presented===true,"Independent readiness/publication");
 need(final.uploaded_world_generation===5&&final.uploaded_world_revision===7&&final.uploaded_render_serial===7&&final.publication.world_revision===7&&final.publication.render_serial===7,"Installed/visible upload identity");
 for(const s of [pre,press,release,done,final])need(s.paused===true&&s.native_tick===2&&s.physical_steps===8&&s.physical_intervals===2,"Paused native/Rapier clocks");
 const expected=[];
 for(let y=452;y<=464;y++)for(let x=158;x<=170;x++){
  if((x-164)**2+(y-458)**2>36)continue;
  if((x>=162&&x<166&&y>=452&&y<464)||y>=464)expected.push(`(${x}, ${y})`);
 }
 need(expected.length===46&&eq(native.terrain_changed_cells,expected)&&eq(native.source_terrain_cells,expected)&&new Set(expected).size===46,"Exact authored Wall brush footprint");
 const beforeInv=i.before_inventory,afterInv=i.after_inventory;
 need(i.inventory_witnesses.length===2&&eq(i.inventory_witnesses[0],beforeInv)&&eq(i.inventory_witnesses[1],afterInv),"Two original inventory references");
 need(beforeInv.raw_world_material_counts[1]===27408&&afterInv.raw_world_material_counts[1]===27362&&beforeInv.raw_world_material_counts[7]===576&&afterInv.raw_world_material_counts[7]===576,"Reported raw inventory debit");
 need(afterInv.raw_world_material_counts[0]-beforeInv.raw_world_material_counts[0]===46,"Reported empty-cell increase");
 for(let n=2;n<256;n++)need(beforeInv.raw_world_material_counts[n]===afterInv.raw_world_material_counts[n],"No other reported material debit");
 for(const [inv,s] of [[beforeInv,pre],[afterInv,final]]) {
  need(inv.raw_grid.bytes===262144&&inv.rendered_grid.bytes===524288&&inv.owned_inventory.length===0&&inv.presentation_projection_mismatches.length===0,"Inventory framing");
  need(inv.water.parcel_count===0&&inv.water.raw_parcels_float64.bytes===0&&inv.water.raw_parcels_float64.sha256==="e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855","Authentic empty parcel witness");
  for(const k of ["world_generation","world_revision","publication_sequence","tick","next_transaction","session","owner_epoch","shard_session","world_incarnation","transport_generation"])need(eq(inv.source[k],s.publication[k]),"Inventory/publication identity "+k);
 }
 need(final.message.includes("presented.")&&!final.message.includes("presentation pending"),"Final owner status");
 need(i.pointer_events===4&&i.display_coherence.draw_observations===0&&i.display_coherence.incoherent_observations===0,"Headless input observation scope");
 return {
  status:"passed_bounded_original_text_review",
  actor:{
   original_assertions:225,original_failures:0,scope:actor.scope,
   paused:{already_current_before:true,exact_scalar_count:12,exact_identity:wanted,observed_gap_usec:after.observed_usec-before.observed_usec,actor_manual_m4_counters_and_completion_unchanged:true,native_world_tick_between_these_two_boundary_samples:"not separately sampled"},
   seven_parts:poses,original_engine_pose_assertions_passed:originalPosePass,original_rendered_pick_assertions_passed:originalPickPass,
   pose_limit:"Exact RID/generation/integer identities; rounded pose strings agree with direct numeric arrays within their printed precision. The original engine is_equal_approx oracle passed; this is not binary-identical live transform recovery.",
   observation_summary:a.actor_observations,display_coherence:a.display_coherence,
   material_publication:{backend:"full",slots:2,edits:material,reported_raw_sand:39,reported_total_sand:39,reported_total_wood:2184,reported_total_brick:2232,native_structural_owners:actorInventory.owned_inventory.length,
    limit:"Observed queue-to-coherent-publication wall spans, not native service/GPU/monitor latency. Independent native and upload advances are required; asynchronous render ACK is not required equal to the installed serial."}
  },
  input_identity:{
   original_assertions:88,original_failures:0,scope:identity.scope,
   input_route:"Real InputEventMouseButton objects emitted to the connected production world_view.gui_input signal; controlled headless geometry, not OS input dispatch or graphical acceptance",
   prior_action:prior.last_presented_action,retired_latch:retired.last_presented_action,new_action:final.last_presented_action,old_port_generation:prior.current_identity.port_generation,new_port_generation:final.current_identity.port_generation,
   stale_before:{current:pre.current_identity,diagnostic:pre.diagnostic_identity,bench_processing:pre.bench_processing},
   current_after_press:press.current_identity,diagnostic_epoch_before:pre.editing.epoch,diagnostic_epoch_after:press.editing.epoch,
   chronology:final.editing.recent.map(e=>({kind:e.kind,sequence:e.sequence,epoch:e.epoch,time_usec:e.time_usec,action_id:e.detail.action_id??null,status:e.status})),
   release_scope:"PointerReleased cancels future admission while the already admitted transaction remains pending; it does not cancel or fabricate its native result.",
   current_result:{action_id:2,port_generation:5,transaction_id:1,outcome:"Applied",domain:"terrain",changed_cells:46,removed_cells:46,geometry_rebuilds:0,publication_next_transaction:2,world_generation:5,world_revision:7,render_serial:7,exact_authored_brush_wall_coordinates:46},
   unchanged_paused_clocks:{native_tick:2,physical_steps:8,physical_intervals:2},
   reported_inventory_debit:{wall_before:27408,wall_after:27362,wood_before:576,wood_after:576,empty_increase:46,owners:0,parcels:0,before_raw:beforeInv.raw_grid,after_raw:afterInv.raw_grid,before_rendered:beforeInv.rendered_grid,after_rendered:afterInv.rendered_grid},
   raw_scope:"B checked the original receipt identities, material arithmetic and exact46 native coordinate list against the source-authored footprint. C/root separately decoded and counted the raw binary planes; B does not claim to have repeated that raw-byte census.",
   display_observations:i.display_coherence
  }
 };
}

export { parseLosslessJson, reviewOriginalTexts };
