# SPDX-FileCopyrightText: The Threadbare Authors
# SPDX-License-Identifier: MPL-2.0
@tool
class_name UpdateSpriteFrames
extends EditorScript
## Updates the [SpriteFrames] that use the sprite sheets exported by
## [code]tools/export-colourways.lua[/code]
##
## The export script writes a [code]<name>.sheets.json[/code] file next to each
## [code].aseprite[/code] file. It has the region of each frame in the sheets, and how many
## frames of the source it lasts, because a frame that repeats the previous one is exported
## once. Run this editor script after exporting, so the animations get those frames and
## durations.
## [br][br]
## An animation is updated when all its frames come from the same sheet, and it lasts as
## many frames as the sheet. So animations that show part of a sheet are left as they are.
## The rest of each animation, like its speed and loop, is kept.

const Util = preload("./util.gd")

const SHEETS_SUFFIX := ".sheets.json"


func _run() -> void:
	var sheets := read_all_sheets("res://")
	var saved := PackedStringArray()
	for tres_path: String in sprite_frames_using(sheets, "res://"):
		var result := update_sprite_frames(tres_path, sheets)
		if result.error != OK:
			push_error(result.message)
		elif result.saved:
			saved.append(tres_path)

	if saved.is_empty():
		print("The SpriteFrames are up to date.")
		return

	var filesystem := EditorInterface.get_resource_filesystem()
	for tres_path: String in saved:
		filesystem.update_file(tres_path)
		print("Updated ", tres_path)


## Read the [code].sheets.json[/code] files under [param folder]. Return the frames of each
## sheet by the path of its PNG, as an [Array] of [Dictionary] with the [code]region[/code]
## as a [Rect2] and the [code]duration[/code].
static func read_all_sheets(folder: String) -> Dictionary[String, Array]:
	var sheets: Dictionary[String, Array] = { }
	for path: String in Util.all_files(folder):
		if not path.ends_with(SHEETS_SUFFIX):
			continue
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not data is Dictionary or not data.get("sheets") is Array:
			push_error("%s has no sheets." % path)
			continue
		for sheet: Dictionary in data.sheets:
			var frames: Array[Dictionary] = []
			for frame: Dictionary in sheet.frames:
				var region: Array = frame.region
				frames.append(
					{
						"region": Rect2(region[0], region[1], region[2], region[3]),
						"duration": float(frame.duration),
					},
				)
			for file_name: String in sheet.files:
				sheets[path.get_base_dir().path_join(file_name)] = frames
	return sheets


## Return the [SpriteFrames] files under [param folder] that use any of the PNGs of
## [param sheets]. The files are read as text, because loading them is expensive.
static func sprite_frames_using(
	sheets: Dictionary[String, Array],
	folder: String,
) -> PackedStringArray:
	var png_path := RegEx.create_from_string('\\bpath="([^"]+\\.png)"')
	var paths := PackedStringArray()
	for path: String in Util.all_files(folder):
		if path.get_extension() != "tres":
			continue
		var text := FileAccess.get_file_as_string(path)
		if not text.begins_with('[gd_resource type="SpriteFrames"'):
			continue
		for found: RegExMatch in png_path.search_all(text):
			if sheets.has(found.get_string(1)):
				paths.append(path)
				break
	paths.sort()
	return paths


## Update the animations of the [SpriteFrames] at [param tres_path] that show a whole sheet
## of [param sheets]. If nothing changes, it isn't saved again, so its file doesn't change.
## Return a [Dictionary] with the [code]error[/code], a [code]message[/code] for it, and
## whether it was [code]saved[/code].
static func update_sprite_frames(
	tres_path: String,
	sheets: Dictionary[String, Array],
) -> Dictionary:
	var result := { "error": OK, "message": "", "saved": false }
	var loaded := ResourceLoader.load(tres_path, "", ResourceLoader.CACHE_MODE_IGNORE)
	var sprite_frames := loaded as SpriteFrames
	if not sprite_frames:
		result.error = ERR_FILE_UNRECOGNIZED
		result.message = "%s is not a SpriteFrames." % tres_path
		return result

	var changed := false
	for animation: StringName in sprite_frames.get_animation_names():
		var atlas := _sheet_of(sprite_frames, animation)
		if not atlas or not sheets.has(atlas.resource_path):
			continue
		var frames: Array = sheets[atlas.resource_path]
		if _is_same(sprite_frames, animation, frames):
			continue
		if _total_duration(sprite_frames, animation) != _sheet_duration(frames):
			push_warning(
				"%s: the %s animation doesn't last as many frames as %s, left as it is."
				% [tres_path, animation, atlas.resource_path],
			)
			continue

		sprite_frames.clear(animation)
		for frame: Dictionary in frames:
			var texture := AtlasTexture.new()
			texture.atlas = atlas
			texture.region = frame.region
			sprite_frames.add_frame(animation, texture, frame.duration)
		changed = true

	if not changed:
		return result

	var saving := Util.save_keeping_uid(sprite_frames, tres_path)
	result.error = saving.error
	result.message = saving.message
	result.saved = saving.error == OK
	return result


## Return the texture that all frames of [param animation] are regions of, or null if they
## aren't all regions of the same texture.
static func _sheet_of(sprite_frames: SpriteFrames, animation: StringName) -> Texture2D:
	var atlas: Texture2D = null
	for index in sprite_frames.get_frame_count(animation):
		var texture := sprite_frames.get_frame_texture(animation, index) as AtlasTexture
		if not texture or not texture.atlas:
			return null
		if atlas and texture.atlas != atlas:
			return null
		atlas = texture.atlas
	return atlas


static func _is_same(sprite_frames: SpriteFrames, animation: StringName, frames: Array) -> bool:
	if sprite_frames.get_frame_count(animation) != frames.size():
		return false
	for index in frames.size():
		var texture := sprite_frames.get_frame_texture(animation, index) as AtlasTexture
		if texture.region != frames[index].region:
			return false
		if sprite_frames.get_frame_duration(animation, index) != frames[index].duration:
			return false
	return true


static func _total_duration(sprite_frames: SpriteFrames, animation: StringName) -> float:
	var total := 0.0
	for index in sprite_frames.get_frame_count(animation):
		total += sprite_frames.get_frame_duration(animation, index)
	return total


static func _sheet_duration(frames: Array) -> float:
	var total := 0.0
	for frame: Dictionary in frames:
		total += frame.duration
	return total
