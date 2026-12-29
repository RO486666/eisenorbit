#include "register_types.h"

#include "core/object/class_db.h"
#include "kern.h"

void initialize_kern_module(ModuleInitializationLevel p_level) {
	if (p_level == MODULE_INITIALIZATION_LEVEL_SCENE) {
		GDREGISTER_CLASS(Kern);
	}
}

void uninitialize_kern_module(ModuleInitializationLevel p_level) {
}
