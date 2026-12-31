#include "noyau_decor.h"
#include "noyau_funi.h"
#include "noyau_perches.h"
#include "noyau_remontee.h"
#include "outils_maillage.h"
#include "outils_texte.h"
#include "outils_voie.h"
#include "relief_hd.h"

#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/defs.hpp>
#include <godot_cpp/godot.hpp>

using namespace godot;

void initialiser_module(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(NoyauDecor);
	GDREGISTER_CLASS(NoyauFuni);
	GDREGISTER_CLASS(NoyauPerches);
	GDREGISTER_CLASS(NoyauRemontee);
	GDREGISTER_CLASS(OutilsMaillage);
	GDREGISTER_CLASS(OutilsTexte);
	GDREGISTER_CLASS(OutilsVoie);
	GDREGISTER_CLASS(ReliefHD);
}

void terminer_module(ModuleInitializationLevel p_level) {
}

extern "C" {
GDExtensionBool GDE_EXPORT perce_neige_init(GDExtensionInterfaceGetProcAddress p_get_proc_address,
		const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	godot::GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(initialiser_module);
	init_obj.register_terminator(terminer_module);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
}
