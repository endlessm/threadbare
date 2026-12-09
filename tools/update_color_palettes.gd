# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name UpdateColorPalettes
extends EditorScript
## Updates the [ColorPalette] resources from the GIMP palettes in [const PALETTES_FOLDER]
##
## The brand palettes are kept as GIMP palettes ([code].gpl[/code]), which Aseprite loads.
## Godot can't load them, so run this editor script after changing them. Each
## [code]name.gpl[/code] is saved as a [code]name.tres[/code] [ColorPalette] next to it, which
## the [ColorPicker] can load from its palette menu.
## [br][br]
## A [ColorPalette] has no color names, so the names in the GIMP palette are left out.
## Palettes with a [code]Channels: RGBA[/code] line have a fourth number for the alpha, as
## Aseprite writes them.

const Util = preload("./util.gd")

## Where to look for GIMP palettes. Folders inside it are searched too.
const PALETTES_FOLDER := "res://assets/first_party/palettes"


func _run() -> void:
	var saved := PackedStringArray()
	for gpl_path: String in gimp_palettes(PALETTES_FOLDER):
		var result := update_color_palette(gpl_path)
		if result.error != OK:
			push_error(result.message)
		elif result.saved:
			saved.append(result.tres_path)

	if saved.is_empty():
		print("The color palettes in %s are up to date." % PALETTES_FOLDER)
		return

	var filesystem := EditorInterface.get_resource_filesystem()
	for tres_path: String in saved:
		filesystem.update_file(tres_path)
		print("Updated ", tres_path)


## Return the GIMP palettes under [param folder], sorted.
static func gimp_palettes(folder: String) -> PackedStringArray:
	var paths := PackedStringArray()
	for path: String in Util.all_files(folder):
		if path.get_extension().to_lower() == "gpl":
			paths.append(path)
	paths.sort()
	return paths


## Save the colors of the GIMP palette at [param gpl_path] as a [ColorPalette] next to it.
## If the [ColorPalette] already has the same colors, it isn't saved again, so its file
## doesn't change. Return a [Dictionary] with the [code]error[/code], a [code]message[/code]
## for it, the [code]tres_path[/code] and whether it was [code]saved[/code].
static func update_color_palette(gpl_path: String) -> Dictionary:
	var tres_path := gpl_path.get_basename() + ".tres"
	var result := { "error": OK, "message": "", "tres_path": tres_path, "saved": false }

	var parsed := parse_gimp_palette(gpl_path)
	if parsed.error != OK:
		result.error = parsed.error
		result.message = parsed.message
		return result

	var palette: ColorPalette
	if ResourceLoader.exists(tres_path):
		palette = ResourceLoader.load(tres_path, "", ResourceLoader.CACHE_MODE_IGNORE) as ColorPalette
		if not palette:
			result.error = ERR_FILE_UNRECOGNIZED
			result.message = "%s exists but is not a ColorPalette, not replaced." % tres_path
			return result
		if palette.colors == parsed.colors:
			return result
	else:
		palette = ColorPalette.new()

	palette.colors = parsed.colors
	var previous_uid := uid_in_file(tres_path)
	var error := ResourceSaver.save(palette, tres_path)
	if error != OK:
		result.error = error
		result.message = "Could not save %s: %s" % [tres_path, error_string(error)]
		return result

	# The editor keeps the uid when saving, or gives a new file one. Outside the editor,
	# saving writes no uid, so put back the previous one or create one.
	if uid_in_file(tres_path) == ResourceUID.INVALID_ID:
		var uid := previous_uid
		if uid == ResourceUID.INVALID_ID:
			uid = ResourceUID.create_id()
		error = ResourceSaver.set_uid(tres_path, uid)
		if error != OK:
			result.error = error
			result.message = "Could not set the uid of %s: %s" % [tres_path, error_string(error)]
			return result

	result.saved = true
	return result


## Return the uid written in the header of the text resource at [param tres_path], or
## [constant ResourceUID.INVALID_ID] if there is none. Outside the editor,
## [method ResourceLoader.get_resource_uid] only knows the uids of files that were in the
## project when it started, so the file is read instead.
static func uid_in_file(tres_path: String) -> int:
	var file := FileAccess.open(tres_path, FileAccess.READ)
	if not file:
		return ResourceUID.INVALID_ID
	var found := RegEx.create_from_string('\\buid="([^"]+)"').search(file.get_line())
	if not found:
		return ResourceUID.INVALID_ID
	return ResourceUID.text_to_id(found.get_string(1))


## Read the colors of the GIMP palette at [param gpl_path], following the format that
## Aseprite reads and writes. Return a [Dictionary] with the [code]error[/code], a
## [code]message[/code] for it, and the [code]colors[/code] as a [PackedColorArray].
static func parse_gimp_palette(gpl_path: String) -> Dictionary:
	var result := { "error": OK, "message": "", "colors": PackedColorArray() }

	var file := FileAccess.open(gpl_path, FileAccess.READ)
	if not file:
		result.error = FileAccess.get_open_error()
		result.message = "Could not open %s: %s" % [gpl_path, error_string(result.error)]
		return result

	var lines := file.get_as_text().split("\n")
	if lines[0].strip_edges() != "GIMP Palette":
		result.error = ERR_FILE_UNRECOGNIZED
		result.message = '%s is not a GIMP palette, its first line must be "GIMP Palette".' % [
			gpl_path,
		]
		return result

	var has_alpha := false
	for line_index in range(1, lines.size()):
		var line := lines[line_index].strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if not line[0].is_valid_int():
			# Properties like "Name: Core". Only the channels change how colors are read.
			var parts := line.split(":")
			if parts.size() == 2 and parts[0].strip_edges() == "Channels":
				has_alpha = parts[1].strip_edges() == "RGBA"
			continue

		var channel_count := 4 if has_alpha else 3
		var words := line.replace("\t", " ").split(" ", false)
		var channels := PackedInt32Array()
		for word: String in words.slice(0, channel_count):
			if not word.is_valid_int() or int(word) < 0 or int(word) > 255:
				break
			channels.append(int(word))
		if channels.size() < channel_count:
			result.error = ERR_PARSE_ERROR
			result.message = "%s:%d: expected %d numbers from 0 to 255, found: %s" % [
				gpl_path,
				line_index + 1,
				channel_count,
				line,
			]
			return result

		var alpha := channels[3] if has_alpha else 255
		result.colors.append(Color8(channels[0], channels[1], channels[2], alpha))

	return result
