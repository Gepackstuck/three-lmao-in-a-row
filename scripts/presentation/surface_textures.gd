extends RefCounted

const MAP_SIZE := 128
const NORMAL_STRENGTH := 1.8

static var _normal_texture: ImageTexture


static func normal_map_texture() -> ImageTexture:
	if _normal_texture != null:
		return _normal_texture
	var image := Image.create(MAP_SIZE, MAP_SIZE, false, Image.FORMAT_RGB8)
	var eps := 1.0 / float(MAP_SIZE)
	for y in MAP_SIZE:
		var v := float(y) / float(MAP_SIZE)
		for x in MAP_SIZE:
			var u := float(x) / float(MAP_SIZE)
			var height := _height(u, v)
			var dx := _height(u + eps, v) - _height(u - eps, v)
			var dy := _height(u, v + eps) - _height(u, v - eps)
			var normal := Vector3(-dx * NORMAL_STRENGTH, -dy * NORMAL_STRENGTH, 1.0).normalized()
			image.set_pixel(
				x,
				y,
				Color(normal.x * 0.5 + 0.5, normal.y * 0.5 + 0.5, normal.z * 0.5 + 0.5, 1.0)
			)
	image.generate_mipmaps()
	_normal_texture = ImageTexture.create_from_image(image)
	return _normal_texture


static func _height(u: float, v: float) -> float:
	var value := 0.0
	value += sin(u * TAU * 2.0 + sin(v * TAU * 2.0) * 0.8) * 0.4
	value += cos(v * TAU * 2.0 + sin(u * TAU * 3.0) * 0.55) * 0.28
	value += sin((u + v) * TAU * 3.0) * 0.14
	return value
