class_name HudLayout
extends RefCounted

## Shared by the HUD and camera, so the interactive board never lives under UI.
const RAIL_WIDTH := 264.0
const HAND_LEFT := 296.0
const HAND_HEIGHT := 198.0
const BOARD_TOP := 230.0
const RIGHT_WIDTH := 296.0
const LEVER_CLEARANCE := 96.0

static func ui_scale(viewport_size: Vector2) -> float:
	return maxf(0.25, minf(1.0, minf(viewport_size.x / 1280.0, viewport_size.y / 720.0)))

static func board_rect(viewport_size: Vector2, aiming: bool = false) -> Rect2:
	var scale := ui_scale(viewport_size)
	var left := HAND_LEFT * scale
	var top := BOARD_TOP * scale
	var right := viewport_size.x - (RIGHT_WIDTH + 32.0 + LEVER_CLEARANCE) * scale
	var bottom := viewport_size.y - (166.0 if aiming else 20.0) * scale
	return Rect2(Vector2(left, top), Vector2(maxf(right - left, 1.0), maxf(bottom - top, 1.0)))
