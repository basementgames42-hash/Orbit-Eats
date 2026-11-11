class_name CreditsMenu
extends MenuPanel
## Credits & licenses (opened from Settings): who made the game, Godot
## Engine's MIT license and its third-party components (required by the
## license), and the fonts used. Licence texts come from the engine itself
## and from license files next to the bundled assets.

const DEJAVU_LICENSE := "res://assets/fonts/LICENSE-DejaVu.txt"
const DEJAVU_URL := "https://dejavu-fonts.github.io/License.html"


func _build() -> void:
	var studio := str(BalanceDB.get_global("boot", {}).get("studio_name", ""))
	add_section("Credits")
	content.add_child(make_label("%s by %s." % [ProjectSettings.get_setting("application/config/name", "Orbit Eats"), studio], &"TitleLabel", true))
	content.add_child(make_label("Version %s. 3D models made in Blender; music and sound effects synthesised for the game." % ProjectSettings.get_setting("application/config/version", ""), &"MutedLabel", true))

	add_section("Godot Engine")
	content.add_child(make_label("This game uses Godot Engine, available under the following license:", &"MutedLabel", true))
	content.add_child(_mono(Engine.get_license_text()))
	var names: Array[String] = []
	for part: Dictionary in Engine.get_copyright_info():
		names.append(str(part.get("name", "")))
	content.add_child(make_label("Godot includes third-party components: " + ", ".join(names) + ". Their licenses follow.", &"MutedLabel", true))
	var licenses := Engine.get_license_info()
	for key in licenses:
		var card := make_card()
		var col := VBoxContainer.new()
		card.add_child(col)
		col.add_child(make_label(str(key), &"TitleLabel", true))
		col.add_child(_mono(str(licenses[key])))
		content.add_child(card)

	add_section("Fonts")
	content.add_child(make_label("DejaVu Sans Bold (symbol fallback): Bitstream Vera Fonts license; DejaVu changes are in the public domain.", &"MutedLabel", true))
	if FileAccess.file_exists(DEJAVU_LICENSE):
		content.add_child(_mono(FileAccess.get_file_as_string(DEJAVU_LICENSE)))
	else:
		content.add_child(make_label(DEJAVU_URL, &"MutedLabel", true))


func _mono(text: String) -> Label:
	var l := make_label(text.strip_edges(), &"", true)
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color(0.25, 0.27, 0.35))
	return l
