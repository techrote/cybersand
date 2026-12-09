#!/usr/bin/env python3
"""Independent read-only verification of the returned a014 recovery artifact."""
from pathlib import Path
import hashlib, importlib.util, io, json, stat, sys, zipfile

ROOT=Path("/tmp/cybersand-completion003-landscape/final-recovery-a014")
SHARED=Path("/tmp/cybersand-completion003-publication/final-recovery-run48225549431")
SOURCE="a014e556119981074d8020ff8daaec6cb354a836"
TREE="11d4e73a4240155dd697a5d408202864c3c46c72"
EXPECTED=json.loads((ROOT/"expected.json").read_bytes())
PINS=EXPECTED["pins"]
def digest(data):return hashlib.sha256(data).hexdigest()
def file_digest(path):
    h=hashlib.sha256()
    with path.open("rb") as f:
        for part in iter(lambda:f.read(1048576),b""):h.update(part)
    return h.hexdigest()
def blob_digest(data):return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()
def require(test,message):
    if not test:raise ValueError(message)
def json_file(path):return json.loads(path.read_bytes())
module_path=ROOT/"support/pack_post_outage.py"
require(file_digest(module_path)=="504a7eb14b222f026bdb0aa35aba798b30ff818541310f11cfa89bcd2401c550","Original helper source")
spec=importlib.util.spec_from_file_location("original_recovery_helper",module_path)
mod=importlib.util.module_from_spec(spec);sys.modules[spec.name]=mod;spec.loader.exec_module(mod)

outer=SHARED/"original-provider.zip";delta=SHARED/"delta.zip";review_outer=SHARED/"reviewer-provider.zip"
outer_id={"bytes":outer.stat().st_size,"sha256":file_digest(outer)}
inner_id={"bytes":delta.stat().st_size,"sha256":file_digest(delta)}
review_id={"bytes":review_outer.stat().st_size,"sha256":file_digest(review_outer)}
require(outer_id=={"bytes":107469755,"sha256":"d9638241235274cff760c99efa3d9e6ac55a942e0e8caae4bb63683d80e340ac"},"Actual producer outer")
require(inner_id=={"bytes":107333925,"sha256":"0ca711fd54789cd710b7bac486796aab5d549a9d14d9e275150a581ef2dcfdbb"},"Actual inner delta")
require(review_id=={"bytes":152152,"sha256":"e77d83c4202b8aada9869b9e41801eecf9110fde17bcc71164fc62f0cd4799f1"},"Actual reviewer outer")
outer_members=[]
with zipfile.ZipFile(outer) as archive:
    require(sorted(archive.namelist())==["delta-manifest.sha256","delta.zip","producer-receipt.json"],"Producer outer exact population")
    for item in archive.infolist():
        h=hashlib.sha256();count=0
        with archive.open(item) as f:
            for part in iter(lambda:f.read(1048576),b""):h.update(part);count+=len(part)
        require(count==item.file_size,"Outer size")
        require(h.hexdigest()==file_digest(SHARED/item.filename),"Shared extraction differs from original outer")
        outer_members.append({"path":item.filename,"bytes":count,"sha256":h.hexdigest()})
review_members=[]
with zipfile.ZipFile(review_outer) as archive:
    require(len(archive.infolist())==8 and len(set(archive.namelist()))==8,"Reviewer exact population")
    for item in archive.infolist():
        require(Path(item.filename).name==item.filename,"Unexpected reviewer path")
        data=archive.read(item)
        require(data==(SHARED/"reviewer"/item.filename).read_bytes(),"Reviewer extraction differs")
        review_members.append({"path":item.filename,"bytes":len(data),"sha256":digest(data)})

producer=json_file(SHARED/"producer-receipt.json")
reviewer=json_file(SHARED/"reviewer/independent-review.json")
provider=json_file(SHARED/"reviewer/provider.json")
observer={"branch":PINS["workflow_branch"],"commit":SOURCE,"event":"push","run_attempt":1,"run_id":48225549431,"tree":TREE,"workflow_path":PINS["workflow_path"]}
for result in (producer,reviewer):
    require(result["status"]=="passed" and result["admission"] is False,"Literal returned status")
    require(result["observer"]==observer,"Actual observer/source")
    require(result["source_guard"]["commit"]==SOURCE and result["source_guard"]["tree"]==TREE,"Source guard")
require(producer["pins"]==PINS and producer["source_guard"]==reviewer["source_guard"],"Whole pin/source guard equality")
require(producer["delta_bytes"]==inner_id["bytes"] and producer["delta_sha256"]==inner_id["sha256"],"Producer inner seal")
require(reviewer["inner_bytes"]==inner_id["bytes"] and reviewer["inner_sha256"]==inner_id["sha256"],"Reviewer inner seal")
require(reviewer["outer_bytes"]==outer_id["bytes"] and reviewer["outer_sha256"]==outer_id["sha256"],"Reviewer provider seal")
require(reviewer["artifact_id"]==16247392394 and reviewer["producer_job_id"]==148036238226 and reviewer["producer_attempt"]==1,"Actual producer identity")
require(provider["run"]["id"]==48225549431 and provider["run"]["head_sha"]==SOURCE and provider["run"]["run_attempt"]==1,"Captured run identity")
require(provider["producer_job"]["id"]==148036238226 and provider["producer_job"]["conclusion"]=="success" and provider["producer_job"]["run_attempt"]==1,"Successful producer")
require(provider["artifact"]["id"]==16247392394 and provider["artifact"]["size_in_bytes"]==outer_id["bytes"] and provider["artifact"]["digest"]=="sha256:"+outer_id["sha256"],"Exact API artifact")
log=(SHARED/"reviewer/producer-job.log").read_bytes()
require(digest(log)==reviewer["producer_log_sha256"] and outer_id["sha256"] in log.decode(),"Upload log identity/digest")
require(producer["manifest_sha256"]==reviewer["manifest_sha256"],"Manifest seals differ")
require((SHARED/"delta-manifest.sha256").read_text()==producer["manifest_sha256"]+"  manifest.json\n","Manifest marker")

destination=ROOT/"independent-extracted"
manifest=mod.extract_verified(delta,destination,producer["manifest_sha256"],PINS,mod.Deadline(1800))
require(len(manifest["files"])+1==producer["extracted_files"]==reviewer["extracted_files"]==834,"Actual core member count")
require(json_file(destination/"pins.json")==PINS,"Archived pins")
identity=json_file(destination/"identity.json")
require(identity["observer"]==observer and identity["base"]==PINS["base"],"Archived identity")
heads=mod.recovery_heads(PINS,observer)
require(len(heads)==13 and identity["heads"]==heads,"Advertised head population")
prerequisites,refs=mod.bundle_header(destination/"recovery.bundle")
require(prerequisites==[PINS["base"]["commit"]],"Exact G prerequisite")
require(refs=={"refs/heads/recovery/completion003/"+k:v["commit"] for k,v in heads.items()},"Bundle header refs")

evidence_root=destination/"source/evidence"/PINS["evidence_prefix"]
actual={p.relative_to(evidence_root).as_posix():p for p in evidence_root.rglob("*") if p.is_file()}
require(set(actual)=={x[0] for x in EXPECTED["evidence"]},"Exact511 evidence file names")
evidence_bytes=0
for relative,oid,size,mode in EXPECTED["evidence"]:
    data=actual[relative].read_bytes();evidence_bytes+=len(data)
    require(len(data)==size and blob_digest(data)==oid,"Independent Git blob join "+relative)
    require(stat.S_IMODE(actual[relative].stat().st_mode)==int(mode,8)&0o777,"Evidence mode")
require(evidence_bytes==95922211,"Evidence byte total")

source_records=[];exported=0;deleted=0
for label,before,after in mod.expected_deltas(PINS,{"observer":observer}):
    record=json_file(destination/"deltas"/(label+".json"))
    require(record["label"]==label and record["before"]==before and record["after"]==after,"Delta source join")
    materialized=0
    for row in record["entries"]:
        if row["after"] is None:
            require(row["status"]=="D","Deletion metadata");deleted+=1;continue
        path=destination/row["member"];data=path.read_bytes()
        require(len(data)==row["bytes"] and digest(data)==row["sha256"] and blob_digest(data)==row["after"]["oid"],"Exported source blob")
        require(row["member"]=="source/"+label+"/"+row["path"],"Exported source path")
        materialized+=1;exported+=1
    source_records.append({"label":label,"before":before,"after":after,"changed_paths":len(record["entries"]),"materialized_files":materialized})
for row in EXPECTED["files"]:
    data=(destination/"source/packer"/row["path"]).read_bytes()
    require(len(data)==row["bytes"] and digest(data)==row["sha256"] and blob_digest(data)==row["blob_sha"],"Four exact packer input bytes")

owner_path=evidence_root/"landscape/final-owner/CyberSand-P-Original-Owner-Batch.zip"
owner_bytes=owner_path.read_bytes()
require(len(owner_bytes)==11436 and digest(owner_bytes)=="98f6e0e12c97dd516f2d88bf28267fc83d8a6132854039bed41d7faed11b1a58" and blob_digest(owner_bytes)=="16d356cb3624b21ea1ef274c8518c6ca172893d9","One P owner original ZIP")
owner_expected={
"RECOVERY-MANIFEST.json":(778,"d849eac9dcc09fdc5dcfb7f0d94360c92febfdcbcf9c3c63bb11e62cefb5d77f"),
"Run-Owner-Batch.ps1":(5806,"a6faf7ebf276eb2b1f9cafc4b13fd12e1d961ddeafb544ba1fb7037b5d473834"),
"owner-acquisition.json":(3050,"1ba4c3aa5c3abd60628301b61352376c03c3c6c4bda057ac90f3b2e797012095"),
"owner-packet.json":(5123,"acde80928fe8bed912e5837de36a63712dbe3933a4f7b5b22800eb611a2723ad"),
"recovery_acquire.py":(15658,"163e9ba518d798c0a98575d642aea7ad0e469aff01978527fd3ea93095a40a5f")}
owner=[]
with zipfile.ZipFile(io.BytesIO(owner_bytes)) as archive:
    require(set(archive.namelist())==set(owner_expected),"Exact5 owner files")
    for name,(size,expected_hash) in owner_expected.items():
        data=archive.read(name);require(len(data)==size and digest(data)==expected_hash,"Owner member "+name)
        owner.append({"path":name,"bytes":size,"sha256":expected_hash})

producer_recovery=producer["recovery"];reviewer_recovery=reviewer["bundle_recovery"]
for rec in (producer_recovery,reviewer_recovery):
    require(rec["status"]=="passed" and rec["delta_objects_readable"]==932 and rec["heads"]==heads,"Actual independent restored objects/heads")
    seed=rec["base_only_seed"]
    require(seed["source"]==PINS["base"] and seed["candidate_heads_absent_before_bundle"] is True and seed["alternates"] is False and seed["partial_or_shallow"] is False,"Actual G-only seed")
    require(rec["network_after_seed"] is False and rec["original_recovery_j_reverified"] is False and rec["lfs_payload_recovery_claimed"] is False,"Restore scope")
    require("is okay" in rec["git_bundle_verify_stderr"] and "13 refs" in rec["git_bundle_verify_stdout"],"Actual git bundle verify")
require(producer_recovery["source_deltas"]==reviewer_recovery["source_deltas"],"Independent source replay differs")
require(producer["retained_experiments"]==reviewer["retained_experiments"],"Original failed replay differs")
retained=producer["retained_experiments"]
require(len(retained)==1 and retained[0]["original_experiment_status"]=="failed","Retained literal failure")
require([r["arm"] for r in retained[0]["arms"]]==["G","N","N","G"],"Retained order")
require(all(r["original_result"]["status"]=="failed" for r in retained[0]["arms"]),"Retained failed arms")
failed_original=destination/"retained/matched_mature_windows/original.zip"
require(failed_original.stat().st_size==3993701 and file_digest(failed_original)=="bee4e8f5ded71b6a2e125a4256a86aee351b462ce67969f5c27af85b336887f9","Retained original ZIP")
report={
"schema":"cybersand.completion003.specialist2.final-recovery-returned-readback.v1","status":"passed",
"observer":observer,"outer":outer_id,"inner":inner_id,"reviewer_outer":review_id,
"artifact_id":16247392394,"reviewer_artifact_id":16247352766,"producer_job_id":148036238226,"reviewer_job_id":148037005907,
"outer_members":outer_members,"reviewer_members":review_members,
"manifest_sha256":producer["manifest_sha256"],"core_files":834,"core_expanded_bytes":sum(x["bytes"] for x in manifest["files"])+(destination/"manifest.json").stat().st_size,
"actual_extracted_rehashed_with_original_helper":True,
"exact_evidence_files":511,"exact_evidence_bytes":evidence_bytes,"every_evidence_git_blob_and_mode_rejoined":True,
"all_source_deltas":source_records,"exported_source_files":exported,"deleted_source_files":deleted,
"heads":heads,"bundle_prerequisites":prerequisites,"bundle_refs":refs,"recovered_objects_in_both_hosted_receipts":932,
"owner_original_zip":{"bytes":11436,"sha256":digest(owner_bytes),"blob_sha":blob_digest(owner_bytes),"members":owner},
"retained_original_failed_arms":[{"ordinal":x["ordinal"],"arm":x["arm"],"status":x["original_result"]["status"],"seconds":x["original_result"]["process"]["seconds"]} for x in retained[0]["arms"]],
"actual_hosted_g_only_offline_restores":2,"local_third_git_restore_claimed":False,
"limits":{"new_application_execution":False,"new_native_build":False,"admission":False,"physical_acceptance":False,"private_recovery_j_reauthenticated":False},
"script_sha256":file_digest(Path(__file__)),"original_helper_sha256":file_digest(module_path),
"notes":["Original extract_verified re-read every written file and mode, not only ZIP decompression.","All511 evidence Git object IDs were independently recomputed against the prior exact GitHub subtree listing.","Actual hosted producer and independent reviewer restoration receipts are joined; this local readback does not claim a third Git restore.","S1 owns separate437/461 inner observation raw-member replay; full original comparison archives remain separately durable."]}
(ROOT/"independent-returned-readback.json").write_text(json.dumps(report,indent=2,sort_keys=True)+"\n")
print(json.dumps({"status":report["status"],"report":str(ROOT/"independent-returned-readback.json"),"bytes":(ROOT/"independent-returned-readback.json").stat().st_size,"sha256":file_digest(ROOT/"independent-returned-readback.json"),"core_files":834,"evidence_files":511,"exported_source_files":exported,"heads":len(heads),"objects":932},sort_keys=True))
