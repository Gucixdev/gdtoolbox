#include <gdextension_interface.h>
#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/godot.hpp>

#include "checkpoint.h"
#include "frame_buffer.h"
#include "fsm.h"
#include "hfsm.h"
#include "input_buffer.h"
#include "jump.h"
#include "lod.h"
#include "smarthitboxes/hitbox.h"
#include "smarthitboxes/hitbox_frames.h"
#include "smarthitboxes/hurtbox.h"
#include "templates/cardgame.h"
#include "templates/movers.h"
#include "templates/rts.h"
#include "templates/turnbased.h"

using namespace godot;
using namespace toolbox;

static void toolbox_init(ModuleInitializationLevel p_level) {
	if (p_level != MODULE_INITIALIZATION_LEVEL_SCENE) {
		return;
	}
	GDREGISTER_CLASS(FsmState);
	GDREGISTER_CLASS(Fsm);
	GDREGISTER_CLASS(Hfsm);
	GDREGISTER_CLASS(InputBuffer);
	GDREGISTER_CLASS(FrameBuffer);
	GDREGISTER_CLASS(Checkpoints);
	GDREGISTER_CLASS(Lod);
	GDREGISTER_CLASS(HierarchyLod);
	GDREGISTER_CLASS(CoyoteJump);
	GDREGISTER_CLASS(XJump);
	GDREGISTER_CLASS(Hurtbox);
	GDREGISTER_CLASS(Hitbox);
	GDREGISTER_CLASS(HitboxFrames);
	GDREGISTER_CLASS(PlatformerMover);
	GDREGISTER_CLASS(TopDownMover);
	GDREGISTER_CLASS(FirstPersonController);
	GDREGISTER_CLASS(ThirdPersonController);
	GDREGISTER_CLASS(TurnBased);
	GDREGISTER_CLASS(CardGame);
	GDREGISTER_CLASS(RtsController);
}

static void toolbox_term(ModuleInitializationLevel) {}

extern "C" GDExtensionBool GDE_EXPORT toolbox_library_init(GDExtensionInterfaceGetProcAddress p_get_proc_address, const GDExtensionClassLibraryPtr p_library, GDExtensionInitialization *r_initialization) {
	GDExtensionBinding::InitObject init_obj(p_get_proc_address, p_library, r_initialization);
	init_obj.register_initializer(toolbox_init);
	init_obj.register_terminator(toolbox_term);
	init_obj.set_minimum_library_initialization_level(MODULE_INITIALIZATION_LEVEL_SCENE);
	return init_obj.init();
}
