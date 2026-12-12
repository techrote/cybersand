extends SceneTree

# Same-process ABBA comparison of the exact two complete-plane scans. This is
# CPU elapsed time, not texture upload, native simulation or physical GPU time.
const Proof = preload("res://scripts/vapour_source_certificate.gd")
var rows := []
var failures := 0
func _init() -> void: run.call_deferred()
func run() -> void:
 var proof := Proof.new()
 for side in [512,1024,2048]:
  var plane := Image.create_empty(side,side,false,Image.FORMAT_RG8)
  plane.fill(Color(3.0/255.0,22.0/255.0,0,1))
  for n in range(44):
   var arm: String = ["literal","native","native","literal"][n%4]
   proof._native_seed_scan = arm == "native"
   var begin := Time.get_ticks_usec()
   var absent: bool = proof._no_seed(plane)
   var elapsed := Time.get_ticks_usec()-begin
   if not absent: failures += 1
   if n >= 4: rows.append({"side":side,"bytes":side*side*2,"arm":arm,"sequence":n,"usec":elapsed,"absent":absent})
 var result := {"schema":"cybersand.007.vapour-seed-scan.v1","scope":"complete detached-plane CPU scan; no native simulation or GPU timing","source_sha256":FileAccess.get_sha256("res://scripts/vapour_source_certificate.gd"),"native_sha256":FileAccess.get_sha256("res://addons/cybersand_native/bin/libcybersand_native.linux.x86_64.so"),"engine":Engine.get_version_info(),"cpu":OS.get_processor_name(),"failures":failures,"rows":rows}
 var output := FileAccess.open(OS.get_environment("CYBERSAND_007_SCAN_OUTPUT"),FileAccess.WRITE)
 output.store_string(JSON.stringify(result))
 print("VAPOUR_SCAN_BENCH: ",rows.size()," samples, ",failures," failures")
 quit(failures)
