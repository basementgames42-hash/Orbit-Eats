extends SceneTree
## Builds the app icons from Blender renders (see BUILDING.md):
##   godot --headless --path . --script res://tools/make_icons.gd -- <full.png> <fg.png> <bg.png>
## full: the whole 1024 px icon; fg: captain/coins on transparent; bg: backdrop.
## Writes assets/icon/icon.png (1024), icon_512.png, icon_192.png, and the Android adaptive
## icon layers adaptive_fg_432.png / adaptive_bg_432.png (content kept inside
## the central safe zone, since launchers crop adaptive icons to shapes).


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage: -- <full.png> <fg.png> <bg.png>")
		quit(1)
		return
	var full := Image.load_from_file(args[0])
	var fg := Image.load_from_file(args[1])
	var bg := Image.load_from_file(args[2])
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/icon"))
	full.save_png("res://assets/icon/icon.png")
	var mid := full.duplicate() as Image
	mid.resize(512, 512, Image.INTERPOLATE_LANCZOS)
	mid.save_png("res://assets/icon/icon_512.png")  # project icon (web favicon) and Play's 512 px icon
	var small := full.duplicate() as Image
	small.resize(192, 192, Image.INTERPOLATE_LANCZOS)
	small.save_png("res://assets/icon/icon_192.png")
	var b := bg.duplicate() as Image
	b.resize(432, 432, Image.INTERPOLATE_LANCZOS)
	b.save_png("res://assets/icon/adaptive_bg_432.png")
	var canvas := Image.create(432, 432, false, Image.FORMAT_RGBA8)
	canvas.fill(Color(0, 0, 0, 0))
	var f := fg.duplicate() as Image
	f.convert(Image.FORMAT_RGBA8)
	f.resize(320, 320, Image.INTERPOLATE_LANCZOS)
	canvas.blend_rect(f, Rect2i(0, 0, 320, 320), Vector2i(56, 56))
	canvas.save_png("res://assets/icon/adaptive_fg_432.png")
	print("icons written")
	quit(0)
