#!/usr/bin/env python3
"""Independent whole-ZIP readback for exact source comparison kit004."""
from __future__ import annotations
import hashlib,json,struct,zipfile
from pathlib import PurePosixPath

EXPECTED_NATIVE={
 "main":("a3a14a88a5f7f2944ea420a9022d52f726463d49bd09da8df8bdf869f86e0815","a665623aca592cf760b07ac2dd66c5875dad9548"),
 "b":("de886329ced1d4728801e4c025f9f70e869a610158820ffcbf9a36e752ce4b26","5feaf97c9bde0525b360bbb3f25a978d75aaddc6"),
 "006b":("f3a0a66e09e1767a74323b354c884cec931160b18be2eb47034c2d87e65e89ad","02ee99eb882890301af2946c4566ab8b64e587eb"),
}
EXPECTED_RAPIER={"main":"b54e54bd1a03ae9094b788bf869212b5405b4a04793792d5a7cd81632cb10dd7",
                "b":"8643a3178a1eb6ff66e298f4792d6b0db0811e0a7b5f6c4c277fc578b1bffd22"}
def require(value,message):
    if not value:raise ValueError(message)
def digest(archive,name):
    with archive.open(name) as stream:return hashlib.file_digest(stream,"sha256").hexdigest()
def image(archive,name):
    with archive.open(name) as stream:data=stream.read(4096)
    require(data[:2]==b"MZ","Missing PE header: "+name)
    offset=struct.unpack_from("<I",data,0x3c)[0]
    require(offset+6<=len(data) and data[offset:offset+4]==b"PE\0\0"
            and struct.unpack_from("<H",data,offset+4)[0]==0x8664,"Not AMD64 PE: "+name)
def verify(path,request,profiles):
    checked=0;source_checked=0;arms=[]
    with zipfile.ZipFile(path) as z:
        names=z.namelist()
        require(len(names)==len(set(names))==len({n.casefold() for n in names}),"Duplicate Windows ZIP members")
        for name in names:
            p=PurePosixPath(name)
            require(not p.is_absolute() and ".." not in p.parts and "\\" not in name
                    and not any(c in name for c in ':*?"<>|'),"Unsafe ZIP member")
        require(z.testzip() is None,"Whole-kit CRC failed")
        root=json.loads(z.read("COMPARISON.json"))
        require(digest(z,"COMPARISON.json")==z.read("COMPARISON.sha256").decode().strip(),"Comparison identity differs")
        require(len(root["arms"])==7 and {a["name"] for a in root["arms"]}=={a["name"] for a in request["arms"]},"Arm inventory differs")
        require(root["physical_acceptance"] is False and root["merge_authorized"] is False,"Unexpected admission")
        covered={"COMPARISON.json","COMPARISON.sha256"}
        for name,sha in root["root_files_sha256"].items():
            require(digest(z,name)==sha,"Root helper changed: "+name);covered.add(name);checked+=1
        for name,sha in root["shared_files_sha256"].items():
            require(digest(z,"engine/"+name)==sha,"Shared licensed dependency changed: "+name);covered.add("engine/"+name);checked+=1
        for name in ("Godot_v4.7-stable_win64.exe","Godot_v4.7-stable_win64_console.exe","vcruntime140.dll"):
            image(z,"engine/"+name)
        for expected in request["arms"]:
            arm=next(a for a in root["arms"] if a["name"]==expected["name"])
            require(arm["path"]=="arms/"+expected["name"] and arm["source"]==expected["source"] and arm["tree"]==expected["tree"],"Wrong arm identity")
            prefix=arm["path"]+"/";manifest_name=prefix+"PACKAGE.json"
            require(digest(z,manifest_name)==arm["package_sha256"]==z.read(prefix+"PACKAGE.sha256").decode().strip(),"Package manifest differs")
            manifest=json.loads(z.read(manifest_name))
            require(manifest["source_commit"]==expected["source"] and manifest["source_tree"]==expected["tree"]
                    and manifest["bundle_engine_relative"]=="../../engine","Packaged source identity differs")
            covered.update((manifest_name,prefix+"PACKAGE.sha256"))
            for name,sha in manifest["files_sha256"].items():
                actual="engine/"+name if name in root["shared_files_sha256"] else prefix+name
                require(digest(z,actual)==sha,"Packaged input changed: "+actual);covered.add(actual);checked+=1
            for name in manifest["bootstrap_files"]:
                if prefix+name in names:covered.add(prefix+name)
            require(json.loads(z.read(prefix+"profiles.json"))==profiles[expected["name"]]["profiles"]
                    and manifest["default_profile"]==profiles[expected["name"]]["default_profile"],"Exact profile values changed")
            launch=z.read(prefix+"Launch.ps1").decode()
            require("$profiles = Get-Content (Join-Path $root 'profiles.json') -Raw | ConvertFrom-Json" in launch
                    and "$profiles = @(" not in launch,"PS5 array correction absent")
            for name in ("000PLAY.bat","001CONFIGURE.bat","002BENCHMARK.bat","003VERIFY.bat"):
                body=z.read(prefix+name)
                require(b'setlocal\r\nset "PSModulePath="\r\n' in body,"Process-local PSModulePath correction absent")
            runtime=manifest["runtime"];native=runtime["native"]
            require((native["sha256"],native["original_compiled_source"])==EXPECTED_NATIVE[expected["runtime"]],"Compiled native identity changed")
            require(runtime["rapier"]["sha256"]==EXPECTED_RAPIER["main" if expected["runtime"]=="main" else "b"],"Rapier identity changed")
            for value in runtime.values():image(z,prefix+value["path"])
            overlay=native.get("explicit_producer_overlay")
            if expected["runtime"]=="006b":
                require(overlay and overlay["complete_scope_input_count"]==167
                        and overlay["definition_equivalence"]["input_count"]==157
                        and overlay["complete_scope_equivalent"] is True
                        and overlay["producer_artifact"]==16425640956,"Incomplete genuine006B source equivalence")
                for profile in profiles[expected["name"]]["profiles"]:
                    env=profile["environment"]
                    require(env["CYBERSAND_NATIVE_CADENCE_MODE"]=="published_poll"
                            and env["CYBERSAND_NATIVE_STEP_QUIESCENCE"]=="0"
                            and env["CYBERSAND_NATIVE_STEP_STATUS"]=="literal","Unselected native mechanism enabled")
                original=z.read(prefix+"provenance/source-original/native-runtime-provenance.json")
                require(hashlib.sha256(original).hexdigest()==manifest["source_files"]["godot/addons/cybersand_native/runtime-provenance.json"],"Original committed native manifest not retained")
            elif expected["runtime"]=="b":
                require(native["relevant_input_equivalence"]["input_count"]==163,"Incomplete fullB native custody")
            for name,sha in manifest["source_files"].items():
                actual=prefix+name
                if overlay and name=="godot/addons/cybersand_native/runtime-provenance.json":
                    actual=prefix+"provenance/source-original/native-runtime-provenance.json"
                require(digest(z,actual)==sha,"Original selected source payload changed: "+actual);source_checked+=1
            arms.append({"name":arm["name"],"source":arm["source"],"tree":arm["tree"],
                "native_sha256":native["sha256"],"compiled_native_source":native["original_compiled_source"],
                "profiles":len(profiles[arm["name"]]["profiles"]),"source_files_verified":len(manifest["source_files"])})
        for name in ("000PLAY.bat","001COMPARE.bat","002BENCHMARK.bat","003SINGLE-BENCHMARK.bat","004COLLECT-RESULTS.bat"):
            require(b'setlocal\r\nset "PSModulePath="\r\n' in z.read(name),"Root PSModulePath correction absent: "+name)
        require("Remove-Item Env:PSModulePath -ErrorAction SilentlyContinue" in z.read("Compare.ps1").decode(),"Comparison child PSModulePath correction absent")
        require(covered==set(names),"Unexpected or unauthenticated bundle members: "+str(sorted(set(names)-covered)))
    return {"schema":"cybersand007.kit004.independent-readback.v1","status":"passed",
            "zip_crc":"passed","windows_path_safety":"passed","pe64_images":"passed",
            "immutable_file_checks":checked,"source_file_checks":source_checked,"arms":arms,
            "application_execution":False,"physical_acceptance":False,"merge_authorized":False}
