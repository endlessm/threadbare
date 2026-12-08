-- SPDX-FileCopyrightText: The Threadbare Authors
-- SPDX-License-Identifier: MPL-2.0

--[[

Aseprite script to export each layer of the active sprite as sprite
sheets, one horizontal PNG per layer and tag.

The PNGs are written next to the .aseprite file, named
<file title>-<tag>-<layer>.png. For example, the layer hair_001 of
threadling.aseprite, in its tag idle, becomes
threadling-idle-hair_001.png. Existing PNGs are overwritten.

- Layers whose name starts with "xxx" are skipped. Use them for
  references, palettes and templates that aren't exported.
- A tag is skipped for a layer that has no cels in the frames of that
  tag, so no empty sheets are written. For example, only the legs of
  the threadling have walk frames.

This is how the body parts of the threadlings in
scenes/game_elements/characters/npcs/components/ are made. Edit
threadling.aseprite, then run this from the root of the repository
to update the PNGs:

  aseprite -b scenes/game_elements/characters/npcs/components/threadling.aseprite --script tools/export-character-parts.lua

Or with the file open in Aseprite, run it from File > Scripts, after
copying it to the scripts folder (File > Scripts > Open Scripts
Folder).

]]

local sprite = app.sprite

if not sprite then
   return print("No active sprite")
end

local directory = app.fs.filePath(sprite.filename)
local title = app.fs.fileTitle(sprite.filename)

-- Whether the layer has any cel in the frames of the tag.
local function has_cels_in_tag(layer, tag)
   for frame = tag.fromFrame.frameNumber, tag.toFrame.frameNumber do
      if layer:cel(frame) then
         return true
      end
   end
   return false
end

for _, layer in ipairs(sprite.layers) do
   if not layer.name:find("^xxx") then
      for _, tag in ipairs(sprite.tags) do
         if has_cels_in_tag(layer, tag) then
            local file_name = title .. "-" .. tag.name .. "-" .. layer.name .. ".png"
            app.command.ExportSpriteSheet{
               ui=false,
               recent=false,
               askOverwrite=false,
               type=SpriteSheetType.HORIZONTAL,
               textureFilename=app.fs.joinPath(directory, file_name),
               layer=layer.name,
               tag=tag.name,
            }
         end
      end
   end
end
