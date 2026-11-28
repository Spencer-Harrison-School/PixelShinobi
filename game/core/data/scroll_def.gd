class_name ScrollDef
extends Resource
## A reward scroll. Scrolls are generic across runs (decision #32).

enum Kind { JUTSU, SEAL, RANK_UP, TECHNIQUE }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var kind: Kind = Kind.JUTSU
## Draft weight: higher shows up more often. Forbidden jutsu scrolls should be low.
@export var weight: float = 1.0

@export_group("Jutsu / rank-up")
## JUTSU: the jutsu it teaches. RANK_UP: the jutsu it ranks up (null = the player picks one).
@export var jutsu: JutsuDef

@export_group("Seal")
## SEAL: the passive effect's id, resolved by the seal system (milestone 2).
@export var seal_effect: StringName
@export var seal_params: Dictionary = {}

@export_group("Technique")
## TECHNIQUE: a compatible move added to the active style library. Legacy source id is metadata.
@export var technique_move: TaijutsuMove
@export var technique_from: StringName
@export var technique_input: TaijutsuStyle.ComboInput = TaijutsuStyle.ComboInput.HEAVY
