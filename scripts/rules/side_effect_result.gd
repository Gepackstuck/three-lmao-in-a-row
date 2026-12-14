class_name SideEffectResult
extends RefCounted

var effect_id: StringName
var effect_name: String = ""
var description: String = ""
var effect_type: SideEffectResource.SideEffectType = SideEffectResource.SideEffectType.POSITIVE_SCORE
var applied: bool = false
var cancelled: bool = false
var replacement_id: StringName
var affected_cells: Array[Vector2i] = []
var status_cells: Array[Vector2i] = []
var charges_changed: int = 0
var score_changed: int = 0
var cards_changed: int = 0
var gravity_changed: bool = false
var soft_lock_shuffled: bool = false
