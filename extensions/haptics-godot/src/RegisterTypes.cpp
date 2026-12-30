#include "ParametricHaptics.hpp"

#include <godot_cpp/classes/engine.hpp>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

namespace
{
// OpenXRAPI owns a registered wrapper and frees it.
Xenu::ParametricHaptics *s_haptics = nullptr;
}

void initialize(ModuleInitializationLevel p_level)
{
    // CORE: OpenXR asks its wrappers which extensions they want as it starts, at SERVERS.
    if (p_level == ModuleInitializationLevel::MODULE_INITIALIZATION_LEVEL_CORE)
    {
        ClassDB::register_class<Xenu::ParametricHaptics>();
        s_haptics = memnew(Xenu::ParametricHaptics);
        s_haptics->register_extension_wrapper();
    }
    else if (p_level == ModuleInitializationLevel::MODULE_INITIALIZATION_LEVEL_SCENE)
    {
        Engine::get_singleton()->register_singleton("ParametricHaptics", s_haptics);
    }
}

void uninitialize(ModuleInitializationLevel p_level)
{
    if (p_level != ModuleInitializationLevel::MODULE_INITIALIZATION_LEVEL_SCENE)
    {
        return;
    }
    Engine::get_singleton()->unregister_singleton("ParametricHaptics");
    s_haptics = nullptr;
}

extern "C"
{
    GDExtensionBool GDE_EXPORT haptics_godot_library_init(GDExtensionInterfaceGetProcAddress p_gde_get_proc_address,
                                                          const GDExtensionClassLibraryPtr p_library,
                                                          GDExtensionInitialization *r_initialization)
    {
        godot::GDExtensionBinding::InitObject init_obj(p_gde_get_proc_address, p_library, r_initialization);

        init_obj.register_initializer(initialize);
        init_obj.register_terminator(uninitialize);
        init_obj.set_minimum_library_initialization_level(
            godot::ModuleInitializationLevel::MODULE_INITIALIZATION_LEVEL_CORE);
        return init_obj.init();
    }
}
