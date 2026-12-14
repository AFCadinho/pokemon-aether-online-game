extends RefCounted
## These renderers transitively preload the 3D attack textures. Load as a unit
## during 3D setup, so a first attack never has to open the texture pack.
const SourceMoveEffect = preload("res://scripts/battle/battle_ui/source_move_effect_3d.gd")
const ContactMoveEffect = preload("res://scripts/battle/battle_ui/contact_move_effect_3d.gd")
const ElectricMoveEffect = preload("res://scripts/battle/battle_ui/electric_move_effect_3d.gd")
const ThunderboltMoveEffect = preload("res://scripts/battle/battle_ui/thunderbolt_move_effect_3d.gd")
const FireStreamMoveEffect = preload("res://scripts/battle/battle_ui/fire_stream_move_effect_3d.gd")
const BubbleMoveEffect = preload("res://scripts/battle/battle_ui/bubble_move_effect_3d.gd")
const IceBeamMoveEffect = preload("res://scripts/battle/battle_ui/ice_beam_move_effect_3d.gd")
const ZMoveEffect = preload("res://scripts/battle/battle_ui/z_move_effect_3d.gd")
const StagedMoveEffect = preload("res://scripts/battle/battle_ui/staged_move_effect_3d.gd")
const BattlefieldMoveEffect = preload("res://scripts/battle/battle_ui/battlefield_move_effect_3d.gd")
const DracoMeteorEffect = preload("res://scripts/battle/battle_ui/draco_meteor_effect_3d.gd")
const BatchFourMoveEffect = preload("res://scripts/battle/battle_ui/batch_four_move_effect_3d.gd")
const LeafMoveEffect = preload("res://scripts/battle/battle_ui/leaf_move_effect_3d.gd")
const BallEffect = preload("res://scripts/battle/battle_ui/pokeball_effect_3d.gd")
const SubstituteModel = preload("res://scripts/battle/battle_ui/substitute_model_3d.gd")
