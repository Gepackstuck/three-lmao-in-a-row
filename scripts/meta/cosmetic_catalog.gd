class_name CosmeticCatalog
extends RefCounted

const CATEGORIES: Array[String] = ["palette", "board", "theme", "music", "title"]

const ITEMS: Dictionary = {
	"palette": [
		{
			"id": "default",
			"title": "СТАНДАРТ",
			"description": "Классическая палитра фишек.",
			"price": 0,
		},
		{
			"id": "neon",
			"title": "НЕОН",
			"description": "Яркие кислотные цвета фишек.",
			"price": 40,
		},
		{
			"id": "pastel",
			"title": "ПАСТЕЛЬ",
			"description": "Мягкие пастельные оттенки фишек.",
			"price": 60,
		},
		{
			"id": "sunset",
			"title": "ЗАКАТ",
			"description": "Тёплая закатная палитра фишек.",
			"price": 80,
		},
	],
	"board": [
		{
			"id": "default",
			"title": "ТЁМНЫЙ НЕОН",
			"description": "Стандартное фиолетово-синее поле.",
			"price": 0,
		},
		{
			"id": "synthwave",
			"title": "СИНТВЕЙВ",
			"description": "Розово-синие клетки доски.",
			"price": 50,
		},
		{
			"id": "emerald",
			"title": "ИЗУМРУД",
			"description": "Зелёная технологичная доска.",
			"price": 60,
		},
		{
			"id": "golden",
			"title": "ЗОЛОТАЯ ДОСКА",
			"description": "Тёплые золотые клетки доски.",
			"price": 80,
		},
	],
	"theme": [
		{
			"id": "default",
			"title": "КИСЛОТНОЕ НЕБО",
			"description": "Стандартный кислотный фон.",
			"price": 0,
		},
		{
			"id": "aurora",
			"title": "СЕВЕРНОЕ СИЯНИЕ",
			"description": "Зелёно-голубое небо с золотыми всполохами.",
			"price": 60,
		},
		{
			"id": "crimson",
			"title": "АЛЫЙ ЗАКАТ",
			"description": "Красное небо с оранжевыми облаками.",
			"price": 70,
		},
		{
			"id": "abyss",
			"title": "ГЛУБИНА",
			"description": "Тёмно-синее небо с холодными бликами.",
			"price": 80,
		},
	],
	"music": [
		{
			"id": "default",
			"title": "СТАНДАРТНЫЙ ТРЕК",
			"description": "Оригинальная процедурная музыка.",
			"price": 0,
		},
		{
			"id": "arcade",
			"title": "АРКАДА",
			"description": "Более быстрый и яркий музыкальный трек.",
			"price": 50,
		},
		{
			"id": "lofi",
			"title": "ЛОУ-ФАЙ",
			"description": "Более медленный и тёплый музыкальный трек.",
			"price": 60,
		},
	],
	"title": [
		{
			"id": "default",
			"title": "НОВИЧОК",
			"description": "Стартовый титул.",
			"price": 0,
		},
		{
			"id": "seeker",
			"title": "ИСКАТЕЛЬ ПРИКЛЮЧЕНИЙ",
			"description": "Титул для неутомимых исследователей.",
			"price": 30,
		},
		{
			"id": "combo_master",
			"title": "МАСТЕР КОМБО",
			"description": "Титул для любителей каскадов.",
			"price": 60,
		},
		{
			"id": "cell_legend",
			"title": "ЛЕГЕНДА КЛЕТОК",
			"description": "Титул для повелителей поля.",
			"price": 100,
		},
	],
}


static func all_items(category: String) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var raw: Variant = ITEMS.get(category, [])
	if raw is Array:
		var items: Array = raw
		for item_value in items:
			if item_value is Dictionary:
				var item: Dictionary = item_value
				result.append(item.duplicate(true))
	return result


static func item_by_id(category: String, item_id: String) -> Dictionary:
	var items := all_items(category)
	for item in items:
		if str(item.get("id", "")) == item_id:
			return item
	return {}


static func is_valid(category: String, item_id: String) -> bool:
	return not item_by_id(category, item_id).is_empty()


static func default_id(category: String) -> String:
	var items := all_items(category)
	if items.is_empty():
		return ""
	return str(items[0].get("id", "default"))


static func palette_colors(item_id: String) -> Dictionary:
	match item_id:
		"neon":
			return {
				GridManager.PieceType.RED: Color(1.0, 0.16, 0.42, 1.0),
				GridManager.PieceType.BLUE: Color(0.02, 0.86, 0.98, 1.0),
				GridManager.PieceType.GREEN: Color(0.1, 1.0, 0.56, 1.0),
				GridManager.PieceType.YELLOW: Color(1.0, 0.92, 0.08, 1.0),
				GridManager.PieceType.PURPLE: Color(0.74, 0.38, 1.0, 1.0),
				GridManager.PieceType.ORANGE: Color(1.0, 0.5, 0.06, 1.0),
			}
		"pastel":
			return {
				GridManager.PieceType.RED: Color(1.0, 0.56, 0.62, 1.0),
				GridManager.PieceType.BLUE: Color(0.52, 0.78, 1.0, 1.0),
				GridManager.PieceType.GREEN: Color(0.58, 0.94, 0.64, 1.0),
				GridManager.PieceType.YELLOW: Color(1.0, 0.9, 0.55, 1.0),
				GridManager.PieceType.PURPLE: Color(0.82, 0.66, 1.0, 1.0),
				GridManager.PieceType.ORANGE: Color(1.0, 0.74, 0.52, 1.0),
			}
		"sunset":
			return {
				GridManager.PieceType.RED: Color(0.96, 0.24, 0.34, 1.0),
				GridManager.PieceType.BLUE: Color(0.36, 0.36, 0.84, 1.0),
				GridManager.PieceType.GREEN: Color(0.26, 0.72, 0.48, 1.0),
				GridManager.PieceType.YELLOW: Color(1.0, 0.68, 0.18, 1.0),
				GridManager.PieceType.PURPLE: Color(0.64, 0.24, 0.7, 1.0),
				GridManager.PieceType.ORANGE: Color(1.0, 0.42, 0.18, 1.0),
			}
	return {
		GridManager.PieceType.RED: Color(1.0, 0.16, 0.26, 1.0),
		GridManager.PieceType.BLUE: Color(0.1, 0.52, 1.0, 1.0),
		GridManager.PieceType.GREEN: Color(0.16, 0.92, 0.38, 1.0),
		GridManager.PieceType.YELLOW: Color(1.0, 0.8, 0.14, 1.0),
		GridManager.PieceType.PURPLE: Color(0.62, 0.26, 1.0, 1.0),
		GridManager.PieceType.ORANGE: Color(1.0, 0.42, 0.08, 1.0),
	}


static func board_colors(item_id: String) -> Dictionary:
	match item_id:
		"synthwave":
			return {
				"underlay": Color(0.42, 0.08, 0.42, 1.0),
				"tile_a": Color(0.09, 0.05, 0.17, 1.0),
				"tile_b": Color(0.16, 0.08, 0.24, 1.0),
			}
		"emerald":
			return {
				"underlay": Color(0.06, 0.34, 0.22, 1.0),
				"tile_a": Color(0.035, 0.09, 0.07, 1.0),
				"tile_b": Color(0.06, 0.14, 0.1, 1.0),
			}
		"golden":
			return {
				"underlay": Color(0.44, 0.3, 0.06, 1.0),
				"tile_a": Color(0.1, 0.075, 0.03, 1.0),
				"tile_b": Color(0.15, 0.115, 0.05, 1.0),
			}
	return {
		"underlay": Color(0.3, 0.11, 0.58, 1.0),
		"tile_a": Color(0.055, 0.045, 0.13, 1.0),
		"tile_b": Color(0.088, 0.068, 0.195, 1.0),
	}


static func theme_colors(item_id: String) -> Dictionary:
	match item_id:
		"aurora":
			return {
				"color_deep": Color(0.01, 0.05, 0.08),
				"color_mid": Color(0.03, 0.12, 0.16),
				"tint_pink": Color(0.24, 0.86, 0.62),
				"tint_cyan": Color(0.12, 0.58, 0.72),
				"tint_gold": Color(0.78, 0.72, 0.3),
				"tint_violet": Color(0.34, 0.5, 0.94),
				"brightness": 0.88,
				"animation_speed": 0.24,
			}
		"crimson":
			return {
				"color_deep": Color(0.09, 0.01, 0.025),
				"color_mid": Color(0.22, 0.04, 0.08),
				"tint_pink": Color(0.92, 0.22, 0.2),
				"tint_cyan": Color(0.42, 0.18, 0.52),
				"tint_gold": Color(0.95, 0.45, 0.16),
				"tint_violet": Color(0.68, 0.14, 0.34),
				"brightness": 0.86,
				"animation_speed": 0.22,
			}
		"abyss":
			return {
				"color_deep": Color(0.006, 0.012, 0.04),
				"color_mid": Color(0.02, 0.055, 0.14),
				"tint_pink": Color(0.24, 0.36, 0.78),
				"tint_cyan": Color(0.08, 0.42, 0.72),
				"tint_gold": Color(0.42, 0.58, 0.86),
				"tint_violet": Color(0.22, 0.16, 0.62),
				"brightness": 0.74,
				"animation_speed": 0.16,
			}
	return {
		"color_deep": Color(0.018, 0.016, 0.05),
		"color_mid": Color(0.075, 0.042, 0.17),
		"tint_pink": Color(0.58, 0.1, 0.5),
		"tint_cyan": Color(0.07, 0.36, 0.6),
		"tint_gold": Color(0.75, 0.46, 0.16),
		"tint_violet": Color(0.36, 0.16, 0.78),
		"brightness": 0.82,
		"animation_speed": 0.2,
	}
