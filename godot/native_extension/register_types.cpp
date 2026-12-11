#include "cyber_native_cell_world.hpp"
#include "cyber_demo_bridge.hpp"
#include "cyber_world_generator.hpp"
#include "cyber_native_paint_planner.hpp"
#include "cyber_object_shard_lab.hpp"
#include "persistent_area_storage.hpp"
#if !defined(__EMSCRIPTEN__)
#include "cyber_native_cadence_wait.hpp"
#include "cyber_native_owner_policy.hpp"
#endif

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

void initialize_cybersand_native(ModuleInitializationLevel level) {
    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
    GDREGISTER_CLASS(CyberNativeCellWorld);
    GDREGISTER_CLASS(CyberDemoBridge);
    GDREGISTER_CLASS(CyberWorldGenerator);
    GDREGISTER_CLASS(CyberNativePaintPlanner);
    GDREGISTER_CLASS(CyberObjectShardLab);
    GDREGISTER_CLASS(CyberPersistentAreaStorage);
#if !defined(__EMSCRIPTEN__)
    GDREGISTER_CLASS(CyberNativeCadenceWait);
    GDREGISTER_CLASS(CyberNativeOwnerPolicy);
#endif
}

void uninitialize_cybersand_native(ModuleInitializationLevel level) {
    if (level != MODULE_INITIALIZATION_LEVEL_SCENE) return;
}

extern "C" {
GDExtensionBool GDE_EXPORT cybersand_native_library_init(
    GDExtensionInterfaceGetProcAddress get_proc_address,
    GDExtensionClassLibraryPtr library,
    GDExtensionInitialization* initialization) {
    GDExtensionBinding::InitObject init(get_proc_address, library, initialization);
    init.register_initializer(initialize_cybersand_native);
    init.register_terminator(uninitialize_cybersand_native);
    init.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
    return init.init();
}
}
