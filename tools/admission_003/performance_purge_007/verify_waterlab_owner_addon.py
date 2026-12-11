#!/usr/bin/env python3
"""Validate one Water Feel owner invocation against a fresh sealed transition portable.

This is an additive wrapper check, not another four-cell campaign or native build.
Original complete portable reader and strict Water Feel reader are fetched by
immutable Git blob and executed unchanged. The source application gate is
authenticated separately before any wrapper application is started.
"""
from __future__ import annotations
import argparse,base64,hashlib,importlib.util,json,os,shutil,stat,subprocess,sys,time
import urllib.parse,urllib.request,zipfile
from pathlib import Path,PurePosixPath
from build_waterlab_owner_addon import NAME,sha,require

HERE=Path(__file__).resolve().parent
SOURCE="8eed45faa2033888e109a1a907e84950cec386f6"
TREE="9c38075f3ed762ff246de1948956bdb9801c70ed"
COMPILED="7e7eb82e0294cef0bb77d38a621ee171d1de5427"
NATIVE="275aaca6e86d6db783e089e7cc3dd9030db19fa52a0fe38aa4f6834b668ce94e"
MANIFEST="160e4b9fae2d0aad281439115c0584db650367240d2cc78a7c460a04694e50ef"
CARRIER={"id":16484187542,"bytes":109986302,
    "sha256":"dd1f7f0fc713e3c0bb1497e2f1099e07da99f76aff11616a8bf069fe46501a39"}
PACKAGE={"file":"CYBERSAND-007-Workbench-WaterLab-Candidate-Windows.zip",
    "bytes":109986080,"sha256":"e737eadc28ec42373fb333511e13c1713294f30eb83f3328467d0e0f751c18cd",
    "source":SOURCE,"tree":TREE}
RECOVERY_BLOB="5a5c7148a6afe5f9c5371b376e1549b95c516e9f"
READER_BLOB="fc26164b9cde527e4bb73c7dafacef97d4f69eba"
HELPER_BLOB="349dac2059400c519b05592c852ad199e5d929bb"
HELPER_SHA="ae08951a910ca0f0316b710e25f272fc4f33b49edf78ffdd7c7302592f693f2b"
ORIGINAL_NAMES={"import","test_water_feel_controller","test_render_world_generation",
    "test_workbench_step_completion_admission","test_workbench_response_retirement",
    "test_liquid_water_reference_body","test_cumulative_mechanical_scene_lifecycle",
    "test_workbench_response_retirement_production_owned","test_cumulative_mechanical_workbench",
    "test_waterlab_owner_transition_007"}

class Redirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self,req,fp,code,msg,headers,newurl):
        target=super().redirect_request(req,fp,code,msg,headers,newurl)
        if target is not None and urllib.parse.urlsplit(req.full_url).netloc!=urllib.parse.urlsplit(newurl).netloc:
            target.remove_header("Authorization")
        return target

def api(url):
    token=os.environ.get("GITHUB_TOKEN","");require(bool(token),"Read-only repository/artifact token missing")
    request=urllib.request.Request(url,headers={"Authorization":"Bearer "+token,
        "Accept":"application/vnd.github+json","User-Agent":"cybersand007-waterlab-owner-control"})
    return urllib.request.build_opener(Redirect).open(request,timeout=120)

def download(spec,path):
    with api("https://api.github.com/repos/techrote/cybersand/actions/artifacts/"+str(spec["id"])+"/zip") as source,path.open("xb") as stream:
        shutil.copyfileobj(source,stream,1024*1024)
    require(path.stat().st_size==spec["bytes"] and sha(path)==spec["sha256"],"Authenticated artifact differs")

def load_blob(blob,path,name):
    with api("https://api.github.com/repos/techrote/cybersand/git/blobs/"+blob) as response:
        payload=json.load(response)
    require(payload.get("sha")==blob and payload.get("encoding")=="base64","Wrong immutable helper object")
    data=base64.b64decode("".join(payload["content"].split()),validate=True)
    require(hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()==blob,
        "Helper Git blob bytes differ")
    path.write_bytes(data)
    spec=importlib.util.spec_from_file_location(name,path)
    require(spec is not None and spec.loader is not None,"Original helper unavailable")
    module=importlib.util.module_from_spec(spec);sys.modules[name]=module;spec.loader.exec_module(module)
    return module

def safe_archive(archive):
    names=[item.filename for item in archive.infolist()]
    require(len(names)==len(set(names))==len({name.casefold() for name in names}),"Duplicate Windows archive path")
    for entry in archive.infolist():
        name=entry.filename;p=PurePosixPath(name)
        require(not p.is_absolute() and ".." not in p.parts and "\\" not in name
            and not any(c in name for c in ':*?"<>|') and str(p)==name.rstrip("/")
            and not stat.S_ISLNK(entry.external_attr>>16),"Unsafe archive path")
    require(archive.testzip() is None,"Archive CRC differs")

def read_json(path):
    return json.loads(Path(path).read_text(encoding="utf-8-sig"))

def write(path,value):
    path.write_text(json.dumps(value,indent=2,sort_keys=True,allow_nan=False)+"\n",encoding="utf-8")

def run(command,cwd,log,timeout,application,stdin=None,extra_env=None):
    env={key:value for key,value in os.environ.items()
         if key.lower() not in ("psmodulepath","github_token","gh_token")}
    env.update(extra_env or {})
    began=time.monotonic();timed_out=False
    with log.open("xb") as stream:
        process=subprocess.Popen(command,cwd=cwd,
            stdin=subprocess.PIPE if stdin is not None else subprocess.DEVNULL,
            stdout=stream,stderr=subprocess.STDOUT,env=env,shell=False)
        try:process.communicate(input=stdin,timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out=True
            subprocess.run(["taskkill","/PID",str(process.pid),"/T","/F"],
                stdout=stream,stderr=subprocess.STDOUT,check=False,timeout=30)
            process.communicate(timeout=30)
    return {"command":command,"returncode":process.returncode,"timed_out":timed_out,
        "natural_zero_exit":not timed_out and process.returncode==0,
        "seconds":time.monotonic()-began,"log_sha256":sha(log),
        "application_execution":application}

def verify_gate(spec,output):
    require(isinstance(spec["id"],int) and spec["id"]>0 and len(spec["sha256"])==64
        and spec["bytes"]>0 and spec["run"]==48706916918,"Exact completed combined application gate required")
    archive=output/"application-controls-original.zip";download(spec,archive)
    with zipfile.ZipFile(archive) as opened:
        safe_archive(opened)
        payload=opened.read(spec["receipt_member"])
    require(hashlib.sha256(payload).hexdigest()==spec["receipt_sha256"],"Application receipt bytes differ")
    (output/"application-control-original.json").write_bytes(payload)
    gate=json.loads(payload)
    require(gate["schema"]=="cybersand007.water-transition-application-controls.v1"
        and gate["source"]==SOURCE and gate["source_tree"]==TREE and gate["compiled_source"]==COMPILED
        and gate["native_sha256"]==NATIVE and gate["status"]=="passed" and gate["errors"]==[]
        and gate["source_runtime_unchanged"] is True
        and gate["original_tests_unchanged"] is True and gate["original_watchdogs_unchanged"] is True
        and gate["native_build_in_consumer"] is False and gate["accepted_runtime_publication"] is False
        and gate["physical_gpu_acceptance"] is False,"Combined application gate did not pass")
    require(gate["before"]==gate["after"]
        and gate["before"]["full_native_input_custody"]["inputs"]==163
        and gate["before"]["full_native_input_custody"]["ok"] is True,
        "Original full source/native custody differs")
    cases=gate["cases"]
    require(len(cases)==10 and {row["case"]["name"] for row in cases}==ORIGINAL_NAMES
        and all(row["failed"] is False for row in cases),"Original application/owner population incomplete")
    water=gate["waterlab_cases"]
    require(len(water)==4 and all(row["status"]=="PASS" and row["failed"] is False for row in water)
        and {(row["fixture"],row["rgba"]) for row in water}==
            {("waterlab-coverage",False),("waterlab-coverage",True),("waterlab-oriented",False),("waterlab-oriented",True)}
        and gate["waterlab_comparison"]["status"]=="PASS"
        and gate["owner_lifecycle"]["status"]=="passed","Public four-cell or owner lifecycle gate incomplete")
    return {"artifact":spec,"status":"PASS","source":SOURCE,"compiled_source":COMPILED,
        "original_processes":10,"waterlab_cells":4,"source_runtime_unchanged":True,
        "scope":"Authenticated prior gate only; no original cases rerun"}

def validate(product,output,request):
    require(os.name=="nt","Native Windows PowerShell and actual application required")
    output=Path(output).resolve();output.mkdir(parents=True,exist_ok=False)
    product=Path(product).resolve(strict=True);request=read_json(request)
    require(request["schema"]=="cybersand007.waterlab-owner-request.v1"
        and request["application_cases"]==1 and request["native_build"] is False
        and request["sealed_evaluator_modified"] is False and request["physical_acceptance"] is False
        and request["merge_authorized"] is False,"Wrong bounded wrapper scope")
    report={"schema":"cybersand007.waterlab-owner-windows-control.v1","status":"running",
        "source":SOURCE,"source_tree":TREE,"compiled_source":COMPILED,"native_sha256":NATIVE,
        "helpers":[],"cases":[],"errors":[],"application_cases_expected":1,
        "native_build":False,"sealed_evaluator_modified":False,"physical_acceptance":False,"merge_authorized":False}
    report_path=output/"WATERLAB-OWNER-VALIDATION.json"
    def save():write(report_path,report)
    save()
    try:
        report["prior_combined_application_gate"]=verify_gate(request["application_gate"],output)
        recovery=load_blob(RECOVERY_BLOB,output/"original_windows_recovery.py","water007_original_portable_reader")
        reader=load_blob(READER_BLOB,output/"original_read_waterlab_controls.py","water007_original_strict_reader")
        report["readers"]={RECOVERY_BLOB:sha(output/"original_windows_recovery.py"),
                          READER_BLOB:sha(output/"original_read_waterlab_controls.py")}
        product_record=read_json(product/"ADDON-PRODUCT.json")
        addon_zip=product/product_record["file"]
        require(addon_zip.stat().st_size==product_record["bytes"] and sha(addon_zip)==product_record["sha256"],
                "Add-on product differs")
        addon_parent=output/"add on with spaces";addon_parent.mkdir()
        with zipfile.ZipFile(addon_zip) as archive:
            safe_archive(archive);archive.extractall(addon_parent)
        addon=addon_parent/NAME
        index=read_json(addon/"SUPPLEMENT.json")
        require(sha(addon/"SUPPLEMENT.json")==product_record["manifest_sha256"],"Add-on manifest differs")
        report["product"]=product_record
        outer=output/"original-evaluator-artifact.zip";download(CARRIER,outer)
        inner=output/PACKAGE["file"]
        with zipfile.ZipFile(outer) as archive:
            safe_archive(archive)
            require([i.filename for i in archive.infolist() if not i.is_dir()]==[PACKAGE["file"]],
                    "Original sealed evaluator carrier membership differs")
            with archive.open(PACKAGE["file"]) as source,inner.open("xb") as destination:shutil.copyfileobj(source,destination)
        require(inner.stat().st_size==PACKAGE["bytes"] and sha(inner)==PACKAGE["sha256"],"Original evaluator bytes differ")
        with zipfile.ZipFile(inner) as archive:
            require(not any(n.startswith(("godot/.godot/","user-data/")) for n in archive.namelist()),
                    "Fresh extraction may not carry import/settings caches")
        package_root=output/"evaluator with spaces"
        manifest,inspection=recovery.inspect_package(inner,PACKAGE,package_root)
        require(inspection["manifest_sha256"]==MANIFEST and inspection["archive_and_extracted_immutable_files"]==1955
            and manifest["arm"]=="water-transition-007"
            and manifest["runtime"]["native"]["sha256"]==NATIVE
            and manifest["runtime"]["native"]["original_compiled_source"]==COMPILED,
            "Original package identity differs")
        require(not (package_root/"godot/.godot").exists() and not (package_root/"user-data").exists(),
                "Evaluator is not freshly extracted")
        report["base_package"]={"artifact":CARRIER,"package":PACKAGE,"integrity":inspection,
            "fresh_no_import_cache":True,"ordinary_launch_reexecuted":False}
        powershell=Path(os.environ["SystemRoot"])/"System32/WindowsPowerShell/v1.0/powershell.exe"
        parser=output/"parse-source.ps1"
        parser.write_text(
            "param([string]$Source,[string]$Output)\n$ErrorActionPreference='Stop'\n$tokens=$null;$errors=$null\n"
            "$null=[System.Management.Automation.Language.Parser]::ParseFile($Source,[ref]$tokens,[ref]$errors)\n"
            "$row=@{powershell=$PSVersionTable.PSVersion.ToString();errors=@($errors|ForEach-Object{$_.ToString()});source=$Source}\n"
            "$row|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $Output -Encoding utf8\n"
            "if($PSVersionTable.PSVersion.Major -ne 5 -or $errors.Count -ne 0){exit 1}\n",encoding="utf-8")
        syntax=run([str(powershell),"-NoLogo","-NoProfile","-ExecutionPolicy","Bypass","-File",str(parser),
            "-Source",str(addon/"WaterLab-Compare.ps1"),"-Output",str(output/"PS5-SYNTAX.json")],
            output,output/"syntax.log",60,False)
        report["helpers"].append({"name":"native-PS5-syntax",**syntax});save()
        require(syntax["natural_zero_exit"],"PowerShell5 syntax failed")
        def bat_command(name,arguments=""):
            return '"'+os.environ["COMSPEC"]+'" /d /s /c ""'+str(addon/name)+'" -PackageRoot "'+str(package_root)+'" '+arguments+'"'
        checked=run(bat_command("002VERIFY-WATERLAB.bat"),addon,output/"verify-bat.log",180,False)
        report["helpers"].append({"name":"actual-integrity-bat",**checked});save()
        require(checked["natural_zero_exit"],"Actual integrity batch failed")
        prefix=[str(powershell),"-NoLogo","-NoProfile","-ExecutionPolicy","Bypass","-File",
            str(addon/"WaterLab-Compare.ps1"),"-PackageRoot",str(package_root)]
        planned_output=output/"all plans"
        planned=run(prefix+["-PlanOnly","-Fixture","all","-Profile","both","-Workers","1","-Seconds","10",
            "-Output",str(planned_output)],addon,output/"all-plan.log",180,False)
        report["helpers"].append({"name":"all-four-choice-plan-no-application",**planned});save()
        require(planned["natural_zero_exit"],"Full choice plan failed")
        plan=read_json(planned_output/"comparison.json")
        require(plan["status"]=="planned" and plan["application_executed"] is False and plan["cases"]==[]
            and len(plan["plan"])==4 and plan["source_integrity_after"]["manifest_identity_unchanged"] is True,
            "Plan execution/scope differs")
        require([(row["fixture"],row["rgba"]) for row in plan["plan"]]==[
            ("waterlab-coverage",False),("waterlab-coverage",True),
            ("waterlab-oriented",True),("waterlab-oriented",False)],"Plan order differs")
        for first,second in ((plan["plan"][0],plan["plan"][1]),(plan["plan"][2],plan["plan"][3])):
            a=dict(first["requested_environment"]);b=dict(second["requested_environment"])
            a.pop("CYBERSAND_PALETTE_RGBA_CACHE");b.pop("CYBERSAND_PALETTE_RGBA_CACHE")
            require(a==b,"Within-mode plan changes another production option")
        menu_output=output/"menu plan"
        menu=run(bat_command("001CHOOSE-WATERLAB.bat",'-PlanOnly -Workers 1 -Seconds 10 -Output "'+str(menu_output)+'"'),
            addon,output/"menu-plan.log",180,False,stdin=b"3\r\n")
        report["helpers"].append({"name":"actual-menu-bat-plan-no-application",**menu});save()
        require(menu["natural_zero_exit"],"Menu choice plan failed")
        menu_plan=read_json(menu_output/"comparison.json")
        require(menu_plan["status"]=="planned" and menu_plan["application_executed"] is False
            and len(menu_plan["plan"])==2 and all(r["fixture"]=="waterlab-oriented" for r in menu_plan["plan"]),
            "Actual menu selected another scope")
        require(not (package_root/"godot/.godot").exists(),"Plan unexpectedly imported or started the application")
        actual_output=output/"actual oriented rgba"
        actual=run(bat_command("000WATERLAB.bat",'-Fixture oriented -Profile rgba -Workers 1 -Seconds 10 -Output "'+str(actual_output)+'"'),
            addon,output/"actual-wrapper.log",1200,True,
            extra_env={"ANGLE_DEFAULT_PLATFORM":"swiftshader","LIBGL_ALWAYS_SOFTWARE":"1"})
        row={"status":"FAIL","fixture":"waterlab-oriented","rgba":True,"process":actual}
        report["cases"].append(row);save()
        campaign=read_json(actual_output/"comparison.json")
        require(actual["natural_zero_exit"] and campaign["status"]=="recorded" and len(campaign["cases"])==1,
            "Actual owner wrapper failed; original raw results retained")
        case=campaign["cases"][0]
        require(case["status"]=="recorded" and case["fixture"]["name"]=="waterlab-oriented"
            and case["profile"]=="waterlab-rgba" and case["base_package"]["arm"]=="water-transition-007"
            and case["observer_arm"]=="selected-007" and case["package_arm"]=="water-transition-007",
            "Owner wrapper actual identity differs")
        require(case["import"]["outside_measurement"] is True and case["import"]["ordinary_smoke_reexecuted"] is False,
            "Fresh import preparation was absent or ordinary campaign was repeated")
        require(all(value=="" for value in case["launched_renderer_override_values"].values())
            and {"ANGLE_DEFAULT_PLATFORM","LIBGL_ALWAYS_SOFTWARE"}.issubset(case["removed_inherited_renderer_override_names"]),
            "Inherited software override was not locally cleared")
        directory=actual_output/case["case"]
        checked_case=reader.read_case(directory,manifest,HELPER_SHA,"waterlab-oriented",True,
            case["requested_environment"],10,expected_source=SOURCE,expected_tree=TREE)
        write(directory/"independent-control-readback.json",checked_case)
        require(campaign["source_integrity_before"]["status"]==campaign["source_integrity_after"]["status"]=="PASS"
            and campaign["source_integrity_after"]["manifest_identity_unchanged"] is True
            and campaign["addon_integrity_before"]["status"]==campaign["addon_integrity_after"]["status"]=="PASS",
            "Wrapper source or helper identity changed")
        require(sha(directory/"gameplay.json")==case["raw_sha256"],"Raw population hash differs")
        row.update(status="PASS",strict_reader=checked_case,campaign_sha256=sha(actual_output/"comparison.json"),
            helper_sha256=HELPER_SHA,hardware=case["hardware"],source_integrity_after=campaign["source_integrity_after"],
            import_preparation=case["import"],scope="One actual external owner route; no GPU ranking or full campaign repeated")
        require(sha(package_root/"PACKAGE.json")==MANIFEST and
            (package_root/"PACKAGE.sha256").read_text(encoding="ascii").strip()==MANIFEST,
            "Sealed package manifest changed")
        for name,digest in manifest["files_sha256"].items():
            require(sha(package_root/name)==digest,"Sealed immutable input changed: "+name)
        for name,digest in index["files_sha256"].items():
            require(sha(addon/name)==digest,"Additive helper changed: "+name)
        require(sha(outer)==CARRIER["sha256"] and sha(inner)==PACKAGE["sha256"]
            and sha(addon_zip)==product_record["sha256"],"A sealed archive changed")
        report["status"]="PASS";report["source_runtime_unchanged"]=True
        report["sealed_evaluator_unchanged"]=True;report["addon_unchanged"]=True
    except Exception as error:
        report["status"]="FAIL";report["errors"].append(type(error).__name__+": "+str(error))
    save()
    print("WATERLAB_OWNER_VALIDATION",json.dumps({key:report.get(key) for key in ("status","errors","cases","source_runtime_unchanged")}),flush=True)
    return report

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--product",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    parser.add_argument("--request",type=Path,required=True)
    args=parser.parse_args()
    result=validate(args.product,args.output,args.request)
    raise SystemExit(0 if result["status"]=="PASS" else 1)
if __name__=="__main__":main()
