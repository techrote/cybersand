extends SceneTree
# Local rendered comparison; not owner hardware qualification.
var checks:int=0
var failures:Array[String]=[]
var samples:Array[Dictionary]=[]
func _initialize()->void:call_deferred("_run")
func check(value:bool,label:String)->void:
 checks+=1
 if not value:failures.append(label);printerr("GRAPHICAL_REFERENCE_FAIL "+label)
func key(code:Key,pressed:bool)->void:
 var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=pressed
 Input.parse_input_event(event);Input.flush_buffered_events()
func _run()->void:
 check(DisplayServer.get_name()!="headless","actual display")
 root.size=Vector2i(1920,1080)
 check(change_scene_to_file("res://pixeltanks.tscn")==OK,"ordinary Workshop opens")
 await process_frame;await process_frame
 var workshop:Node=current_scene
 check(workshop._mechanogenesis,"mechanogenesis mode")
 check(not workshop._consolidated_soil_button.button_pressed,"legacy default remains")
 var runtime:Node=workshop.runtime
 for consolidated:bool in [false,true]:
  workshop._worlds.select(workshop.Worlds.ENVIRONMENTS.find("cargo_route"))
  workshop._recommend_canvas(workshop._worlds.selected)
  workshop._vehicles.select(workshop._vehicle_ids().find("mammoth"))
  workshop._consolidated_soil_button.button_pressed=consolidated
  workshop._open()
  check(runtime.active() and not runtime.failed,"actual scenario builds")
  check(bool(runtime.config.get("consolidated_shear",false))==consolidated,"selected profile active")
  for i:int in range(120):
   runtime.step({"brake":true},true)
   if i%20==0:await process_frame
  var first:Dictionary=runtime.observation()
  check(str(first.material.terramechanics.get("soil_profile",""))==("consolidated_shear_v1" if consolidated else ""),"native receipt matches selector")
  workshop._rearm=false;key(KEY_P,true);key(KEY_P,false);key(KEY_D,true);workshop._rearm=false
  var times:Array[float]=[]
  var stamp:int=Time.get_ticks_usec()
  for i:int in range(180):
   await RenderingServer.frame_post_draw
   var now:int=Time.get_ticks_usec()
   times.append((now-stamp)/1000.0);stamp=now
  key(KEY_D,false);key(KEY_P,true);key(KEY_P,false)
  var final:Dictionary=runtime.observation()
  check(runtime.paused and not runtime.failed and final.position.x>first.position.x+2.0,"actual drive and pause")
  times.sort()
  var output:String=OS.get_environment("CYBERSAND_PIXELTANKS_OUTPUT")
  var path:String=output.path_join("consolidated.png" if consolidated else "legacy.png")
  await process_frame;await RenderingServer.frame_post_draw
  var picture:Image=root.get_texture().get_image()
  check(not picture.is_empty() and picture.save_png(path)==OK,"actual framebuffer saved")
  samples.append({"profile":"consolidated" if consolidated else "legacy","frames":times.size(),"frame_ms_p50":times[int(times.size()*.5)],"frame_ms_p95":times[int(times.size()*.95)],"frame_ms_p99":times[int(times.size()*.99)],"travel":float(final.position.x-first.position.x),"semantic_steps":int(final.metrics.coupled_steps)-int(first.metrics.coupled_steps),"resolution":str(picture.get_size()),"metrics":final.metrics,"screenshot":path})
 runtime.close();check(not runtime.active(),"complete retirement")
 print("CONSOLIDATION_GRAPHICAL_REFERENCE "+JSON.stringify({"checks":checks,"failures":failures,"samples":samples,"owner_physically_qualified":false,"source":OS.get_environment("MECHANOGENESIS_SOURCE_SHA")}))
 quit(0 if failures.is_empty() else 1)
