// Independent original-data reader definitions. No network, application, compiler or native invocation.
// Functions accept the exact original bytes and independently admitted source/provider identities.
const k=[1116352408,1899447441,3049323471,3921009573,961987163,1508970993,2453635748,2870763221,3624381080,310598401,607225278,1426881987,1925078388,2162078206,2614888103,3248222580,3835390401,4022224774,264347078,604807628,770255983,1249150122,1555081692,1996064986,2554220882,2821834349,2952996808,3210313671,3336571891,3584528711,113926993,338241895,666307205,773529912,1294757372,1396182291,1695183700,1986661051,2177026350,2456956037,2730485921,2820302411,3259730800,3345764771,3516065817,3600352804,4094571909,275423344,430227734,506948616,659060556,883997877,958139571,1322822218,1537002063,1747873779,1955562222,2024104815,2227730452,2361852424,2428436474,2756734187,3204031479,3329325298];
function sha256Bytes(input){const n=input.length;if(n>33554432)throw Error("byte bound");const b=new Uint8Array((n+72)&~63);b.set(input);b[n]=128;for(let i=0;i<8;i++)b[b.length-1-i]=Math.floor(n*8/2**(8*i))&255;const h=[0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19],w=new Uint32Array(64),r=(x,n)=>(x>>>n)|(x<<(32-n));for(let p=0;p<b.length;p+=64){for(let j=0;j<16;j++){let t=p+j*4;w[j]=((b[t]<<24)|(b[t+1]<<16)|(b[t+2]<<8)|b[t+3])>>>0;}for(let j=16;j<64;j++){let x=w[j-15],y=w[j-2];w[j]=(w[j-16]+(r(x,7)^r(x,18)^(x>>>3))+w[j-7]+(r(y,17)^r(y,19)^(y>>>10)))>>>0;}let[a,c,d,e,f,g,i,j]=h;for(let q=0;q<64;q++){const t1=(j+(r(f,6)^r(f,11)^r(f,25))+((f&g)^(~f&i))+k[q]+w[q])>>>0,t2=((r(a,2)^r(a,13)^r(a,22))+((a&c)^(a&d)^(c&d)))>>>0;j=i;i=g;g=f;f=(e+t1)>>>0;e=d;d=c;c=a;a=(t1+t2)>>>0;}const v=[a,c,d,e,f,g,i,j];for(let q=0;q<8;q++)h[q]=(h[q]+v[q])>>>0;}return h.map(x=>x.toString(16).padStart(8,"0")).join("");}

function utf8(s){const a=[];for(let i=0;i<s.length;i++){let c=s.charCodeAt(i);if(c>=0xd800&&c<=0xdbff){const d=s.charCodeAt(++i);if(!(d>=0xdc00&&d<=0xdfff))throw Error("Unpaired surrogate");c=0x10000+((c-0xd800)<<10)+d-0xdc00;}else if(c>=0xdc00&&c<=0xdfff)throw Error("Unpaired surrogate");if(c<128)a.push(c);else if(c<2048)a.push(0xc0|(c>>6),0x80|(c&63));else if(c<65536)a.push(0xe0|(c>>12),0x80|((c>>6)&63),0x80|(c&63));else a.push(0xf0|(c>>18),0x80|((c>>12)&63),0x80|((c>>6)&63),0x80|(c&63));}return new Uint8Array(a);}

function decodeBase64Strict(value, maximum=3072) {
  if(typeof value!=="string" || value.length%4!==0 || value.length>4*Math.ceil(maximum/3)) throw Error("Invalid bounded base64 shape");
  const alphabet="ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
  let out=[]; 
  for(let i=0;i<value.length;i+=4){
    const q=value.slice(i,i+4), v=[];
    for(let j=0;j<4;j++) v.push(q[j]==="="? -1:alphabet.indexOf(q[j]));
    if(v[0]<0||v[1]<0||v[2]<-1||v[3]<-1||((v[2]===-1||v[3]===-1)&&i+4!==value.length))throw Error("Invalid base64 symbol/padding");
    if(v[2]===-1){if(q.slice(2)!=="=="||(v[1]&15)!==0)throw Error("Noncanonical base64 padding");out.push((v[0]<<2)|(v[1]>>4));}
    else if(v[3]===-1){if(q[3]!=="="||(v[2]&3)!==0)throw Error("Noncanonical base64 padding");out.push((v[0]<<2)|(v[1]>>4),((v[1]&15)<<4)|(v[2]>>2));}
    else out.push((v[0]<<2)|(v[1]>>4),((v[1]&15)<<4)|(v[2]>>2),((v[2]&3)<<6)|v[3]);
  }
  if(out.length>maximum)throw Error("Decoded byte bound");
  return Uint8Array.from(out);
}

function decodeUTF8Strict(bytes){
 let s="";
 for(let i=0;i<bytes.length;){
  let a=bytes[i++], cp,n;
  if(a<=0x7f){s+=String.fromCharCode(a);continue;}
  if(a>=0xc2&&a<=0xdf){cp=a&31;n=1;}
  else if(a>=0xe0&&a<=0xef){cp=a&15;n=2;}
  else if(a>=0xf0&&a<=0xf4){cp=a&7;n=3;}
  else throw Error("Invalid UTF8 lead");
  if(i+n>bytes.length)throw Error("Truncated UTF8");
  for(let j=0;j<n;j++){const c=bytes[i++];if(c<0x80||c>0xbf)throw Error("Invalid UTF8 continuation");cp=(cp<<6)|(c&63);}
  if((n===1&&cp<0x80)||(n===2&&cp<0x800)||(n===3&&cp<0x10000)||cp>0x10ffff||(cp>=0xd800&&cp<=0xdfff))throw Error("Noncanonical UTF8 scalar");
  s+=String.fromCodePoint(cp);
 }
 return s;
}

function parseJSONLosslessInteger(text){
 if(typeof text!=="string")throw Error("Text required");
 let output="",i=0;
 while(i<text.length){
   if(text[i]==='"'){let start=i++;let closed=false;while(i<text.length){const c=text[i++];if(c==="\\"){i++;continue;}if(c==='"'){closed=true;break;}}
     if(!closed)throw Error("Unterminated JSON string");output+=text.slice(start,i);continue;}
   if(text[i]==="-"||(text[i]>="0"&&text[i]<="9")){
     const m=/^-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?/.exec(text.slice(i));if(!m)throw Error("Invalid JSON number");
     const raw=m[0];i+=raw.length;
     if(!/[.eE]/.test(raw)&&!Number.isSafeInteger(Number(raw)))output+='{"$exact_integer":'+JSON.stringify(raw)+'}';else output+=raw;
     continue;
   }
   output+=text[i++];
 }
 return JSON.parse(output);
}

function decodeZeroRun32LE(encoded, originalLength) {
 if(!(encoded instanceof Uint8Array))throw Error("encoded bytes required");
 if(!Number.isSafeInteger(originalLength)||originalLength<0||originalLength>2*1024*1024)throw Error("decoded length outside bound");
 if(encoded.length>2*1024*1024)throw Error("encoded length outside bound");
 const output=new Uint8Array(originalLength);let inputAt=0,outputAt=0;
 while(inputAt<encoded.length){
   const byte=encoded[inputAt++];
   if(byte!==0){if(outputAt>=originalLength)throw Error("literal overruns original");output[outputAt++]=byte;continue;}
   if(inputAt+4>encoded.length)throw Error("truncated zero token");
   const run=(encoded[inputAt]+encoded[inputAt+1]*256+encoded[inputAt+2]*65536+encoded[inputAt+3]*16777216);
   inputAt+=4;
   if(run===0)throw Error("zero length run");
   if(run>originalLength-outputAt)throw Error("zero run overruns original");
   outputAt+=run;
 }
 if(outputAt!==originalLength)throw Error("decoded original is short");
 return output;
}

function admitBoundedTransportFrame(log, expected, sha256Bytes, utf8, decodeBase64Strict) {
 if(typeof log!=="string" || typeof expected!=="object")throw Error("Missing original log/expected identity");
 const prefix="OBJECTSHARD_ORIGINAL_BYTE_TRANSPORT ";
 const parsed=[],frameLines=[],terminal=[];
 const strip=line=>line.replace(/^\uFEFF/,"").replace(/^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?Z /,"").replace(/\r$/,"");
 const lines=log.split("\n");
 for(let i=0;i<lines.length;i++){
  const clean=strip(lines[i]);
  if(clean.startsWith(prefix)){
   const json=clean.slice(prefix.length),value=JSON.parse(json);
   if(!value||typeof value!=="object"||Array.isArray(value))throw Error("Nonobject transport record");
   parsed.push({line:i+1,value});frameLines.push(clean);
  }else if(clean.includes(prefix))throw Error("Unexpected relay prefix position");
  if(clean.startsWith("{")){
   try{const x=JSON.parse(clean);if(x&&x.schema==="objectshard-original-byte-transport-result-v1")terminal.push(x);}catch{}
  }
 }
 if(parsed.length<2)throw Error("No complete original transport frame");
 const first=parsed[0].value,last=parsed[parsed.length-1].value;
 if(first.kind!=="begin"||last.kind!=="complete")throw Error("Missing unique frame boundary");
 if(!Number.isSafeInteger(first.bytes)||first.bytes<=0||
    first.bytes>(expected.transport_kind==="manifest"?196608:262144))throw Error("Frame payload bounds");
 if(typeof first.sha256!=="string"||!/^[0-9a-f]{64}$/.test(first.sha256))throw Error("Invalid frame hash");
 const chunks=Math.ceil(first.bytes/3072);
 if(parsed.length!==chunks+2||last.chunks!==chunks)throw Error("Incomplete/duplicate frame population");
 const bindingKeys=["transport_kind","observer_source","observer_run_id","observer_run_attempt",
  "manifest_sha256","segment_count","original_observer_artifact_sha256","original_proof_sha256"];
 for(const key of bindingKeys){
  if(first[key]!==expected[key]||last[key]!==expected[key])throw Error("Frame binding differs: "+key);
 }
 for(const key of ["bytes","sha256"]){if(last[key]!==first[key])throw Error("Frame footer differs: "+key);}
 if(expected.transport_kind==="segment"){
  for(const key of ["segment_number","global_encoded_offset","prepared_artifact_sha256"]){
   if(first[key]!==expected[key]||last[key]!==expected[key])throw Error("Segment binding differs: "+key);
  }
  if(first.bytes!==expected.bytes||first.sha256!==expected.sha256)throw Error("Segment manifest bytes/hash differ");
 }else if(first.sha256!==expected.manifest_sha256)throw Error("Manifest frame hash differs");
 const raw=new Uint8Array(first.bytes);let at=0;
 for(let n=0;n<chunks;n++){
  const x=parsed[n+1].value,want=Math.min(3072,first.bytes-at);
  if(x.kind!=="chunk"||x.transport_kind!==expected.transport_kind||x.number!==n||x.offset!==at||
     x.bytes!==want||x.manifest_sha256!==expected.manifest_sha256||
     x.segment_number!==(expected.transport_kind==="segment"?expected.segment_number:null)||
     x.global_encoded_offset!==(expected.global_encoded_offset||0)+at)
   throw Error("Chunk order/shape/global binding differs");
  const block=decodeBase64Strict(x.base64,3072);
  if(block.length!==want||sha256Bytes(block)!==x.sha256)throw Error("Chunk bytes/hash differ");
  raw.set(block,at);at+=block.length;
 }
 if(at!==first.bytes||sha256Bytes(raw)!==first.sha256)throw Error("Complete frame hash differs");
 const frameRaw=utf8(frameLines.join("\n")+"\n");
 if(frameRaw.length>524288)throw Error("Complete frame exceeds fixed ASCII limit");
 if(terminal.length!==1)throw Error("Missing/ambiguous original transport terminal result");
 const state=terminal[0],mode=expected.transport_kind==="manifest"?"prepare":"segment";
 if(state.mode!==mode||state.status!==(mode==="prepare"?"transport_prepared":"transport_segment_relayed")||
    state.manifest_sha256!==expected.manifest_sha256||
    state.new_application_execution!==false||state.new_semantic_reader_execution!==false||
    state.new_native_or_compiler_execution!==false||state.application_requalification!==false||
    state.original_source!=="45bf21a220f4aeb3de8fb0d43ddec5214220118a")
  throw Error("Original terminal scope differs");
 if(mode==="prepare"){
  if(state.segments!==expected.segment_count||state.selected_inventories!==10||state.selected_pngs!==7)
   throw Error("Prepare terminal population differs");
 }else if(state.segment_number!==expected.segment_number||state.encoded_bytes!==first.bytes||
    state.encoded_sha256!==first.sha256)throw Error("Segment terminal bytes differ");
 if(state.relay_ascii_bytes!==frameRaw.length)throw Error("Frame ASCII byte count differs");
 return {raw,review:{scope:"Original bounded transport log only; semantic/original decoded-byte review remains separate",
  log_utf8_bytes:utf8(log).length,log_sha256:sha256Bytes(utf8(log)),
  first_relay_line:parsed[0].line,last_relay_line:parsed[parsed.length-1].line,
  frame_ascii_bytes:frameRaw.length,frame_ascii_sha256:sha256Bytes(frameRaw),
  payload_bytes:raw.length,payload_sha256:first.sha256,chunks,terminal:state,
  required_external_provider_gate:"Prepare and every declared segment must independently be terminal natural-zero/provider success at the exact observer source/run/attempt"}};
}

function canonicalTransportJSON(value){
 if(Array.isArray(value))return "["+value.map(canonicalTransportJSON).join(",")+"]";
 if(value&&typeof value==="object")return "{"+Object.keys(value).sort().map(k=>JSON.stringify(k)+":"+canonicalTransportJSON(value[k])).join(",")+"}";
 return JSON.stringify(value);
}
function validateTransportManifestIndependent(m,known){
 const must=(x,s)=>{if(!x)throw Error(s);};
 const hex=x=>typeof x==="string"&&/^[0-9a-f]{64}$/.test(x);
 const same=(a,b)=>canonicalTransportJSON(a)===canonicalTransportJSON(b);
 must(m.schema==="objectshard-original-byte-transport-manifest-v1","schema");
 must(m.observer_source===known.source&&m.observer_run_id===46337130023&&m.observer_run_attempt===1&&m.observer_parent===known.parent,"current identity");
 must(same(m.source_files,known.source_files),"committed source identities");
 must(m.original_observer_source==="45bf21a220f4aeb3de8fb0d43ddec5214220118a"&&m.original_observer_run===46332659266&&m.original_observer_job===141565813842,"original observer");
 must(same(m.original_observer_artifact,known.original_artifact)&&same(m.original_proof_artifact,known.original_proof),"original artifacts");
 must(m.application_source==="7c247eb927c474c33d4fb7fd9e16697e3b959f67"&&m.application_tree==="0ec5027547e506010ce4da909b4dcbeb4a87a594","original application");
 must(m.new_application_execution===false&&m.new_semantic_reader_execution===false,"scope");
 must(Array.isArray(m.files)&&m.files.length===m.file_count&&m.file_count>=45&&m.file_count<=202,"file population");
 must(Array.isArray(m.segments)&&m.segments.length===m.segment_count&&m.segment_count>0&&m.segment_count<=100,"segment population");
 const paths=new Set();let off=0,total=0,empty=0,compressed=0;
 for(let i=0;i<m.files.length;i++){
  const f=m.files[i];must(f.file_number===i&&typeof f.path==="string"&&!f.path.startsWith("/")&&!f.path.includes("\\")&&!/[\u0000-\u001f]/.test(f.path)&&f.path.split("/").every(x=>x&&![".",".."].includes(x)&&!x.includes(":")),"file number/path");
  must(!paths.has(f.path.toLowerCase()),"duplicate path");paths.add(f.path.toLowerCase());
  must(Number.isSafeInteger(f.original_bytes)&&f.original_bytes>=0&&f.original_bytes<=2097152&&Number.isSafeInteger(f.encoded_bytes)&&f.encoded_bytes>=0&&f.encoded_bytes<=f.original_bytes&&f.encoded_offset===off,"file bounds/offset");
  must(Number.isSafeInteger(f.zip_crc32)&&f.zip_crc32>=0&&f.zip_crc32<=0xffffffff&&hex(f.original_sha256)&&hex(f.encoded_sha256),"file hashes/CRC");
  if(f.codec==="raw-v1")must(f.encoded_bytes===f.original_bytes&&f.encoded_sha256===f.original_sha256,"raw identity");
  else {must(f.codec==="zero-run32le-v1"&&f.encoded_bytes<f.original_bytes,"compressed identity");compressed++;}
  if(f.original_bytes===0){empty++;must(f.codec==="raw-v1"&&f.zip_crc32===0,"empty identity");}
  off+=f.encoded_bytes;total+=f.original_bytes;must(off<=26214400&&total<=26214400,"global allocation bound");
  if(i<2)must(f.path===["records/observer-report.json","records/original-relay-selection.json"][i]&&f.original_bytes<=524288&&f.origin==="unchanged original45bf artifact member","original metadata");
  else must(f.origin==="unchanged original7c proof member inside original45bf artifact"&&f.original_selection_row?.path===f.path&&f.original_selection_row?.bytes===f.original_bytes&&f.original_selection_row?.sha256===f.original_sha256,"original selection row");
 }
 must(off===m.encoded_bytes&&total===m.all_original_bytes&&hex(m.encoded_sha256)&&hex(m.all_original_concatenated_sha256),"whole sizes/hash");
 must(m.files[0].original_sha256===m.original_report_sha256&&m.files[1].original_sha256===m.original_selection_sha256,"metadata digest binding");
 must(m.original_selection.file_count===m.file_count-2&&m.original_selection.inventory_count===10&&m.original_selection.png_count===7&&m.original_selection.bytes===total-m.files[0].original_bytes-m.files[1].original_bytes&&m.original_selection.bytes<=25165824,"selected denominator");
 let segOff=0;
 for(let i=0;i<m.segments.length;i++){const s=m.segments[i];must(s.number===i&&s.path==="segments/"+String(i).padStart(3,"0")+".bin"&&s.encoded_offset===segOff&&Number.isSafeInteger(s.bytes)&&s.bytes>0&&s.bytes<=262144&&hex(s.sha256),"segment rows");must(i===m.segments.length-1||s.bytes===262144,"middle segment");segOff+=s.bytes;}
 must(segOff===off,"segment full coverage");
 must(same(m.limits,{original_file_bytes:2097152,selected_original_bytes:25165824,all_original_bytes:26214400,segment_encoded_bytes:262144,segment_count:100,relay_frame_ascii_bytes:524288,manifest_bytes:196608}),"fixed source limits");
 return {status:"passed",files:m.file_count,original_selected_files:m.original_selection.file_count,empty_files:empty,compressed_files:compressed,original_bytes:total,encoded_bytes:off,segments:m.segment_count,source_bound:true};
}
function originalCRC32(bytes){
 let crc=0xffffffff;
 const table=new Uint32Array(256);for(let i=0;i<256;i++){let c=i;for(let j=0;j<8;j++)c=(c&1)?(0xedb88320^(c>>>1)):(c>>>1);table[i]=c>>>0;}
 for(let i=0;i<bytes.length;i++)crc=table[(crc^bytes[i])&255]^(crc>>>8);
 return (crc^0xffffffff)>>>0;
}

function reduceTenOriginalInventories(groups, manifest, getOriginal){
 const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b);
 const must=(x,s)=>{if(!x)throw Error(s);};
 const caseNames={actor:"test_object_shard_mainline_actor_publication",live:"test_object_shard_mainline_live_publication",capacity:"test_object_shard_mainline_capacity",creative:"test_object_shard_m4_creative_constructions",identity:"test_object_shard_mainline_input_identity"};
 const want={actor:1,live:1,capacity:3,creative:3,identity:2},used=new Set(),results=[];
 const files=new Map(manifest.files.map(f=>[f.path,f]));
 for(const [group,inventories]of groups){
  must(inventories.length===want[group],"Inventory cardinality differs:"+group);
  for(let i=0;i<inventories.length;i++){
   const inv=inventories[i],prefix="inventory-"+String(i).padStart(3,"0")+"-",folder=caseNames[group]+"-artifacts",base="mainline-extracted/objectshard/"+folder+"/";
   must(inv.schema==="objectshard-m4-independent-inventory-v1","Raw schema");
   function read(ref,suffix,role,exact,cap){
    must(ref?.retained===true&&typeof ref.path==="string","Missing retained witness");
    const parts=ref.path.replace(/\\/g,"/").split("/");
    must(parts.at(-1)===prefix+suffix&&parts.at(-2)===folder&&parts.at(-3)==="objectshard"&&parts.at(-4)==="mainline-extracted"&&!parts.includes(".."),"Wrong native witness locator");
    const path=base+prefix+suffix,f=files.get(path);
    must(f&&f.original_selection_row?.role===role&&f.original_sha256===ref.sha256&&f.original_bytes===ref.bytes&&!used.has(path),"Original member/reference identity differs:"+path);
    must((exact===null||f.original_bytes===exact)&&f.original_bytes<=cap,"Original plane bound");
    const raw=getOriginal(f.file_number);must(raw.length===f.original_bytes,"Original bytes unavailable");used.add(path);return raw;
   }
   const raw=read(inv.raw_grid,"stored-materials.bin","original-stored-material-plane",262144,262144),rendered=read(inv.rendered_grid,"rendered-rg8.bin","original-RG8-material-plane",524288,524288);
   const counts=Array(256).fill(0);for(const m of raw)counts[m]++;
   must(same(counts,inv.raw_world_material_counts),"Raw grid census differs:"+group+i);
   const total=counts.slice();total[0]=0;const ownerIds=new Set(),ownerReports=[];
   must(Array.isArray(inv.owned_inventory)&&inv.owned_inventory.length<=16,"Owned count");
   for(const o of inv.owned_inventory){
    must(Number.isSafeInteger(o.id)&&o.id>0&&!ownerIds.has(o.id)&&Number.isSafeInteger(o.generation)&&o.generation>0&&Number.isSafeInteger(o.body_generation)&&o.body_generation>0,"Owner identity");ownerIds.add(o.id);
    const bytes=read(o.materials,"owner-"+o.id+"-materials.bin","original-owned-material-plane",null,262144),oc=Array(256).fill(0);
    for(const m of bytes){oc[m]++;if(m!==0)total[m]++;}
    must(oc[3]===0,"Owned Water custody violated");
    ownerReports.push({id:o.id,generation:o.generation,body_generation:o.body_generation,bytes:bytes.length,nonempty_material_counts:oc.map((n,m)=>[m,n]).filter(([m,n])=>m!==0&&n!==0)});
   }
   must(same(total,inv.total_material_counts),"Total independent material census differs:"+group+i);
   const water=inv.water;must(Number.isSafeInteger(water.parcel_count)&&water.parcel_count>=0,"Parcel integer count");
   const parcels=read(water.raw_parcels_float64,"parcels-float64.bin","original-parcel-float64-bytes",water.parcel_count*40,1048576);
   const view=new DataView(parcels.buffer,parcels.byteOffset,parcels.byteLength),projected=new Set();let quantity=0;
   for(let at=0;at<parcels.length;at+=40){
    const values=[];for(let j=0;j<5;j++)values.push(view.getFloat64(at+j*8,true));
    must(values.every(Number.isFinite)&&Number.isSafeInteger(values[4])&&values[4]>0,"Invalid exact native parcel");
    quantity+=values[4];must(Number.isSafeInteger(quantity),"Parcel quantity exceeds exact reader range");
    const x=Math.floor(values[0]),y=Math.floor(values[1]);if(x>=0&&y>=0&&x<512&&y<512&&raw[y*512+x]===0)projected.add(y*512+x);
   }
   const observed=water.raw_state_scan,ledger=water.native_ledger;
   for(const n of [observed.water_visible,observed.water_overfill,observed.water_integer,observed.water_cells,ledger.visible,ledger.overfill,ledger.ballistic,ledger.total,ledger.expected])must(Number.isSafeInteger(n)&&n>=0,"Invalid retained Water quantity");
   const waterTotal=observed.water_visible+observed.water_overfill+quantity;
   must(observed.tick===inv.source.tick&&observed.water_cells===counts[3]&&observed.water_integer===observed.water_visible+observed.water_overfill&&observed.water_visible===ledger.visible&&observed.water_overfill===ledger.overfill&&quantity===ledger.ballistic&&quantity===water.independent_parcel_quantity&&waterTotal===ledger.total&&waterTotal===ledger.expected&&waterTotal===water.independent_total_quantity&&projected.size===water.parcel_material_pixels,"Water owner quantities differ:"+group+i);
   let mismatches=0;for(let at=0;at<raw.length;at++)if(rendered[at*2]!== (projected.has(at)?3:raw[at]))mismatches++;
   must(mismatches===0&&Array.isArray(inv.presentation_projection_mismatches)&&inv.presentation_projection_mismatches.length===0,"RG8 material projection differs");
   results.push({group,index:i,source:inv.source,raw_sha256:inv.raw_grid.sha256,rendered_sha256:inv.rendered_grid.sha256,owned_count:ownerIds.size,owners:ownerReports,nonempty_world:counts.map((n,m)=>[m,n]).filter(([m,n])=>m!==0&&n!==0),nonempty_total:total.map((n,m)=>[m,n]).filter(([m,n])=>m!==0&&n!==0),parcel_count:water.parcel_count,parcel_quantity:quantity,water_total:waterTotal,projected_water_pixels:projected.size,material_projection_mismatches:mismatches});
  }
 }
 must(results.length===10,"Not all ten inventories");
 const originalRaw=manifest.files.filter(f=>f.original_selection_row&&/^original-(stored-material-plane|RG8-material-plane|owned-material-plane|parcel-float64-bytes)$/.test(f.original_selection_row.role));
 must(originalRaw.length===used.size&&originalRaw.every(x=>used.has(x.path)),"Selected raw population omitted");
 return {schema:"objectshard-ten-original-inventory-independent-reduction-v1",status:"passed",source:"7c247eb927c474c33d4fb7fd9e16697e3b959f67",inventory_count:results.length,raw_file_count:used.size,results,scope:"Original byte census and RG8 first-channel projection replay. Native-before/after live inspection guards remain original engine assertions; unavailable int32 state planes and bounded_maximum_parcels are not reconstructed. All ten actual parcel arrays are empty here, so no nonempty-water execution coverage is inferred."};
}

function reduceFreshPausedAndIdentity(actor,identity,manifest,getOriginal){
 const same=(a,b)=>JSON.stringify(a)===JSON.stringify(b),must=(x,s)=>{if(!x)throw Error(s);};
 const fields=["owner","session","epoch","bridge","m4_owner","m4_replacements","world_generation","step","manual_steps","m4_intervals","m4_steps","completed_usec"];
 const e=actor.evidence,b=e.paused_actor_boundary_before_apply,a=e.paused_actor_boundary_after_apply,r=e.paused_actor_receipt;
 must(actor.checks===225&&actor.failures.length===0&&actor.source_commit==="7c247eb927c474c33d4fb7fd9e16697e3b959f67","Actor original outcome");
 for(const f of fields){must(Object.hasOwn(r,f)&&same(a.captured[f],r[f])&&same(a.applied[f],r[f])&&same(b.captured[f],r[f])&&same(b.applied[f],r[f]),"Exact paused scalar differs:"+f);}
 for(const f of ["actor_tick","manual_steps","m4_intervals","m4_steps","completed_usec"])must(same(a[f],b[f]),"Sampled paused clock advanced:"+f);
 must(r.step===a.actor_tick&&r.manual_steps===a.manual_steps&&r.m4_intervals===a.m4_intervals&&r.m4_steps===a.m4_steps&&r.completed_usec===a.completed_usec,"Receipt sampled clock mismatch");
 const ridRows=e.paused_actor_rid_readbacks,instances=Object.values(r.instances);
 must(ridRows.length===7&&instances.length===7&&new Set(ridRows.map(x=>x.rid)).size===7,"RID population");
 const poses=[];
 for(const x of ridRows){
  const instance=r.instances[String(x.instance_id)];
  must(instance&&instance.instance_id===x.instance_id&&instance.rid===x.rid&&instance.generation===x.generation&&instance.step===r.step&&instance.completed_usec===r.completed_usec,"RID identity/fence mismatch");
  const numbers=instance.pose.match(/[-+]?(?:\d+\.\d*|\.\d+|\d+)(?:e[-+]?\d+)?/gi).map(Number);
  must(numbers.length===6&&x.transform.length===6&&x.transform.every(Number.isFinite),"Serialized pose shape");
  const difference=numbers.map((v,i)=>Math.abs(v-x.transform[i]));
  must(difference.slice(0,4).every(v=>v<=0.000001)&&difference.slice(4).every(v=>v<=0.0001),"Serialized rounded pose consistency");
  poses.push({instance_id:x.instance_id,rid:x.rid,generation:x.generation,maximum_basis_difference:Math.max(...difference.slice(0,4)),maximum_translation_difference:Math.max(...difference.slice(4))});
 }
 const material=e.material_edits;
 must(material.length===3,"Three actual Sand edits");
 const materialRows=material.map((x,i)=>{
  must(x.material===2&&x.added_cells===13&&x.empty_footprint_cells===13&&x.visible_sand_cells===13*(i+1)&&x.in_flight_before.count===0&&x.in_flight_after.count===13&&x.in_flight_after.minimum_y<x.in_flight_after.checkpoint_y_exclusive&&x.queue_admitted===true,"Actual airborne Sand content");
  must(x.after.coherent===true&&x.before.coherent===true&&x.after.native_world_revision>x.before.native_world_revision&&x.after.uploaded_world_revision>x.before.uploaded_world_revision&&x.after.uploaded_render_serial>x.before.uploaded_render_serial&&x.after.visible_world_revision===x.after.uploaded_world_revision,"Independent native/upload publication");
  must(x.paint_state.busy===false&&x.paint_state.executing===false&&x.paint_state.queued===false,"Paint drained");
  must(x.coherent_observed_usec-x.queue_admitted_usec===x.admission_to_coherent_observation_usec,"Observed Sand span");
  return {visible_sand_cells:x.visible_sand_cells,added:13,airborne_after:13,native_revision:x.after.native_world_revision,upload_revision:x.after.uploaded_world_revision,render_serial:x.after.uploaded_render_serial,ack_serial:x.after.render_acknowledged_serial,admission_to_coherent_observation_usec:x.admission_to_coherent_observation_usec};
 });
 const ie=identity.evidence,p=ie.previous_completion,retired=ie.after_retirement,before=ie.before_press,press=ie.after_press,release=ie.after_release,done=ie.after_real_completion,final=ie.final;
 must(identity.checks===88&&identity.failures.length===0&&identity.source_commit===actor.source_commit,"Input original outcome");
 must(p.last_presented_action===1&&retired.last_presented_action===0&&before.last_presented_action===0&&press.last_presented_action===0&&release.last_presented_action===0&&done.last_presented_action===2&&final.last_presented_action===2,"Previous completion/retirement/current latch sequence");
 const keys=["port_generation","session","owner_epoch","shard_session","transport_generation","world_generation","world_incarnation"];
 must(keys.length===Object.keys(before.current_identity).length&&!same(before.current_identity,before.diagnostic_identity),"Genuine stale pre-press diagnostic identity");
 must(before.bench_processing===false&&press.bench_processing===false&&release.bench_processing===false&&before.coherent===true,"Original GUI withholding control");
 for(const s of [press,release,done,final]){for(const k of keys)must(s.current_identity[k]===before.current_identity[k]&&s.diagnostic_identity[k]===s.current_identity[k],"Current diagnostic identity continuity:"+k);}
 for(const s of [before,press,release,done,final]){
  must(s.paused===true&&s.native_tick===before.native_tick&&s.physical_steps===before.physical_steps&&s.physical_intervals===before.physical_intervals,"Controlled edit advanced paused clocks");
 }
 must(press.pending_count===1&&release.pending_count===1&&done.pending_count===0&&final.pending_count===0,"Pending ownership");
 const expectedKinds=["attempt","admitted","cancel","receipt","presented"],events=done.editing.recent;
 must(events.length===5&&same(events.map(x=>x.kind),expectedKinds)&&same(events,final.editing.recent),"Complete unchanged current history");
 for(let i=0;i<events.length;i++){must(events[i].sequence===i+1&&events[i].epoch===done.editing.epoch&&Number.isSafeInteger(events[i].time_usec)&&(i===0||events[i].time_usec>=events[i-1].time_usec),"Event ordering");}
 for(const i of [1,3,4])must(events[i].detail.action_id===2,"Current action ID");
 must(same(press.editing.recent,events.slice(0,2))&&same(release.editing.recent,events.slice(0,3)),"Input history survives synchronization");
 for(const k of expectedKinds)must(done.editing.counts[k]===1&&final.editing.counts[k]===1,"Exactly one event:"+k);
 must(done.editing.events_dropped===0&&done.editing.foreign_events_ignored===0&&done.editing.pending_capacity_drops===0&&done.editing.pending_count===0,"Diagnostic drops/foreign/pending");
 const results=done.results.filter(x=>x.action_id===2);must(results.length===1,"Unique current applied result");const result=results[0],nr=result.native_receipt;
 must(result.ok===true&&result.outcome==="Applied"&&nr.accepted===true&&nr.ok===true&&nr.action_id===2&&nr.transaction_id===1&&nr.transaction===1&&nr.changed_cells===46&&nr.removed_cells===46&&nr.unique_cells===46&&nr.requested_cells===46&&nr.same_world===true&&nr.replayed===false,"Actual native debit");
 for(const k of keys)must(nr[k]===done.current_identity[k]&&done.last_native_delivery[k]===done.current_identity[k],"Native delivery current identity:"+k);
 must(same(nr.native_instance_id,done.last_native_delivery.native_instance_id)&&done.last_native_delivery.transaction_id===nr.transaction_id,"Exact native instance/transaction fence");
 must(done.publication.next_transaction===2&&done.publication.world_revision===nr.world_revision&&done.uploaded_world_revision===nr.world_revision&&done.uploaded_world_generation===nr.world_generation&&done.publication.publication_sequence===events[4].detail.publication_sequence&&done.port_latest_edit_presented===true&&/presented\./.test(done.message),"Actual installed presentation fence");
 must(same(ie.inventory_witnesses,[ie.before_inventory,ie.after_inventory]),"Original duplicated input inventory references");
 const files=new Map(manifest.files.map(f=>[f.path,f]));
 const base="mainline-extracted/objectshard/test_object_shard_mainline_input_identity-artifacts/";
 const get=s=>getOriginal(files.get(base+s).file_number);
 const raw0=get("inventory-000-stored-materials.bin"),raw1=get("inventory-001-stored-materials.bin");
 const changes=[];for(let i=0;i<raw0.length;i++)if(raw0[i]!==raw1[i])changes.push({x:i%512,y:Math.floor(i/512),before:raw0[i],after:raw1[i]});
 const coordinates=list=>list.map(x=>{const m=/^\((\d+), (\d+)\)$/.exec(x);must(m,"Native coordinate syntax");return Number(m[2])*512+Number(m[1]);}).sort((a,b)=>a-b);
 must(changes.length===46&&changes.every(x=>x.before===1&&x.after===0),"Raw exact46 Wall debit");
 const actual=changes.map(x=>x.y*512+x.x);
 must(same(actual,coordinates(nr.terrain_changed_cells))&&same(actual,coordinates(nr.source_terrain_cells))&&new Set(coordinates(nr.terrain_changed_cells)).size===46,"Actual raw/native coordinate equality");
 const inv0=ie.before_inventory.source,inv1=ie.after_inventory.source;
 for(const k of ["native_instance_id","owner_epoch","session","shard_session","transport_generation","world_generation","world_incarnation","tick"])must(same(inv0[k],inv1[k]),"Inventory changed owner/paused lifetime:"+k);
 must(inv1.next_transaction===inv0.next_transaction+1&&inv1.world_revision===inv0.world_revision+1&&inv1.publication_sequence===inv0.publication_sequence+1,"Raw actual owner publication advancement");
 for(const k of ["next_transaction","owner_epoch","publication_sequence","session","shard_session","tick","transport_generation","world_generation","world_incarnation","world_revision"])must(same(inv1[k],final.publication[k]),"Exact raw source/final publication field:"+k);
 must(same(inv1.native_instance_id,nr.native_instance_id),"Exact raw/current native instance");
 return {schema:"objectshard-fresh-paused-and-input-independent-reduction-v2",status:"passed",source:actor.source_commit,actor:{checks:225,scalar_field_count:12,scalar_fields:fields,captured_and_applied_already_equal_before:true,identity:Object.fromEntries(fields.map(k=>[k,r[k]])),observed_span_usec:a.observed_usec-b.observed_usec,unchanged_sampled_clocks:["actor_tick","manual_steps","m4_intervals","m4_steps","completed_usec"],rid_count:7,rid_checks:poses,pose_scope:"Exact IDs/generations/fences and consistency of the serialized rounded pose with numeric direct-RID readback. The engine's original Transform2D approximate-equality assertions remain separate; text does not reconstruct binary equality.",material_edits:materialRows},input:{checks:88,keys,current_identity:done.current_identity,previous_action:1,retirement_latch:0,current_action:2,transaction_id:1,event_history:events.map(x=>({kind:x.kind,sequence:x.sequence,epoch:x.epoch,time_usec:x.time_usec,action_id:x.detail.action_id??null})),paused_clocks:{native_tick:done.native_tick,physical_steps:done.physical_steps,physical_intervals:done.physical_intervals},changed_cells:46,changed_coordinates:changes,publication:done.publication,raw_before_source:inv0,raw_after_source:inv1,complete_history_preserved:true,scope:"Genuine prior completion and replacement lifetime, stale pre-press diagnostics synchronized by actual input, exact admitted action2 native receipt and presented publication. Monotonic port action IDs1→2; no ID-alias claim."}};
}

function reduceCapacityRawLifecycle(cap,manifest,get){
 const must=(v,s)=>{if(!v)throw Error(s);},names=new Map(manifest.files.map(f=>[f.path,f])),base="mainline-extracted/objectshard/test_object_shard_mainline_capacity-artifacts/";
 const plane=(i,s)=>get(names.get(base+"inventory-"+String(i).padStart(3,"0")+"-"+s).file_number);
 const owner0=plane(0,"owner-1-materials.bin"),owner1=plane(1,"owner-1-materials.bin"),diff=[];
 for(let i=0;i<owner0.length;i++)if(owner0[i]!==owner1[i])diff.push({cell:i,before:owner0[i],after:owner1[i]});
 const e=cap.evidence, inv=e.inventory_witnesses;
 must(cap.checks===339&&cap.failures.length===0&&diff.length===1&&diff[0].cell===e.after_edit.native_receipt.cell&&diff[0].before===7&&diff[0].after===0,"Capacity one-cell native debit");
 must(e.before_edit.material_count===1089&&e.after_edit.material_count===1088&&e.recovered.material_count===1088,"Capacity material conservation");
 const world0=plane(0,"stored-materials.bin"),world1=plane(1,"stored-materials.bin");must(world0.every((v,i)=>v===world1[i]),"Capacity split mutated terrain");
 for(let id=2;id<=16;id++){const a=plane(0,"owner-"+id+"-materials.bin"),b=plane(1,"owner-"+id+"-materials.bin");must(a.length===b.length&&a.every((v,i)=>v===b[i]),"Unrelated owner changed");}
 must(e.saturated.body_count===16&&e.saturated.fragment_refusals>0&&e.saturated.wait_condition_observed===true&&e.saturated.parent.split_pending===true&&e.saturated.parent.fragment_deferred===true,"Actual capacity deferral");
 must(e.reabsorption.body_count_at_observation===15&&e.reabsorption.donor_id===2&&e.reabsorption.receipt.applied===true&&e.reabsorption.receipt.world_committed===true&&e.reabsorption.receipt.same_world===true,"Reabsorption actual receipt");
 const ids=inv[2].owned_inventory.map(o=>o.id);must(ids.length===16&&!ids.includes(2)&&ids.includes(17),"Recovered inventory ownership");
 const newOwner=inv[2].owned_inventory.find(o=>o.id===17);must(newOwner.generation===2&&newOwner.body_generation===2&&e.recovered.child.id===17&&e.recovered.child.source_parent_id===1&&e.recovered.parent.split_pending===false,"New fragment generation");
 const donor=plane(1,"owner-2-materials.bin"),world2=plane(2,"stored-materials.bin");const donorWood=donor.reduce((n,v)=>n+(v===7),0),worldWood=world2.reduce((n,v)=>n+(v===7),0);
 must(donorWood===64&&worldWood===64&&inv[2].total_material_counts[7]===1088,"Exact donor-to-terrain quantity");
 const newPlane=plane(2,"owner-17-materials.bin"),recorded=JSON.parse(e.recovered.child.materials);
 must(newPlane.length===recorded.length&&newPlane.every((v,i)=>v===recorded[i]),"Exact recovered child material bytes");
 return {schema:"objectshard-fresh-capacity-three-state-raw-peer-v1",status:"passed",checks:339,initial_owned:16,saturated_owned:16,intermediate_reabsorbed_owned:15,recovered_owned:16,wood_totals:[1089,1088,1088],exact_changed_owner_cell:diff[0],unrelated_owners_unchanged:15,donor_id:2,donor_wood_to_world:64,new_fragment_id:17,new_generation:2,new_body_generation:2,original_split_deferral_observed:true,full_three_state_raw_inventory:true,scope:"Source-bound original three-state material and lifetime readback; no new simulation, unrecorded intermediate state or physical display acceptance."};
}
