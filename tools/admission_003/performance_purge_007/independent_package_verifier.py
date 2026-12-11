#!/usr/bin/env python3
"""Independent streaming verifier of already-built CyberSand portable ZIPs.

No packaging module is imported or executed. All ZIP members are streamed;
immutable bytes, manifest joins, architecture, launchers and licenses are checked.
Ordinary Windows execution and physical acceptance remain separate.
"""
import argparse
import hashlib
import json
import re
import stat
import struct
import zipfile
from pathlib import Path, PurePosixPath

EXPECTED_SOURCES = {
 "accepted-main": ("05e8049054bc3b7ef8c87a809ffd1c57fcba972e", "596592a843aaddbb3bca35fa20e0998bd19ccddc"),
 "published-B": ("cb7f122db4ef9bbfd0b49fcf71f80cd48998c48f", "907bb921f42375afae6b2b909019b5682c7a3ecc"),
 "selected-007": ("cb372da107f94e37d151ad29543889fec035fc38", "9d606375f66f302450c3b725839c341a6dc55152"),
}
EXPECTED_RUNTIMES = {
 "accepted-main": {
  "native": ("a3a14a88a5f7f2944ea420a9022d52f726463d49bd09da8df8bdf869f86e0815", 7020032, "a665623aca592cf760b07ac2dd66c5875dad9548"),
  "rapier": ("b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7", 9987072, "96dcb2ab6e35c9104726b2a541d1c2fbb298eecb"),
 },
 "published-B": {
  "native": ("de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26", 7892480, "5feaf97c9bde0525b360bbb3f25a978d75aaddc6"),
  "rapier": ("8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22", 9985536, "ec3755372b78ab6929c86492b8e2a9eeeb3cfe52"),
 },
}
EXPECTED_RUNTIMES["selected-007"] = EXPECTED_RUNTIMES["published-B"]
ENGINE = {
 "Godot_v4.7-stable_win64.exe": "b2ca888d5115a6cedee564764a2ee494a625f2ec2edbabd010fe33c9a88a6bf8",
 "Godot_v4.7-stable_win64_console.exe": "d8055fb8c7e7f5010d7439ec69be051554055dae55a265f8647bd7301c34161c",
}
NOTICES = {
 "Godot-LICENSE.txt": "b0435e3b3e4e55238f05f4b306f30524a1b2e20147810d436eaa554fa6855c80",
 "Godot-COPYRIGHT.txt": "cb1980c88089573bcacd7221d777c689bb8bbd778799f24c27fca0fe5f774d6d",
}
BOOTSTRAP = {"godot/.godot/.gdignore","godot/.godot/extension_list.cfg","godot/.godot/global_script_class_cache.cfg"}
MAX_METADATA = 20 * 1024 * 1024

def sha_stream(stream):
 h = hashlib.sha256()
 while True:
  chunk = stream.read(1024 * 1024)
  if not chunk:
   return h.hexdigest()
  h.update(chunk)

def verify(path, expected_source=None, expected_tree=None):
 with path.open("rb") as f:
  archive_digest = sha_stream(f)
 result = {
  "schema":"cybersand.delivery-recovery.independent-package-verification.v1",
  "archive":path.name, "bytes":path.stat().st_size, "sha256":archive_digest,
  "verification_method":"Independent streaming ZIP reader; all member CRCs and declared immutable hashes",
  "ordinary_windows_launch":"NOT RUN", "extracted_package_integrity":"NOT RUN",
  "physical_owner_performance":"NOT RUN", "merge_authorized":False,
  "checks":[], "runtime":{},
 }
 def check(name, ok, **detail):
  result["checks"].append({"name":name,"pass":bool(ok),**detail})
 with zipfile.ZipFile(path) as z:
  infos = z.infolist()
  names = [i.filename for i in infos]
  file_infos = {i.filename:i for i in infos if not i.is_dir()}
  files = set(file_infos)
  invalid = []
  for i in infos:
   n = i.filename
   q = PurePosixPath(n)
   parts = q.parts
   if q.is_absolute() or ".." in parts or "\\" in n or ":" in n or not n or any(p.endswith((" ", ".")) for p in parts):
    invalid.append(n)
   if stat.S_ISLNK(i.external_attr >> 16):
    invalid.append(n + " [symlink]")
  check("safe_windows_paths",not invalid,rejected=invalid)
  check("unique_paths",len(names)==len(set(names)))
  check("unique_casefold_paths",len(names)==len(set(n.casefold() for n in names)))
  if invalid:
   result["pass"] = False
   return result
  hashes = {}
  crc_failures = []
  for n in sorted(files):
   try:
    with z.open(n) as f:
     hashes[n] = sha_stream(f)
   except (zipfile.BadZipFile, RuntimeError, OSError) as e:
    crc_failures.append({"path":n,"error":str(e)})
  check("all_member_crc",not crc_failures,failures=crc_failures)
  def read_small(n):
   if file_infos[n].file_size > MAX_METADATA:
    raise ValueError("Oversized metadata: " + n)
   return z.read(n)
  def read_json(n):
   return json.loads(read_small(n).decode("utf-8-sig"))
  check("root_manifest_present","PACKAGE.json" in files and "PACKAGE.sha256" in files)
  if "PACKAGE.json" not in files or "PACKAGE.sha256" not in files:
   result["pass"]=False
   return result
  manifest = read_json("PACKAGE.json")
  arm = manifest.get("arm")
  result.update({
   "arm":arm, "source_commit":manifest["source_commit"],
   "source_tree":manifest["source_tree"],"file_count":len(files),
   "package_manifest_sha256":hashes.get("PACKAGE.json"),
   "default_profile":manifest.get("default_profile","literal"),
   "declared_immutable_count":len(manifest["files_sha256"]),
   "source_file_count":len(manifest["source_files"]),
  })
  expected = EXPECTED_SOURCES.get(arm)
  if expected_source is not None:
   expected = (expected_source, expected_tree)
  check("known_exact_source",expected is not None and manifest["source_commit"]==expected[0] and (expected[1] is None or manifest["source_tree"]==expected[1]),expected=expected)
  check("package_manifest_digest",read_small("PACKAGE.sha256").decode().strip()==hashes.get("PACKAGE.json"))
  mismatch = [{"path":n,"expected":h,"actual":hashes.get(n)} for n,h in manifest["files_sha256"].items() if hashes.get(n)!=h]
  check("all_immutable_hashes",not mismatch,mismatches=mismatch)
  check("bootstrap_scope",set(manifest.get("bootstrap_files",[]))==BOOTSTRAP)
  allowed = set(manifest["files_sha256"])|BOOTSTRAP|{"PACKAGE.json","PACKAGE.sha256"}
  check("complete_archive_membership",files<=allowed,unexpected=sorted(files-allowed))
  source_diff = [{"path":n,"expected":h,"actual":hashes.get(n)} for n,h in manifest["source_files"].items() if hashes.get(n)!=h]
  check("source_inventory_join",not source_diff,mismatches=source_diff)
  def machine(n):
   with z.open(n) as f:
    h=f.read(64)
    if len(h)<64 or h[:2]!=b"MZ":
     return None
    off=struct.unpack_from("<I",h,60)[0]
    if off<64 or off>1048576:
     return None
    f.read(off-64)
    p=f.read(6)
    return struct.unpack_from("<H",p,4)[0] if len(p)==6 and p[:4]==b"PE\0\0" else None
  for kind,item in manifest["runtime"].items():
   n=item["path"]
   record=read_json(item["original_manifest"])
   identity=record.get("build_commit",record.get("source_commit"))
   size=file_infos[n].file_size
   pe_machine=machine(n)
   receipt={
    "path":n,"sha256":hashes.get(n),"bytes":size,
    "compiled_source":identity,"architecture":"AMD64" if pe_machine==0x8664 else "UNKNOWN",
    "machine_hex":hex(pe_machine) if pe_machine is not None else None,
    "original_manifest":item["original_manifest"],
    "original_manifest_sha256":hashes.get(item["original_manifest"]),
    "relevant_input_equivalence":item.get("relevant_input_equivalence"),
   }
   result["runtime"][kind]=receipt
   check(kind+"_manifest_hash",hashes.get(item["original_manifest"])==item["original_manifest_sha256"])
   check(kind+"_runtime_hash",hashes.get(n)==item["sha256"]==record["sha256"])
   check(kind+"_runtime_size",size==item["bytes"]==record.get("size",record.get("bytes")))
   check(kind+"_compiled_identity",identity==item["original_compiled_source"])
   check(kind+"_amd64",pe_machine==0x8664)
   check(kind+"_retained_equivalence",item.get("relevant_input_equivalence",{}).get("matched") is True)
   pinned=EXPECTED_RUNTIMES.get(arm,{}).get(kind)
   if pinned:
    check(kind+"_live_source_pin",(hashes.get(n),size,identity)==pinned,expected=list(pinned))
  check("three_required_runtime_records",set(manifest["runtime"])=={"native","rapier","gentek"})
  result["engine"]=[]
  for n,h in ENGINE.items():
   check("engine_"+n,hashes.get(n)==h and machine(n)==0x8664)
   check("engine_manifest_"+n,manifest["engine"].get(n,{}).get("sha256")==h and manifest["engine"].get(n,{}).get("bytes")==file_infos[n].file_size)
   result["engine"].append({"path":n,"sha256":hashes.get(n),"bytes":file_infos[n].file_size})
  for n,h in NOTICES.items():
   check("notice_"+n,hashes.get(n)==h)
  vc=read_json("vc-runtime-provenance.json")
  check("licensed_dependency_hashes",all(hashes.get(n)==h for n,h in vc["files_sha256"].items()),files=vc["files_sha256"])
  check("license_membership",all(n in files for n in ["Microsoft-Visual-C-Runtime-LICENSE.docx","Microsoft-Visual-Studio-2022-LICENSE.docx","THIRD_PARTY_NOTICES.md","LICENSE_STATUS.md"]))
  check("vcruntime_amd64",machine("vcruntime140.dll")==0x8664)
  required_launchers=["000PLAY.bat","001CONFIGURE.bat","002BENCHMARK.bat","003VERIFY.bat","Launch.ps1"]
  check("required_launchers_present",all(n in files for n in required_launchers))
  result["launcher_psmodule_reset"]={n:('set "PSModulePath="' in read_small(n).decode("utf-8-sig")) for n in required_launchers if n.endswith(".bat") and n in files}
  profiles=read_json("profiles.json")
  result["profiles"]=profiles
  profile_names=[x["name"] for x in profiles]
  check("profiles_unique",len(profile_names)==len(set(profile_names)))
  check("literal_and_default_present","literal" in profile_names and result["default_profile"] in profile_names)
  check("hold_preserved",manifest.get("merge_authorized") is False and manifest.get("disposition")=="Experimental / Draft / HOLD")
  result["source_transformations"]=manifest.get("source_transformations")
  result["limitations"]=[
   "ZIP bytes were independently checked without extracting to a Windows filesystem.",
   "Compiled-input equivalence receipts were retained and joined; this reader did not recompile or replay original source qualification.",
   "Windows launch, Workbench readiness, supplemental benchmark and physical performance require separate execution receipts.",
  ]
 result["pass"]=all(x["pass"] for x in result["checks"])
 return result

def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument("archives",nargs="+",type=Path)
 p.add_argument("--output-directory",type=Path,required=True)
 p.add_argument("--expected-source")
 p.add_argument("--expected-tree")
 a=p.parse_args()
 a.output_directory.mkdir(parents=True,exist_ok=True)
 overall=True
 for path in a.archives:
  try:
   r=verify(path,a.expected_source,a.expected_tree)
  except Exception as e:
   r={"archive":path.name,"pass":False,"error":type(e).__name__+": "+str(e)}
  destination=a.output_directory/(path.stem+".independent-verification.json")
  destination.write_text(json.dumps(r,indent=2)+"\n",encoding="utf-8")
  print(json.dumps({"archive":path.name,"receipt":str(destination),"pass":r["pass"],"bytes":r.get("bytes"),"sha256":r.get("sha256"),"source":r.get("source_commit"),"tree":r.get("source_tree"),"failed_checks":[x["name"] for x in r.get("checks",[]) if not x["pass"]],"error":r.get("error")}),flush=True)
  overall=overall and r["pass"]
 return 0 if overall else 1

if __name__=="__main__":
 raise SystemExit(main())
