#!/usr/bin/env python3
"""Execute the packaged Compatibility UI and verify retained rendered frames."""
import argparse, hashlib, json, os, subprocess, time
from pathlib import Path
def sha(path): return hashlib.sha256(path.read_bytes()).hexdigest()

def main(args):
    args.output.mkdir(parents=True,exist_ok=False)
    log=args.output/"rendered.log"
    env=os.environ | {"PIXELFLYERS_RENDERED_EVIDENCE":str(args.output.resolve())}
    command=[str(args.godot.resolve()),"--path",str(args.project.resolve()),"--rendering-method","gl_compatibility","--rendering-driver","opengl3_angle" if os.name=="nt" else "opengl3","--render-thread","safe","--script","res://tests/pixelflyers/test_flight_rendered.gd","--","--pixelflyers"]
    begun=time.monotonic()
    with log.open("w",encoding="utf-8") as stream:
        process=subprocess.run(command,stdout=stream,stderr=subprocess.STDOUT,env=env,timeout=180)
    text=log.read_text(encoding="utf-8",errors="replace")
    if process.returncode!=0 or "SCRIPT ERROR" in text or "Parse Error" in text: raise ValueError("Rendered application failed; original log retained")
    receipt=json.loads((args.output/"receipt.json").read_text(encoding="utf-8"))
    if receipt.get("passed") is not True or receipt.get("source_commit")!=os.environ.get("CYBERSAND_SOURCE_REVISION") or len(receipt.get("captures",[]))!=6: raise ValueError("Rendered source/frames did not pass")
    native_name="cybersand_native.windows.x86_64.dll" if os.name=="nt" else "libcybersand_native.linux.x86_64.so"
    if receipt.get("native_sha256")!=sha(args.project/"addons/cybersand_native/bin"/native_name): raise ValueError("Rendered native runtime differs")
    for image in receipt["captures"]:
        path=args.output/(image["name"]+".png")
        if image["width"]<400 or image["height"]<400 or image["sampled_colors"]<16 or image["sha256"]!=sha(path): raise ValueError("Missing, truncated or substituted rendered frame")
    result={"passed":True,"wall_seconds":round(time.monotonic()-begun,6),"test_sha256":sha(args.project/"tests/pixelflyers/test_flight_rendered.gd"),"log_sha256":sha(log),"receipt_sha256":sha(args.output/"receipt.json"),"source_commit":receipt["source_commit"],"native_sha256":receipt["native_sha256"],"context":receipt["context"]}
    (args.output/"verified.json").write_text(json.dumps(result,indent=2)+"\n",encoding="utf-8")
    print(json.dumps(result))

if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    for name in ("godot","project","output"): parser.add_argument("--"+name,type=Path,required=True)
    main(parser.parse_args())
