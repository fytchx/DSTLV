extends SceneTree
## Asset extractor: chroma-keys the flat magenta background out of an uploaded
## concept sheet and saves every separate piece as its own transparent PNG.
##
## Run: godot --headless --script scripts/tools/extract_sheet.gd -- <in> <out_dir> [prefix]
## Prints one line per piece with its source rectangle and size.

const MIN_AREA := 1200
const PAD := 4


func _init() -> void:
	var args: Array = OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("usage: -- <image> <out_dir> [prefix]")
		quit(1)
		return
	var source: String = args[0]
	var out_dir: String = args[1]
	var prefix: String = args[2] if args.size() > 2 else source.get_file().get_basename()

	var image := Image.load_from_file(source)
	if image == null:
		push_error("cannot load %s" % source)
		quit(1)
		return
	image.convert(Image.FORMAT_RGBA8)
	_key_magenta(image)

	var pieces: Array[Rect2i] = _pieces(image)
	DirAccess.make_dir_recursive_absolute(out_dir)
	var index: int = 0
	for rect: Rect2i in pieces:
		var piece: Image = image.get_region(rect)
		piece.clear_mipmaps()
		var path := "%s/%s_%02d.png" % [out_dir, prefix, index]
		piece.save_png(path)
		print("%s %dx%d @ %d,%d -> %s" % [path.get_file(), rect.size.x, rect.size.y,
			rect.position.x, rect.position.y, path])
		index += 1
	print("PIECES %d from %s" % [index, source])
	quit(0)


## Magenta becomes transparent on a soft edge, so JPEG ringing does not show
## as a pink halo: pixels with a little magenta keep partial alpha and have the
## magenta cast pulled out.
func _key_magenta(image: Image) -> void:
	for y in image.get_height():
		for x in image.get_width():
			var c: Color = image.get_pixel(x, y)
			var magenta: float = minf(c.r, c.b) - c.g
			if magenta <= 0.06:
				continue
			if magenta >= 0.30:
				c.a = 0.0
			else:
				var keep: float = (0.30 - magenta) / 0.24
				c.a *= keep
				c.r = maxf(0.0, c.r - magenta * 0.85)
				c.b = maxf(0.0, c.b - magenta * 0.85)
			image.set_pixel(x, y, c)


## Separate opaque pieces, each cropped to its own box. Pieces under MIN_AREA
## are JPEG speckle and are dropped.
func _pieces(image: Image) -> Array[Rect2i]:
	var width: int = image.get_width()
	var height: int = image.get_height()
	var seen := PackedByteArray()
	seen.resize(width * height)
	seen.fill(0)
	var found: Array[Rect2i] = []
	for start_y in height:
		for start_x in width:
			var index: int = start_y * width + start_x
			if seen[index] == 1 or image.get_pixel(start_x, start_y).a < 0.5:
				continue
			var min_x: int = start_x
			var max_x: int = start_x
			var min_y: int = start_y
			var max_y: int = start_y
			var area: int = 0
			var stack := PackedInt32Array([index])
			seen[index] = 1
			while not stack.is_empty():
				var current: int = stack[stack.size() - 1]
				stack.remove_at(stack.size() - 1)
				var cx: int = current % width
				var cy: int = current / width
				area += 1
				min_x = mini(min_x, cx)
				max_x = maxi(max_x, cx)
				min_y = mini(min_y, cy)
				max_y = maxi(max_y, cy)
				for offset: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0),
						Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + offset.x
					var ny: int = cy + offset.y
					if nx < 0 or ny < 0 or nx >= width or ny >= height:
						continue
					var neighbour: int = ny * width + nx
					if seen[neighbour] == 1 or image.get_pixel(nx, ny).a < 0.5:
						continue
					seen[neighbour] = 1
					stack.append(neighbour)
			if area < MIN_AREA:
				continue
			found.append(Rect2i(
				maxi(0, min_x - PAD), maxi(0, min_y - PAD),
				mini(width - 1, max_x + PAD) - maxi(0, min_x - PAD) + 1,
				mini(height - 1, max_y + PAD) - maxi(0, min_y - PAD) + 1))
	found.sort_custom(func(a: Rect2i, b: Rect2i) -> bool:
		if absi(a.position.y - b.position.y) > 40:
			return a.position.y < b.position.y
		return a.position.x < b.position.x)
	return found
