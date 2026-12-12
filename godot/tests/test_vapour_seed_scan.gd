extends SceneTree

# The publication authority remains covered by test_vapour_zero_source_certificate.
# This test compares every material/condition byte with the retained conversion,
# including sources at each edge of a complete RG8 plane. It uses the real native
# detached-plane method; no mock domain or World state supplies the answer.
const Proof = preload("res://scripts/vapour_source_certificate.gd")
var assertions := 0
var failures := 0
var cases := 0
func _init() -> void: run.call_deferred()
func check(ok: bool, message: String) -> void:
 assertions += 1
 if not ok:
  failures += 1
  push_error(message)
func compare(proof: RefCounted, plane: Image, expected: bool, label: String) -> void:
 var literal: bool = proof._no_seed_literal(plane)
 var selected: bool = proof._no_seed(plane)
 check(literal == expected, label + " literal answer")
 check(selected == literal, label + " exact native/literal agreement")
 cases += 1
func run() -> void:
 var has_native: bool = ClassDB.class_exists("CyberNativeCellWorld") and ClassDB.class_has_method("CyberNativeCellWorld", "presentation_material_domain")
 check(has_native != OS.get_cmdline_user_args().has("--missing-native-helper"), "expected actual native helper availability")
 var proof := Proof.new()
 check(proof._native_seed_scan, "test must exercise selected native scan")
 for format in [Image.FORMAT_R8, Image.FORMAT_RG8]:
  var channels := 1 if format == Image.FORMAT_R8 else 2
  for material in range(256):
   var bytes := PackedByteArray()
   bytes.resize(256 * channels)
   for condition in range(256):
    bytes[condition*channels] = material
    if channels == 2: bytes[condition*channels+1] = condition
   compare(proof, Image.create_from_data(16,16,false,format,bytes), material not in [4,22], "all values %d/%d" % [channels,material])
  var bytes := PackedByteArray()
  bytes.resize(513*channels)
  bytes.fill(74)
  if channels == 2:
   for i in range(513): bytes[2*i+1] = 4 if i%2 else 22
  var plane := Image.create_from_data(513,1,false,format,bytes)
  compare(proof,plane,true,"condition-only sources")
  for position in [0,1,255,256,511,512]:
   for source in [4,22]:
    var changed := bytes.duplicate()
    changed[position*channels] = source
    compare(proof,Image.create_from_data(513,1,false,format,changed),false,"source edge %d/%d/%d" % [channels,position,source])
  proof._native_seed_scan = false
  compare(proof,plane,true,"explicit literal reference")
  proof._native_seed_scan = true
 # A complete large mixed plane exercises scan lanes and a non-four-cell tail.
 var mixed := PackedByteArray()
 mixed.resize(1025*1023*2)
 var rng := RandomNumberGenerator.new()
 rng.seed = 7007
 for i in range(mixed.size()): mixed[i] = rng.randi_range(0,255)
 compare(proof,Image.create_from_data(1025,1023,false,Image.FORMAT_RG8,mixed),false,"complete mixed plane")
 print("VAPOUR_SEED_SCAN: %d assertions, %d failures, %d exact cases" % [assertions,failures,cases])
 quit(failures)
