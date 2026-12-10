-- SPDX-FileCopyrightText: The Threadbare Authors
-- SPDX-License-Identifier: MPL-2.0

--[[

Aseprite script to export a sprite in every colourway, as horizontal
sprite sheets, one PNG per tag and colourway.

The source .aseprite file is drawn with key colors. When exporting, each
key color is replaced by the color of the same role in the colourway,
taken from a palette in assets/first_party/palettes/. The palette
entries are named <colourway>-<role>, for example Blue-Main. The source
file is not changed: the colors are replaced in a copy of the sprite.

Each source is listed in SOURCES below, with:

- palettes: the .gpl palettes with the colourways. Their entries are
  looked up together, in order.
- keys: the key color of each role, as drawn in the source file.
- fixed: optional, key colors replaced by the same palette entry in
  every colourway, by entry name. For example the eye yellows.
- contrast: optional, a second set of roles that take the colors of
  another colourway. It has the key color of each role in keys, and
  in colourways the other colourway for each exported one. For
  example the yarn of a KnitWitch.
- colourways: the colourways to export, as named in the palette.
- original: optional, a colourway name for exporting the key colors
  as drawn, without recoloring. For example "Original".
- tags: the tags to export. Other tags in the file are left out.
- layers: optional, the layers to show (true) or hide (false). Other
  layers keep their visibility in the file. A source can be listed
  more than once, with different layers, to export variants of the
  same character.
- crop: optional, the rectangle of the canvas to export, as
  { x, y, width, height }. For example a 128 x 128 corner of a bigger
  canvas.
- columns: optional, the number of columns of the sprite sheet. By
  default the frames are in a single row.
- file_name: the name of each PNG, written next to the .aseprite file.
  {tag} and {colourway} are replaced by their names in lowercase, with
  underscores instead of spaces and hyphens. Grey is written gray, as
  in the existing file names.

A frame that is the same as the previous one is exported once. In the
source file, link the cels of the frames that repeat: a frame is the
same as the previous one when the cel of every shown layer is linked to
the cel before it, or both are empty. The frames of each sheet, with
their region and how many frames each one lasts, are written to
<name>.sheets.json next to the .aseprite file, with the PNG files of
each sheet. Run tools/update_sprite_frames.gd in the Godot editor
afterwards, to update the SpriteFrames that use the PNGs.

Existing PNGs are overwritten. Run it from the root of the repository,
for example:

  aseprite -b scenes/game_elements/characters/enemies/throwing_enemy/components/InkDrinker.aseprite --script tools/export-colourways.lua

Or with the file open in Aseprite, run it from File > Scripts, after
copying it to the scripts folder (File > Scripts > Open Scripts
Folder). Aseprite asks for permission to read the palette files.

]]

local ENEMY_COLOURWAYS = { "Blue", "Green", "Yellow", "Red", "Purple", "Grey" }
local LOOM_PALETTE = "assets/first_party/palettes/loom.gpl"
-- The buildings come in the five colourways of the Eternal Loom, drawn
-- with the blue one as key colors.
local BUILDING_COLOURWAYS = { "Blue", "Yellow", "Red", "Purple", "Green" }
local BUILDING_KEYS = { Main = "#3691A6", Shade = "#386889", Light = "#5FC0BF" }
local STORYVORE_SOURCE = "scenes/game_elements/characters/enemies/guard/components/Storyvore.aseprite"
local STORYVORE_KEYS = { Main = "#637451", Shade = "#4B5C48", Light = "#85925C" }
local ANIMAL_COLOURWAYS = {
   "Blue-Pale", "Green-Pale", "Yellow-Pale", "Orange-Pale", "Red-Pale", "Pink-Pale", "Purple-Pale",
   "Blue-Dark", "Green-Dark", "Yellow-Dark", "Orange-Dark", "Red-Dark", "Pink-Dark", "Purple-Dark",
   "White", "Grey", "Brown-Pale", "Brown-Dark",
}
local ANIMALS_PALETTE = "assets/first_party/palettes/animals.gpl"
local WONDERWING_SOURCE = "assets/first_party/wildlife/wonderwing/WonderWing.aseprite"
local WONDERWING_KEYS = { Main = "#D55DA9", Shade = "#77628D", Light = "#F0A2C4" }
local KNITWITCH_SOURCE = "scenes/game_elements/props/checkpoint/components/KnitWitch.aseprite"
local KNITWITCH_KEYS = { Main = "#A089BA", Shade = "#695B8C", Light = "#CDA9D0" }
-- The yarn takes a contrasting colourway from the same tier.
local KNITWITCH_YARN = {
   keys = { Main = "#FFEE59", Shade = "#B89462", Light = "#D8C572", ["Yarn-Deep"] = "#5F4D48" },
   colourways = {
      ["Blue-Pale"] = "Pink-Pale",
      ["Green-Pale"] = "Orange-Pale",
      ["Yellow-Pale"] = "Purple-Pale",
      ["Orange-Pale"] = "Blue-Pale",
      ["Red-Pale"] = "Green-Pale",
      ["Pink-Pale"] = "Blue-Pale",
      ["Purple-Pale"] = "Yellow-Pale",
      ["Blue-Dark"] = "Pink-Dark",
      ["Green-Dark"] = "Orange-Dark",
      ["Yellow-Dark"] = "Purple-Dark",
      ["Orange-Dark"] = "Blue-Dark",
      ["Red-Dark"] = "Green-Dark",
      ["Pink-Dark"] = "Blue-Dark",
      ["Purple-Dark"] = "Yellow-Dark",
      White = "Blue-Dark",
      Grey = "Yellow-Dark",
      ["Brown-Pale"] = "Green-Pale",
      ["Brown-Dark"] = "Green-Dark",
   },
}

local SOURCES = {
   {
      source = "scenes/game_elements/characters/enemies/throwing_enemy/components/InkDrinker.aseprite",
      palettes = { LOOM_PALETTE },
      keys = { Main = "#A07476", Shade = "#744C56", Light = "#C1A597" },
      colourways = ENEMY_COLOURWAYS,
      tags = { "Idle", "Walk", "Attack", "Defeated" },
      file_name = "inkdrinker_{tag}_{colourway}.png",
   },
   {
      source = STORYVORE_SOURCE,
      palettes = { LOOM_PALETTE },
      keys = STORYVORE_KEYS,
      colourways = ENEMY_COLOURWAYS,
      tags = { "Idle", "Walk", "Attack" },
      layers = {
         Right = true,
         Torch = false,
         ["Fire 1"] = false,
         ["Fire 2"] = false,
         ["Fire 3"] = false,
         Light = false,
      },
      file_name = "storyvore_{tag}_{colourway}.png",
   },
   {
      source = STORYVORE_SOURCE,
      palettes = { LOOM_PALETTE },
      keys = STORYVORE_KEYS,
      colourways = ENEMY_COLOURWAYS,
      tags = { "Idle", "Walk", "Attack" },
      layers = {
         Right = false,
         Torch = true,
         ["Fire 1"] = true,
         ["Fire 2"] = true,
         ["Fire 3"] = true,
         Light = true,
      },
      file_name = "storyvoretorch_{tag}_{colourway}.png",
   },
   {
      source = "scenes/game_elements/characters/enemies/memorymoth/components/MemoryMoth.aseprite",
      palettes = { LOOM_PALETTE, "assets/first_party/palettes/memorymoths.gpl" },
      keys = {
         Main = "#E7872A",
         Shade = "#D55827",
         Light = "#F4A32C",
         Fur = "#D4A993",
         ["Fur-Shade"] = "#B87F7F",
         ["Fur-Light"] = "#E6BE9E",
      },
      fixed = {
         ["#E4BB6B"] = "Eye-Yellow",
         ["#D9A266"] = "Eye-Yellow-Shade",
         ["#D9A066"] = "Eye-Yellow-Shade",
      },
      colourways = ENEMY_COLOURWAYS,
      original = "Original",
      tags = { "Idle", "Walk", "Attack", "Defeated" },
      file_name = "memorymoth_{tag}_{colourway}.png",
   },
   {
      source = "assets/first_party/collectibles/spools.aseprite",
      palettes = { "assets/first_party/palettes/core_threads.gpl" },
      keys = {
         Highlight = "#FFEC8E",
         Light = "#FFD815",
         ["Body-Light"] = "#FFC714",
         Body = "#E8B50D",
         Dark = "#7C6003",
         Deep = "#604901",
      },
      colourways = { "Imagination", "Memory", "Spirit" },
      tags = { "Spool" },
      file_name = "{colourway}.png",
   },
   {
      source = KNITWITCH_SOURCE,
      palettes = { ANIMALS_PALETTE, "assets/first_party/palettes/knitwitches.gpl" },
      keys = KNITWITCH_KEYS,
      contrast = KNITWITCH_YARN,
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Idle", "Appear" },
      layers = { Ball = true, Left = true, Weave = true, Thread = true, Right = true },
      file_name = "knitwitch_{tag}_{colourway}.png",
   },
   {
      source = KNITWITCH_SOURCE,
      palettes = { ANIMALS_PALETTE, "assets/first_party/palettes/knitwitches.gpl" },
      keys = KNITWITCH_KEYS,
      contrast = KNITWITCH_YARN,
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Idle", "Appear" },
      layers = { Ball = false, Left = false, Weave = false, Thread = false, Right = false },
      file_name = "knitwitch_noknit_{tag}_{colourway}.png",
   },
   {
      source = "assets/first_party/wildlife/bobblebleat/BobbleBleat.aseprite",
      palettes = { ANIMALS_PALETTE },
      -- The light wool is drawn with a key color, so it doesn't match
      -- the white of the eyes.
      keys = { Main = "#E8D5BA", Shade = "#C9AC9F", Light = "#FAFAFA" },
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Idle", "Annoy" },
      file_name = "bobblebleat_{tag}_{colourway}.png",
   },
   {
      source = "assets/first_party/wildlife/spindlehop/SpindleHop.aseprite",
      palettes = { ANIMALS_PALETTE },
      keys = { Main = "#A1C3CE", Shade = "#71889C", Light = "#C3EBE3" },
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Idle" },
      file_name = "spindlehop_{tag}_{colourway}.png",
   },
   {
      source = "assets/first_party/wildlife/capycorn/CapyCorn.aseprite",
      palettes = { ANIMALS_PALETTE, "assets/first_party/palettes/capycorns.gpl" },
      keys = { Main = "#B8A17B", Shade = "#8E6C4F", Deep = "#655C54" },
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Idle" },
      file_name = "capycorn_{tag}_{colourway}.png",
   },
   {
      source = WONDERWING_SOURCE,
      palettes = { ANIMALS_PALETTE },
      keys = WONDERWING_KEYS,
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Air loop" },
      columns = 11,
      file_name = "wonderwing_{tag}_{colourway}.png",
   },
   {
      source = WONDERWING_SOURCE,
      palettes = { ANIMALS_PALETTE },
      keys = WONDERWING_KEYS,
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Flower loop 1" },
      crop = { 64, 64, 128, 128 },
      file_name = "wonderwing_{tag}_{colourway}.png",
   },
   {
      source = WONDERWING_SOURCE,
      palettes = { ANIMALS_PALETTE },
      keys = WONDERWING_KEYS,
      colourways = ANIMAL_COLOURWAYS,
      tags = { "Flower loop 2" },
      crop = { 64, 64, 128, 128 },
      columns = 8,
      file_name = "wonderwing_{tag}_{colourway}.png",
   },
   {
      source = "scenes/game_elements/props/buildings/house/components/PatchworkHouse.aseprite",
      palettes = { LOOM_PALETTE },
      keys = BUILDING_KEYS,
      colourways = BUILDING_COLOURWAYS,
      tags = { "Whole 1", "Whole 2", "Whole 3", "Whole 4", "Damaged", "Ruined" },
      file_name = "patchwork_house_{tag}_{colourway}.png",
   },
   {
      source = "scenes/game_elements/props/buildings/house/components/WoolHouse.aseprite",
      palettes = { LOOM_PALETTE },
      keys = BUILDING_KEYS,
      colourways = BUILDING_COLOURWAYS,
      tags = { "Whole 1", "Whole 2", "Whole 3", "Damaged", "Ruined" },
      file_name = "wool_house_{tag}_{colourway}.png",
   },
   {
      source = "scenes/game_elements/props/buildings/inkkeep/components/InkKeep.aseprite",
      palettes = { LOOM_PALETTE },
      keys = BUILDING_KEYS,
      colourways = BUILDING_COLOURWAYS,
      tags = { "InkKeep" },
      file_name = "inkkeep_{colourway}.png",
   },
   {
      source = "scenes/game_elements/props/buildings/tower/components/Tower.aseprite",
      palettes = { LOOM_PALETTE },
      keys = BUILDING_KEYS,
      colourways = BUILDING_COLOURWAYS,
      tags = { "Tower" },
      file_name = "tower_{colourway}.png",
   },
   {
      source = "scenes/game_elements/props/buildings/ruined_tower/components/RuinedTower.aseprite",
      palettes = { LOOM_PALETTE },
      keys = BUILDING_KEYS,
      colourways = BUILDING_COLOURWAYS,
      tags = { "Crumbling", "Collapsed" },
      file_name = "ruined_tower_{tag}_{colourway}.png",
   },
   {
      source = "scenes/game_elements/props/buildings/sacred_sewing_machine/components/SacredSewingMachine.aseprite",
      palettes = { LOOM_PALETTE },
      keys = BUILDING_KEYS,
      colourways = BUILDING_COLOURWAYS,
      tags = { "Idle", "Sewing", "Drawer" },
      -- The 20 idle frames in one row would be wider than 4096 pixels.
      columns = 10,
      file_name = "sacred_sewing_machine_{tag}_{colourway}.png",
   },
}

local function fail(message)
   error(message, 0)
end

local function forward_slashes(path)
   return (path:gsub("\\", "/"))
end

-- The entries of SOURCES for the sprite, and the root of the repository.
local function find_sources(filename)
   local path = forward_slashes(filename)
   -- Make it absolute, for files opened with a path relative to the current
   -- directory.
   if not path:match("^/") and not path:match("^%a:/") then
      path = forward_slashes(app.fs.joinPath(app.fs.currentPath, path))
   end
   path = forward_slashes(app.fs.normalizePath(path))
   local entries = {}
   local root
   for _, entry in ipairs(SOURCES) do
      local suffix = "/" .. entry.source
      if path:sub(-#suffix) == suffix then
         table.insert(entries, entry)
         root = path:sub(1, -#suffix - 1)
      end
   end
   return entries, root
end

local function pixel_from_hex(hex, alpha)
   local red, green, blue = hex:match("^#(%x%x)(%x%x)(%x%x)$")
   if not red then
      fail("Not a color like #A07476: " .. hex)
   end
   return app.pixelColor.rgba(tonumber(red, 16), tonumber(green, 16), tonumber(blue, 16), alpha or 255)
end

-- The colors of a GIMP palette by entry name, read the way Aseprite reads
-- them: a fourth number is the alpha when there is a "Channels: RGBA" line.
local function read_palette(path)
   local file = io.open(path, "r")
   if not file then
      fail("Can't open the palette " .. path)
   end
   local colors = {}
   local has_alpha = false
   local line_number = 0
   for raw_line in file:lines() do
      line_number = line_number + 1
      local line = raw_line:match("^%s*(.-)%s*$")
      if line_number == 1 then
         if line ~= "GIMP Palette" then
            file:close()
            fail(path .. " is not a GIMP palette")
         end
      elseif line == "" or line:sub(1, 1) == "#" then
         -- Comment or empty line.
      elseif not line:match("^%d") then
         local property, value = line:match("^([^:]+):%s*(.-)$")
         if property == "Channels" then
            has_alpha = value == "RGBA"
         end
      else
         local red, green, blue, alpha, name
         if has_alpha then
            red, green, blue, alpha, name = line:match("^(%d+)%s+(%d+)%s+(%d+)%s+(%d+)%s*(%S*)")
         else
            red, green, blue, name = line:match("^(%d+)%s+(%d+)%s+(%d+)%s*(%S*)")
            alpha = 255
         end
         if not red then
            file:close()
            fail(path .. ":" .. line_number .. ": not a color: " .. line)
         end
         if name ~= "" then
            colors[name] = app.pixelColor.rgba(tonumber(red), tonumber(green), tonumber(blue), tonumber(alpha))
         end
      end
   end
   file:close()
   return colors
end

-- The colors of all the palettes of the entry, by entry name.
local function read_palettes(entry, root)
   local colors = {}
   for _, palette_path in ipairs(entry.palettes) do
      for name, color in pairs(read_palette(app.fs.joinPath(root, palette_path))) do
         if colors[name] then
            fail("The palettes of " .. entry.source .. " repeat the entry " .. name)
         end
         colors[name] = color
      end
   end
   return colors
end

-- For each colourway, a table from key pixel to colourway pixel.
local function colourway_maps(entry, palette_colors)
   local function lookup(entry_name)
      local target = palette_colors[entry_name]
      if not target then
         fail("The palettes " .. table.concat(entry.palettes, ", ") .. " have no " .. entry_name)
      end
      return target
   end

   local maps = {}
   for _, colourway in ipairs(entry.colourways) do
      local map = {}
      for role, key in pairs(entry.keys) do
         map[pixel_from_hex(key)] = lookup(colourway .. "-" .. role)
      end
      for key, entry_name in pairs(entry.fixed or {}) do
         map[pixel_from_hex(key)] = lookup(entry_name)
      end
      if entry.contrast then
         local other = entry.contrast.colourways[colourway]
         if not other then
            fail(entry.source .. " has no contrast colourway for " .. colourway)
         end
         for role, key in pairs(entry.contrast.keys) do
            map[pixel_from_hex(key)] = lookup(other .. "-" .. role)
         end
      end
      maps[colourway] = map
   end
   return maps
end

local function file_name_part(name)
   local part = name:lower():gsub("[%s%-]+", "_")
   if part == "grey" then
      part = "gray"
   end
   return part
end

local function find_tag(target_sprite, tag_name)
   for _, tag in ipairs(target_sprite.tags) do
      if tag.name == tag_name then
         return tag
      end
   end
end

-- The layer with that name, also inside groups.
local function find_layer(layers, layer_name)
   for _, layer in ipairs(layers) do
      if layer.name == layer_name then
         return layer
      end
      if layer.isGroup then
         local found = find_layer(layer.layers, layer_name)
         if found then
            return found
         end
      end
   end
end

-- Whether the layer is shown, with all the groups that it is in.
local function is_shown(layer, target_sprite)
   while layer ~= target_sprite do
      if not layer.isVisible then
         return false
      end
      layer = layer.parent
   end
   return true
end

-- The shown image layers of the sprite, also inside groups.
local function shown_image_layers(target_sprite)
   local found = {}
   local function add(layers)
      for _, layer in ipairs(layers) do
         if layer.isGroup then
            add(layer.layers)
         elseif layer.isImage and is_shown(layer, target_sprite) then
            table.insert(found, layer)
         end
      end
   end
   add(target_sprite.layers)
   return found
end

-- Whether the frame is the same as the previous one: the cels of every shown
-- layer are linked, or both empty.
local function repeats_previous(layers, frame_number)
   for _, layer in ipairs(layers) do
      local previous, cel = layer:cel(frame_number - 1), layer:cel(frame_number)
      if (previous == nil) ~= (cel == nil) then
         return false
      end
      if cel and previous.image.id ~= cel.image.id then
         return false
      end
   end
   return true
end

-- Delete the frames of the tags that repeat the previous one, and return how
-- many frames each remaining frame of each tag lasts, by tag name.
local function merge_repeated_frames(target_sprite, tag_names)
   local layers = shown_image_layers(target_sprite)
   local repeated = {}
   for _, tag_name in ipairs(tag_names) do
      local tag = find_tag(target_sprite, tag_name)
      for frame_number = tag.fromFrame.frameNumber + 1, tag.toFrame.frameNumber do
         if repeats_previous(layers, frame_number) then
            repeated[frame_number] = true
         end
      end
   end

   local durations = {}
   for _, tag_name in ipairs(tag_names) do
      local tag = find_tag(target_sprite, tag_name)
      local tag_durations = {}
      for frame_number = tag.fromFrame.frameNumber, tag.toFrame.frameNumber do
         if repeated[frame_number] and frame_number > tag.fromFrame.frameNumber then
            tag_durations[#tag_durations] = tag_durations[#tag_durations] + 1
         else
            table.insert(tag_durations, 1)
         end
      end
      durations[tag_name] = tag_durations
   end

   -- From the last one, so the numbers of the other frames don't change. The
   -- tags are shortened with them.
   for frame_number = #target_sprite.frames, 1, -1 do
      if repeated[frame_number] then
         target_sprite:deleteFrame(frame_number)
      end
   end
   return durations
end

-- The region of each frame in the sprite sheet, as { x, y, width, height }.
local function sheet_regions(frame_count, width, height, columns)
   local regions = {}
   for index = 0, frame_count - 1 do
      local column, row = index, 0
      if columns then
         column, row = index % columns, index // columns
      end
      table.insert(regions, { column * width, row * height, width, height })
   end
   return regions
end

local function json_string(text)
   return '"' .. text:gsub('[%c"\\]', function(character)
      return string.format("\\u%04x", character:byte())
   end) .. '"'
end

-- Write the sheets to a JSON file, laid out one frame and one file per line.
local function write_sheets(path, sheets)
   local lines = { "{", '  "sheets": [' }
   for sheet_index, sheet in ipairs(sheets) do
      table.insert(lines, "    {")
      table.insert(lines, '      "tag": ' .. json_string(sheet.tag) .. ",")
      table.insert(lines, '      "files": [')
      for index, file_name in ipairs(sheet.files) do
         table.insert(lines, "        " .. json_string(file_name) .. (index < #sheet.files and "," or ""))
      end
      table.insert(lines, "      ],")
      table.insert(lines, '      "frames": [')
      for index, frame in ipairs(sheet.frames) do
         table.insert(lines, string.format(
            '        { "region": [%d, %d, %d, %d], "duration": %d }%s',
            frame.region[1], frame.region[2], frame.region[3], frame.region[4],
            frame.duration,
            index < #sheet.frames and "," or ""
         ))
      end
      table.insert(lines, "      ]")
      table.insert(lines, "    }" .. (sheet_index < #sheets and "," or ""))
   end
   table.insert(lines, "  ]")
   table.insert(lines, "}")

   local file = io.open(path, "w")
   if not file then
      fail("Can't write " .. path)
   end
   file:write(table.concat(lines, "\n") .. "\n")
   file:close()
end

-- Replace the colors of every cel of the copy, starting from the original
-- images, so that each colourway is made from the key colors.
local function recolor(originals, map)
   local rgba = app.pixelColor.rgba
   local red, green, blue, alpha = app.pixelColor.rgbaR, app.pixelColor.rgbaG, app.pixelColor.rgbaB, app.pixelColor.rgbaA
   for cel, original in pairs(originals) do
      local recolored = original:clone()
      for pixel in recolored:pixels() do
         local value = pixel()
         local target = map[value]
         if target then
            pixel(target)
         else
            -- Semi-transparent pixels of a key color take the color of its
            -- role, and keep their alpha.
            local a = alpha(value)
            if a > 0 and a < 255 then
               target = map[rgba(red(value), green(value), blue(value), 255)]
               if target then
                  pixel(rgba(red(target), green(target), blue(target), a))
               end
            end
         end
      end
      cel.image = recolored
   end
end

-- Export every colourway of one entry of SOURCES, from a copy of the sprite.
-- Add the sheets of each tag to sheets.
local function export_entry(source_sprite, entry, root, data_file_name, sheets)
   for _, tag_name in ipairs(entry.tags) do
      if not find_tag(source_sprite, tag_name) then
         fail(source_sprite.filename .. " has no tag " .. tag_name)
      end
   end
   for layer_name in pairs(entry.layers or {}) do
      if not find_layer(source_sprite.layers, layer_name) then
         fail(source_sprite.filename .. " has no layer " .. layer_name)
      end
   end

   local maps = colourway_maps(entry, read_palettes(entry, root))
   local directory = app.fs.filePath(source_sprite.filename)

   local copy = Sprite(source_sprite)
   if entry.crop then
      copy:crop(table.unpack(entry.crop))
   end
   for layer_name, is_visible in pairs(entry.layers or {}) do
      find_layer(copy.layers, layer_name).isVisible = is_visible
   end
   local durations = merge_repeated_frames(copy, entry.tags)
   local originals = {}
   for _, cel in ipairs(copy.cels) do
      if cel.layer.isImage and not cel.layer.isTilemap then
         originals[cel] = cel.image:clone()
      end
   end

   local colourways = {}
   if entry.original then
      table.insert(colourways, entry.original)
      maps[entry.original] = {}
   end
   for _, colourway in ipairs(entry.colourways) do
      table.insert(colourways, colourway)
   end

   local sheet_by_tag = {}
   for _, tag_name in ipairs(entry.tags) do
      local tag_durations = durations[tag_name]
      local regions = sheet_regions(#tag_durations, copy.width, copy.height, entry.columns)
      local frames = {}
      for index, duration in ipairs(tag_durations) do
         table.insert(frames, { region = regions[index], duration = duration })
      end
      sheet_by_tag[tag_name] = { tag = tag_name, files = {}, frames = frames }
      table.insert(sheets, sheet_by_tag[tag_name])
   end

   app.sprite = copy
   for _, colourway in ipairs(colourways) do
      recolor(originals, maps[colourway])
      for _, tag_name in ipairs(entry.tags) do
         local file_name = entry.file_name
            :gsub("{tag}", file_name_part(tag_name))
            :gsub("{colourway}", file_name_part(colourway))
         app.command.ExportSpriteSheet{
            ui=false,
            recent=false,
            askOverwrite=false,
            type=entry.columns and SpriteSheetType.ROWS or SpriteSheetType.HORIZONTAL,
            columns=entry.columns or 0,
            textureFilename=app.fs.joinPath(directory, file_name),
            dataFilename=data_file_name,
            tag=tag_name,
         }
         table.insert(sheet_by_tag[tag_name].files, file_name)
         print("Exported " .. file_name)
      end
   end
   copy:close()
end

local sprite = app.sprite
if not sprite then
   return print("No active sprite")
end

local entries, root = find_sources(sprite.filename)
if #entries == 0 then
   fail(sprite.filename .. " is not listed in SOURCES of export-colourways.lua")
end
if sprite.colorMode ~= ColorMode.RGB then
   fail("Only RGB sprites can be recolored")
end

-- Without the UI, Aseprite prints the sprite sheet data to the output when
-- no data file is given. Write it to a temporary file instead.
local data_file_name = ""
if not app.isUIAvailable then
   data_file_name = app.fs.joinPath(app.fs.tempPath, "export-colourways.json")
end

local sheets = {}
for _, entry in ipairs(entries) do
   export_entry(sprite, entry, root, data_file_name, sheets)
end
local sheets_path = app.fs.joinPath(app.fs.filePath(sprite.filename), app.fs.fileTitle(sprite.filename) .. ".sheets.json")
write_sheets(sheets_path, sheets)
print("Wrote " .. app.fs.fileName(sheets_path))

app.sprite = sprite
if data_file_name ~= "" then
   os.remove(data_file_name)
end
