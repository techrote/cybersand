#!/usr/bin/env python3
"""One bounded Windows validation of an external add-on against sealed Kit004.

There are only two application cases: actual B and selected cache-OFF at five
seconds/one worker. Exact existing source/runtime bytes are reused. Other
profiles receive syntax and executable-plan checks, not new gameplay claims.
"""
from __future__ import annotations
import argparse,hashlib,json,os,subprocess,time,zipfile
from pathlib import Path
from assemble_comparison_004 import download,safe_names,require
from build_physical_supplement import NAME,sha
HERE=Path(__file__).resolve().parent
ARTIFACT=16478630533
OUTER_SHA="0687d030f217f857ff1f3a4c3fecec41c996f3669239f323b01d30a1c05bba4a"
KIT_SHA="6188e6c2dd7617d392e2e48284c9e856b463e7a8742e61ae6e6983c41de50620"
KIT_BYTES=200105780

def run(command,cwd,log,timeout,application):
    env={key:value for key,value in os.environ.items()
         if key.lower() not in ("psmodulepath","github_token","gh_token")}
    started=time.monotonic();proc=None;timed_out=False
    with log.open("xb") as stream:
        proc=subprocess.Popen(command,cwd=cwd,stdin=subprocess.DEVNULL,stdout=stream,
                              stderr=subprocess.STDOUT,env=env,shell=False)
        try:proc.wait(timeout=timeout)
        except subprocess.TimeoutExpired:
            timed_out=True
            if proc.poll() is None:
                subprocess.run(["taskkill","/PID",str(proc.pid),"/T","/F"],
                               stdout=stream,stderr=subprocess.STDOUT,check=False,timeout=30)
                proc.wait(timeout=30)
    return {"command":command,"returncode":proc.returncode,"timed_out":timed_out,
            "natural_zero_exit":not timed_out and proc.returncode==0,
            "seconds":time.monotonic()-started,"log_sha256":sha(log),
            "application_execution":application}

def validate(product,output):
    require(os.name=="nt","Actual Windows is required")
    output=Path(output).resolve();output.mkdir(parents=True,exist_ok=False)
    product=Path(product).resolve(strict=True)
    report={"schema":"cybersand007.physical-supplement-windows-validation.v1",
        "status":"running","cases":[],"helpers":[],"errors":[],"physical_acceptance":False,
        "merge_authorized":False,"software_frame_ranking":False,"application_cases_expected":2}
    report_path=output/"SUPPLEMENT-VALIDATION.json"
    def save():
        report_path.write_text(json.dumps(report,indent=2,sort_keys=True)+"\n",encoding="utf-8")
    save()
    try:
        product_record=json.loads((product/"ADDON-PRODUCT.json").read_text())
        addon_zip=product/product_record["file"]
        require(sha(addon_zip)==product_record["sha256"],"Add-on product differs")
        addon_parent=output/"add on with spaces";addon_parent.mkdir()
        with zipfile.ZipFile(addon_zip) as archive:
            safe_names(archive.namelist());require(archive.testzip() is None,"Add-on CRC failed")
            archive.extractall(addon_parent)
        addon=addon_parent/NAME
        source_index=json.loads((addon/"SUPPLEMENT.json").read_text())
        require(sha(addon/"SUPPLEMENT.json")==product_record["manifest_sha256"],"Add-on manifest differs")
        report["product"]=product_record
        outer=output/"kit004-artifact.zip";download(ARTIFACT,outer,OUTER_SHA)
        products=output/"kit-original-product";products.mkdir()
        with zipfile.ZipFile(outer) as archive:
            safe_names(archive.namelist());require(archive.testzip() is None,"Sealed kit wrapper CRC failed")
            archive.extractall(products)
        inner=products/"CYBERSAND-007-Exact-Source-Comparison-Kit-004.zip"
        require(inner.stat().st_size==KIT_BYTES and sha(inner)==KIT_SHA,"Sealed original Kit004 differs")
        kit=output/"kit with spaces";kit.mkdir()
        with zipfile.ZipFile(inner) as archive:
            safe_names(archive.namelist());require(archive.testzip() is None,"Sealed Kit004 CRC failed")
            archive.extractall(kit)
        report["base"]={"artifact":ARTIFACT,"artifact_sha256":OUTER_SHA,"kit_sha256":KIT_SHA,"kit_bytes":KIT_BYTES,
                        "sealed_archive_unchanged":True}
        powershell=Path(os.environ["SystemRoot"])/"System32/WindowsPowerShell/v1.0/powershell.exe"
        parser_path=output/"parse-source.ps1"
        parser_path.write_text(
            "param([string]$Source,[string]$Output)\n"
            "$ErrorActionPreference='Stop'\n$tokens=$null;$errors=$null\n"
            "$null=[System.Management.Automation.Language.Parser]::ParseFile($Source,[ref]$tokens,[ref]$errors)\n"
            "$row=@{powershell=$PSVersionTable.PSVersion.ToString();errors=@($errors|ForEach-Object{$_.ToString()});source=$Source}\n"
            "$row|ConvertTo-Json -Depth 8|Set-Content -LiteralPath $Output -Encoding utf8\n"
            "if($PSVersionTable.PSVersion.Major -ne 5 -or $errors.Count -ne 0){exit 1}\n",encoding="utf-8")
        parse=run([str(powershell),"-NoLogo","-NoProfile","-ExecutionPolicy","Bypass","-File",str(parser_path),
                   "-Source",str(addon/"Compare-Extras.ps1"),"-Output",str(output/"PS5-SYNTAX.json")],
                  output,output/"syntax.log",60,False)
        report["helpers"].append({"name":"native-PS5-syntax",**parse});save()
        require(parse["natural_zero_exit"],"Native PS5 syntax failed")
        # Actual BAT verification exercises the corrected process-local module boundary.
        bat=addon/"002VERIFY-ADDON.bat"
        command='"'+os.environ["COMSPEC"]+'" /d /s /c ""'+str(bat)+'" -KitRoot "'+str(kit)+'""'
        checked=run(command,addon,output/"verify-bat.log",180,False)
        report["helpers"].append({"name":"actual-verify-bat",**checked});save()
        require(checked["natural_zero_exit"],"Actual add-on integrity BAT failed")
        prefix=[str(powershell),"-NoLogo","-NoProfile","-ExecutionPolicy","Bypass","-File",
                str(addon/"Compare-Extras.ps1"),"-KitRoot",str(kit)]
        planned=run(prefix+["-Choice","publication-pair","-PlanOnly","-Repetitions","1"],
                    addon,output/"publication-plan.log",180,False)
        report["helpers"].append({"name":"publication-pair-plan-no-application",**planned});save()
        require(planned["natural_zero_exit"],"Publication plan failed")
        plans=list((addon/"results").glob("*/CAMPAIGN.json"));require(len(plans)==1,"Unexpected pre-application result inventory")
        plan=json.loads(plans[0].read_text(encoding="utf-8-sig"))
        require(plan["status"]=="planned" and len(plan["plan"])==2 and plan["cases"]==[],
                "Executable plan accidentally claimed application execution")
        require([row["requested_environment"]["CYBERSAND_PROFILE_PRESENTATION_BOUNDARIES"] for row in plan["plan"]]==["0","1"],
                "Publication OFF/ON plan differs")
        report["publication_plan"]={"manifest_sha256":sha(plans[0]),"plan":plan["plan"],"application_execution":False}
        for choice,arm in (("b-palette-cache-off","published-B"),("selected-palette-cache-off","selected-007")):
            prior={p.parent.name for p in (addon/"results").glob("*/CAMPAIGN.json")}
            process=run(prefix+["-Choice",choice,"-Fixture","water","-View","source-default",
                               "-Workers","1","-Seconds","5","-Repetitions","1"],
                        addon,output/(choice+".log"),600,True)
            row={"choice":choice,"arm":arm,"status":"FAIL","process":process}
            try:
                fresh=[p for p in (addon/"results").glob("*/CAMPAIGN.json") if p.parent.name not in prior]
                require(len(fresh)==1,"Expected one actual fresh campaign")
                campaign=json.loads(fresh[0].read_text(encoding="utf-8-sig"))
                row["campaign_sha256"]=sha(fresh[0]);row["campaign_path"]=str(fresh[0].relative_to(output))
                require(process["natural_zero_exit"] and campaign["status"]=="PASS" and len(campaign["cases"])==1,
                        "Actual wrapper/observer case failed")
                case=fresh[0].parent/campaign["cases"][0]["path"]
                receipt_path=case/"SUPPLEMENT-RECEIPT.json"
                receipt=json.loads(receipt_path.read_text(encoding="utf-8-sig"))
                require(sha(receipt_path)==campaign["cases"][0]["receipt_sha256"],"Case receipt identity differs")
                require(receipt["status"]=="PASS" and receipt["base_package"]["arm"]==arm and
                        receipt["requested_environment"]["CYBERSAND_PALETTE_CACHE"]=="0" and
                        receipt["effective_environment"]["CYBERSAND_PALETTE_CACHE"]=="0","Actual cache OFF was not observed")
                for context in (receipt["presentation_before"],receipt["presentation_after"]):
                    require(context["_palette_cache_requested"] is False and context["palette_cache"]["active"] is False,
                            "Actual cache was not disabled")
                require(receipt["source_integrity_before"]["status"]==receipt["source_integrity_after"]["status"]=="PASS"
                        and receipt["helper_sources_unchanged"] is True,"Source/helper custody changed")
                require(receipt["hardware"]["required"] is False and receipt["hardware"]["physical_acceptance"] is False,
                        "Hosted route requested or asserted physical acceptance")
                raw_path=case/receipt["raw_path"];require(sha(raw_path)==receipt["raw_sha256"],"Raw population identity differs")
                row.update(status="PASS",receipt_sha256=sha(receipt_path),raw_sha256=sha(raw_path),
                           actual_cache=receipt["presentation_after"]["palette_cache"],
                           actual_environment=receipt["effective_environment"],hardware=receipt["hardware"],
                           frames=receipt["validation"]["frames"],native_ticks=receipt["fixture"]["native_ticks"],
                           source_integrity_after=receipt["source_integrity_after"])
            except Exception as error:
                row["error"]=type(error).__name__+": "+str(error)
            report["cases"].append(row);save();print("SUPPLEMENT_CASE",json.dumps(row),flush=True)
        require(len(report["cases"])==2 and all(row["status"]=="PASS" for row in report["cases"]),"At least one actual cache-OFF control failed")
        require(sha(inner)==KIT_SHA and sha(outer)==OUTER_SHA,"Original sealed archive bytes changed")
        report["status"]="PASS"
    except Exception as error:
        report["status"]="FAIL";report["errors"].append(type(error).__name__+": "+str(error))
    save();print("SUPPLEMENT_VALIDATION",json.dumps({key:report.get(key) for key in ("status","errors","cases")}),flush=True)
    return report

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--product",type=Path,required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    raise SystemExit(0 if validate(args.product,args.output)["status"]=="PASS" else 1)

if __name__=="__main__":
    main()
