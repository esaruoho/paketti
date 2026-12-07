local separator = package.config:sub(1,1)  -- Gets \ for Windows, / for Unix
-- Global variable to control timed_require debug output (default: disabled)
PakettiTimedRequireDebug = true
-- ApplicationWindow frame constants.
-- Most exist since API 4 (Renoise 2.8). Three were added in API 5 (Renoise 3.0):
--   MIDDLE_FRAME_INSTRUMENT_SAMPLE_MODULATION
--   MIDDLE_FRAME_INSTRUMENT_PHRASE_EDITOR
--   MIDDLE_FRAME_INSTRUMENT_SAMPLE_EFFECTS
-- On API 4 the three API 5+ globals remain nil (Lua default).

-- Centralised API compatibility layer — loaded FIRST before everything else.
-- All pakettiSafe*() functions, PAKETTI_HAS_* flags, and pakettiSteps()
-- are defined in PakettiCompat.lua.
dofile(renoise.tool().bundle_path .. "PakettiCompat.lua")

sampleEditor = renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_EDITOR
patternEditor = renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR
pe = patternEditor
sampleMappings = renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_KEYZONES
mixer = renoise.ApplicationWindow.MIDDLE_FRAME_MIXER
midiEditor = renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_MIDI_EDITOR
lowerTrackdsp=renoise.ApplicationWindow.LOWER_FRAME_TRACK_DSPS
lowerAutomation=renoise.ApplicationWindow.LOWER_FRAME_TRACK_AUTOMATION
upperScopes=renoise.ApplicationWindow.UPPER_FRAME_TRACK_SCOPES
upperSpectrum=renoise.ApplicationWindow.UPPER_FRAME_MASTER_SPECTRUM

-- API 5+ frame constants — nil on Renoise 2.8
if PAKETTI_API >= 5 then
  sampleModulation = renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_MODULATION
  phraseEditor = renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_PHRASE_EDITOR
  phrase = phraseEditor
  sampleFX = renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_EFFECTS
end

function get_master_track_index()
  for index, track in ripairs(renoise.song().tracks) do
    if track.type == renoise.Track.TRACK_TYPE_MASTER then
      return index
    end
  end
end

function focus_sample_editor()
  renoise.app().window.active_middle_frame = renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_EDITOR
end

function showhidepatternmatrix()
  local window = renoise.app().window
  window.pattern_matrix_is_visible = not window.pattern_matrix_is_visible
end

-- Returns true when the Sample Editor is the active middle frame.
-- Single definition for the whole tool (was duplicated in Paketti0G01_Loader
-- and PakettiSamples).
function isSampleEditorVisible()
  return renoise.app().window.active_middle_frame == renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_EDITOR
end

-- Guard used by every sample-editing operation: returns song, sample when a
-- selected sample with actual audio exists, or false when it does not.
-- Callers use `local song, sample = validate_sample() if not song then return end`.
-- Single definition for the whole tool (was duplicated in PakettiHexSliceLoop
-- and PakettiSlice).
function validate_sample()
  local song = renoise.song()
  local sample = song.selected_sample
  if not sample or not sample.sample_buffer.has_sample_data then
    renoise.app():show_status("No sample selected or sample buffer empty")
    return false
  end
  return song, sample
end

-- True when instrument at `instrument_index` holds no samples, no plugin and no
-- MIDI output device. Single definition for the whole tool (was duplicated in
-- PakettiLoaders and PakettiRecorder).
function instrument_is_empty(instrument_index)
  local inst = renoise.song().instruments[instrument_index]
  local has_sample_data = false
  for sample in ipairs(inst.samples) do
    has_sample_data = has_sample_data or inst.samples[sample].sample_buffer.has_sample_data
  end
  if inst.plugin_properties.plugin_loaded or inst.midi_output_properties.device_name ~= "" or has_sample_data then
    return false
  else
    return true
  end
end

-- Returns the index of the first empty instrument, creating one at the end of
-- the list when every existing instrument is in use. Returns nil when the 255
-- instrument ceiling has been reached. Single definition for the whole tool
-- (was duplicated in PakettiLoaders and PakettiRecorder).
function search_empty_instrument()
  local proc = renoise.song()
  for empty_instrument = 1, #proc.instruments do
    local samples = false
    for i = 1, #proc.instruments[empty_instrument].samples do
      local temp_buffer = proc.instruments[empty_instrument].samples[i].sample_buffer
      if temp_buffer.has_sample_data then samples = true break end
    end
    local plugin = proc.instruments[empty_instrument].plugin_properties.plugin_loaded
    local midi_device = proc.instruments[empty_instrument].midi_output_properties.device_name
    if ((samples == false) and (plugin == false) and
        (midi_device == nil or midi_device == "")) then
      return empty_instrument
    end
  end
  if not canInsertInstrument() then
    renoise.app():show_status("Cannot create instrument: maximum of 255 instruments reached")
    return nil
  end
  proc:insert_instrument_at(#proc.instruments+1)
  return #proc.instruments
end

-- Thin horizontal divider for ViewBuilder dialogs. Takes the caller's
-- ViewBuilder explicitly instead of reading a module-level `vb` global.
-- Single definition for the whole tool (was duplicated in Paketti0G01_Loader
-- and PakettiMidiPopulator, each reading its own `vb`).
function horizontal_rule(vb)
  return vb:horizontal_aligner{mode="justify", width="100%",
    vb:space{width=2},
    vb:row{height=2, width="30%", style="panel"},
    vb:space{width=2}}
end

----------------------------------------------------------------------------------------------------------------------------------------
-- Helper function to create a vertical separator in ViewBuilder dialogs
-- Must be passed a ViewBuilder instance and returns the text view element
-- (style-safe version lives in PakettiCompat.lua as pakettiVertSep)
function vertsep(vb)
  if PAKETTI_HAS_STYLE then
    return vb:text{text="|", font="bold", style="strong", width=8}
  else
    return vb:text{text="|", font="bold", width=8}
  end
end

-- Convert decimal to hexadecimal string
-- Original from http://lua-users.org/lists/lua-l/2004-09/msg00054.html
-- Kept even though nothing in the repo calls it: PakettiMCP/tools/paketti.lua
-- dispatches any global by name via _G[fn_name] and enumerates pairs(_G) for
-- introspection, so this is still a reachable entry point.
function DEC_HEX(IN)
  local B,K,OUT,I,D=16,"0123456789ABCDEF","",0
  local sign=""
  IN=math.floor(tonumber(IN) or 0)
  if IN<0 then sign="-" IN=-IN end
  if IN==0 then return "0" end
  while IN>0 do
      I=I+1
      IN,D=math.floor(IN/B),(IN % B)+1
      OUT=string.sub(K,D,D)..OUT
  end
  return sign..OUT
end

-- Debug print
function dbug(msg)
 local base_types = {
 ["nil"]=true, ["boolean"]=true, ["number"]=true,
 ["string"]=true, ["thread"]=true, ["table"]=true
 }
 if not base_types[type(msg)] then oprint(msg)
 elseif type(msg) == 'table' then rprint(msg)
 else print(msg) end
end

-- Global function for truly random seeding - used throughout Paketti
function trueRandomSeed()
  math.randomseed(os.time())
  -- Add some additional random calls to further randomize the sequence
  math.random(); math.random(); math.random()
end

-- Global helper function to get proper temporary file path - fixes os.tmpname() issues
function pakettiGetTempFilePath(extension)
    extension = extension or ".tmp"
    local temp_dir = "/tmp"
    
    if os.platform() == "WINDOWS" then
        temp_dir = os.getenv("TEMP") or os.getenv("TMP") or "C:\\temp"
    else
        temp_dir = os.getenv("TMPDIR") or "/tmp"
    end
    
    -- Generate unique filename with timestamp and random suffix
    local timestamp = tostring(os.time())
    local random_suffix = math.random(100000, 999999)
    local filename = string.format("paketti_temp_%s_%d%s", timestamp, random_suffix, extension)
    
    return temp_dir .. separator .. filename
end

-- Global helper function to generate values following different curve types
-- Used for slice marker placement, volume curves, pitch curves, etc.
-- Parameters:
--   startValue: Starting value (e.g., frame 1)
--   endValue: Ending value (e.g., total frames)
--   intervals: Number of values to generate
--   curveType: Type of curve (see below)
--   debug: Optional boolean to enable debug printing (default: false)
-- Curve types:
--   "linear"       - Even spacing from start to end
--   "logarithmic"  - Front-loaded (fast start, slow end)
--   "exponential"  - Back-loaded (slow start, fast end)
--   "downParabola" - U-shape (valley in middle)
--   "upParabola"   - Inverted U (peak in middle)
--   "doublePeak"   - Two peaks at 25% and 75%
--   "doubleValley" - Two valleys at 25% and 75%
-- Returns: Table of rounded integer values
function PakettiGenerateCurve(startValue, endValue, intervals, curveType, debug)
    debug = debug or false
    local result = {}
    local range = endValue - startValue
    
    if debug then
        print("PakettiGenerateCurve: Start=" .. tostring(startValue) .. 
              " End=" .. tostring(endValue) .. 
              " Intervals=" .. tostring(intervals) .. 
              " CurveType=" .. tostring(curveType))
    end
    
    -- Handle edge cases
    if intervals < 1 then
        if debug then print("PakettiGenerateCurve: No intervals requested") end
        return result
    end
    
    if intervals == 1 then
        table.insert(result, math.floor(startValue + 0.5))
        return result
    end
    
    for i = 0, intervals - 1 do
        local t = i / (intervals - 1)
        local value
        
        if curveType == "linear" then
            -- Even spacing
            value = startValue + t * range
            
        elseif curveType == "logarithmic" then
            -- Front-loaded: more values clustered near start
            value = startValue + math.log(1 + t) / math.log(2) * range
            
        elseif curveType == "exponential" then
            -- Back-loaded: more values clustered near end
            value = startValue + (math.exp(t) - 1) / (math.exp(1) - 1) * range
            
        elseif curveType == "downParabola" then
            -- U-shape: valley in middle
            value = startValue + 4 * range * (t - 0.5)^2
            
        elseif curveType == "upParabola" then
            -- Inverted U: peak in middle
            value = endValue - 4 * range * (t - 0.5)^2
            
        elseif curveType == "doublePeak" then
            -- Two peaks at t=0.25 and t=0.75, valleys at t=0, t=0.5, t=1
            value = startValue + range * math.abs(math.sin(t * 2 * math.pi))
            
        elseif curveType == "doubleValley" then
            -- Two valleys at t=0.25 and t=0.75, peaks at t=0, t=0.5, t=1
            value = startValue + range * (1 - math.abs(math.sin(t * 2 * math.pi)))
            
        else
            -- Default to linear if unknown curve type
            if debug then print("PakettiGenerateCurve: Unknown curve type '" .. tostring(curveType) .. "', using linear") end
            value = startValue + t * range
        end
        
        local rounded = math.floor(value + 0.5)
        table.insert(result, rounded)
        
        if debug then
            print(string.format("  [%d] t=%.3f value=%.2f rounded=%d", i + 1, t, value, rounded))
        end
    end
    
    if debug then
        print("PakettiGenerateCurve: Generated " .. #result .. " values")
    end
    
    return result
end

-- List of available curve types for UI selectors
PakettiCurveTypes = {
    "linear",
    "logarithmic", 
    "exponential",
    "downParabola",
    "upParabola",
    "doublePeak",
    "doubleValley"
}

-- Human-readable curve type descriptions for UI
PakettiCurveDescriptions = {
    linear = "Linear (even spacing)",
    logarithmic = "Logarithmic (front-loaded)",
    exponential = "Exponential (back-loaded)",
    downParabola = "Down Parabola (U-shape)",
    upParabola = "Up Parabola (inverted U)",
    doublePeak = "Double Peak (two peaks)",
    doubleValley = "Double Valley (two valleys)"
}

local init_time = os.clock()
-- Function to check if an instrument uses effects or has an empty FX chain and adjust name accordingly
function align_instrument_names()
  local song=renoise.song()
  
  for _, instrument in ipairs(song.instruments) do
    local name = instrument.name
    
    -- Check if the instrument uses effects in the instrument editor or has an empty FX chain
    local uses_fx = false

    -- Check for FX chains (even empty ones should be counted as using FX)
    -- sample_device_chains requires API 5+ (Renoise 3.0+)
    if PAKETTI_HAS_DEVICE_CHAINS and #instrument.sample_device_chains > 0 then
      uses_fx = true  -- FX chain exists, even if empty, it adds an icon in the GUI
    end

    -- If instrument uses effects or has an empty FX chain, remove leading spaces
    if uses_fx then
      -- Remove the 5 spaces if the instrument was previously aligned
      instrument.name = name:gsub("^%s%s%s%s%s", "")
    else
      -- If instrument does not use effects, add 5 spaces if not already aligned
      if not name:match("^%s%s%s%s%s") then
        instrument.name = "     " .. name
      end
    end
  end
end

-- Optimized formatDigits with cached format strings
local formatDigitsCache = {}

function formatDigits(digits, number)
  -- Fast path for the most common case (digits = 3)
  if digits == 3 then
    return string.format("%03d", number)
  end
  
  -- Use cached format string for other cases
  local format_string = formatDigitsCache[digits]
  if not format_string then
    format_string = "%0" .. digits .. "d"
    formatDigitsCache[digits] = format_string
  end
  
  return string.format(format_string, number)
end

-- Even faster specialized function for 3-digit formatting
function formatDigits3(number)
  return string.format("%03d", number)
end

function selection_in_pattern_pro()
  local song=renoise.song()

  -- Get the selection in pattern
  local selection = song.selection_in_pattern
  if not selection then
    print("No selection in pattern!")
    return nil
  end

  -- Debug: Print selection details
  print("Selection in Pattern:")
  print("Start Track:", selection.start_track)
  print("End Track:", selection.end_track)
  print("Start Column:", selection.start_column)
  print("End Column:", selection.end_column)
  print("Start Line:", selection.start_line)
  print("End Line:", selection.end_line)

  local result = {}

  -- Iterate over the selected tracks
  for track_index = selection.start_track, selection.end_track do
    local track = song.tracks[track_index]
    local track_info = {
      track_index = track_index,
      track_type = track.type, -- Track type (e.g., "track", "group", "send", "master")
      note_columns = {},
      effect_columns = {}
    }

    -- Fetch visible note and effect columns
    local visible_note_columns = track.visible_note_columns
    local visible_effect_columns = track.visible_effect_columns
    local total_columns = visible_note_columns + visible_effect_columns

    -- Debugging visibility
    print("Track Index:", track_index)
    print("Visible Note Columns:", visible_note_columns)
    print("Visible Effect Columns:", visible_effect_columns)
    print("Total Columns:", total_columns)

    -- Determine the range of selected columns for this track
    local track_start_column = (track_index == selection.start_track) and selection.start_column or 1
    local track_end_column = (track_index == selection.end_track) and selection.end_column or total_columns

    -- Ensure valid column ranges
    track_start_column = math.max(track_start_column, 1)
    track_end_column = math.min(track_end_column, total_columns)

    -- Process Note Columns
    if visible_note_columns > 0 and track_start_column <= visible_note_columns then
      for col = track_start_column, math.min(track_end_column, visible_note_columns) do
        table.insert(track_info.note_columns, col)
      end
    end

    -- Process Effect Columns
    if visible_effect_columns > 0 and track_end_column > visible_note_columns then
      local effect_start = math.max(track_start_column - visible_note_columns, 1)
      local effect_end = track_end_column - visible_note_columns
      for col = effect_start, math.min(effect_end, visible_effect_columns) do
        table.insert(track_info.effect_columns, col)
      end
    end

    -- Debugging output
    print("Selected Note Columns:", #track_info.note_columns > 0 and table.concat(track_info.note_columns, ", ") or "None")
    print("Selected Effect Columns:", #track_info.effect_columns > 0 and table.concat(track_info.effect_columns, ", ") or "None")

    -- Add track information to the result
    table.insert(result, track_info)
  end

  return result
end

function timed_require(module_name)
    local file_path = renoise.tool().bundle_path .. module_name .. ".lua"

    if PakettiTimedRequireDebug then
        local start_time = os.clock()

        -- Count lines in the file (only when debug is enabled)
        local line_count = 0
        local file = io.open(file_path, "r")
        if file then
            for _ in file:lines() do
                line_count = line_count + 1
            end
            file:close()
        end

        -- Load the module from local file and time it
        dofile(file_path)
        local elapsed = (os.clock() - start_time) * 1000 -- convert to milliseconds
        print(string.format("%s, %d lines, %.2f ms", module_name, line_count, elapsed))
    else
        -- Fast path: just load the module, no timing or line counting
        dofile(file_path)
    end
end

if PakettiTimedRequireDebug then
    print("---------------------")
end

-- Helper function to create a keyhandler that can manage a specific dialog variable
function create_keyhandler_for_dialog(dialog_var_getter, dialog_var_setter)
  return function(dialog, key)
    local closer = preferences.pakettiDialogClose.value
    print("KEYHANDLER DEBUG: name:'" .. tostring(key.name) .. "' modifiers:'" .. tostring(key.modifiers) .. "' closer:'" .. tostring(closer) .. "'")
    
    if key.modifiers == "" and key.name == closer then
      -- Clean up any observers that might exist
      if cleanup_observers then
        cleanup_observers()
      end
      dialog:close()
      dialog_var_setter(nil)  -- Set the dialog variable to nil
      return nil
    else
      return key
    end
  end
end

-- Legacy function for backwards compatibility
function my_keyhandler_func(dialog, key)
  local closer = preferences.pakettiDialogClose.value
  print("KEYHANDLER DEBUG: name:'" .. tostring(key.name) .. "' modifiers:'" .. tostring(key.modifiers) .. "' closer:'" .. tostring(closer) .. "'")
  
  if key.modifiers == "" and key.name == closer then
    -- Clean up any observers that might exist
    --print("YO i got " .. closer)
    if cleanup_observers then
      cleanup_observers()
    end
    dialog:close()
    return nil
  else
    return key
  end
end

-- Helper function to print which sub-column is currently selected
function whichSubcolumn()
  local song = renoise.song()
  local sub_column_type = song.selected_sub_column_type
  local sub_column_name = "Unknown"
  
  if sub_column_type == renoise.Song.SUB_COLUMN_NOTE then
    sub_column_name = "Note"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_INSTRUMENT then
    sub_column_name = "Instrument"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_VOLUME then
    sub_column_name = "Volume"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_PANNING then
    sub_column_name = "Panning"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_DELAY then
    sub_column_name = "Delay"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_SAMPLE_EFFECT_NUMBER then
    sub_column_name = "Sample Effect Number"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_SAMPLE_EFFECT_AMOUNT then
    sub_column_name = "Sample Effect Amount"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_EFFECT_NUMBER then
    sub_column_name = "Effect Number"
  elseif sub_column_type == renoise.Song.SUB_COLUMN_EFFECT_AMOUNT then
    sub_column_name = "Effect Amount"
  end
  
  print("Current sub-column: " .. sub_column_name .. " (type: " .. tostring(sub_column_type) .. ")")
  return sub_column_type, sub_column_name
end


-- Function to toggle timed_require debug output
function pakettiToggleTimedRequireDebug()
    PakettiTimedRequireDebug = not PakettiTimedRequireDebug
    local state = PakettiTimedRequireDebug and "enabled" or "disabled"
    renoise.app():show_status("Timed require debug output is now " .. state .. ". Restart Paketti to see changes.")
end



------------------------------------------------
-- Define valid audio file extensions globally
PakettiValidAudioExtensions = {".wav",".mp3",".flac",".aif",".aiff",".m4a"}

-- Renoise instrument limit constant
RENOISE_MAX_INSTRUMENTS = 255

-- Check if we can insert more instruments (hasn't reached the 255 limit)
function canInsertInstrument()
  return #renoise.song().instruments < RENOISE_MAX_INSTRUMENTS
end

-- Safe wrapper for insert_instrument_at that checks the limit first
-- Returns the new instrument if successful, nil if at limit
function safeInsertInstrumentAt(song, index)
  if #song.instruments >= RENOISE_MAX_INSTRUMENTS then
    renoise.app():show_status("Cannot insert instrument: maximum of 255 instruments reached")
    return nil
  end
  return song:insert_instrument_at(index)
end

-- Global helper function to check if a file has a valid audio extension
function PakettiIsValidAudioFile(filename)
    for _, ext in ipairs(PakettiValidAudioExtensions) do
        if filename:lower():match(ext .. "$") then
            return true
        end
    end
    return false
end

-- Global helper function to find all .lua files in Paketti bundle
function PakettiGetAllLuaFiles()
    local files = {}
    local bundle_path = renoise.tool().bundle_path
    
    -- Get all .lua files in root directory
    local root_lua_files = os.filenames(bundle_path, "*.lua")
    for _, filename in ipairs(root_lua_files) do
        local name_without_ext = filename:match("(.+)%.lua$")
        if name_without_ext and name_without_ext ~= "main" and name_without_ext ~= "manifest" then
            table.insert(files, name_without_ext)
        end
    end
    
    -- Manually check known subdirectories that contain .lua files
    local known_subdirs = {"Research", "hotelsinus_stepseq", "Sononymph"}
    
    for _, subdir in ipairs(known_subdirs) do
        local subdir_path = bundle_path .. subdir .. "/"
        -- Check if subdirectory exists by trying to get filenames
        local success, subdir_files = pcall(os.filenames, subdir_path, "*.lua")
        if success and subdir_files then
            for _, filename in ipairs(subdir_files) do
                local name_without_ext = filename:match("(.+)%.lua$")
                if name_without_ext then
                    -- Include subdirectory path in the name
                    table.insert(files, subdir .. "/" .. name_without_ext)
                end
            end
        end
    end
    
    -- print(string.format("PakettiGetAllLuaFiles: Found %d .lua files", #files))
    return files
end


-- Global function to get files from directory with improved error handling and debugging
function PakettiGetFilesInDirectory(dir)
    local files = {}
    
    -- Function to properly escape paths for shell commands
    local function escape_path_for_shell(path)
        if package.config:sub(1, 1) == "\\" then  -- Windows
            -- For Windows, we need to escape special characters properly
            -- Replace tildes and other special chars that could be problematic
            path = path:gsub("~", "~")  -- Keep tildes as-is for now
            -- Wrap in quotes and escape existing quotes
            path = path:gsub('"', '""')  -- Escape quotes for Windows
            return '"' .. path .. '"'
        else  -- macOS and Linux
            -- For Unix-like systems, escape single quotes properly
            path = path:gsub("'", "'\"'\"'")
            return "'" .. path .. "'"
        end
    end
    
    -- Use OS-specific commands to list all files recursively
    local command
    if package.config:sub(1, 1) == "\\" then  -- Windows
        -- Use robust Windows command with proper escaping
        local escaped_dir = escape_path_for_shell(dir)
        command = string.format('dir %s /b /s 2>nul', escaped_dir)
    else  -- macOS and Linux
        -- Use robust Unix find command with proper escaping
        local escaped_dir = escape_path_for_shell(dir)
        command = string.format("find %s -type f 2>/dev/null", escaped_dir)
    end
    
    -- Debug output for troubleshooting
    print("PakettiGetFilesInDirectory: Executing command: " .. command)
    
    -- Execute the command and process the output
    local handle = io.popen(command)
    if handle then
        for line in handle:lines() do
            -- Clean up the line (remove any trailing whitespace)
            line = line:match("^%s*(.-)%s*$")
            
            -- Skip empty lines, files in OPS7 folder, and check if it's a valid audio file
            if line ~= "" and not line:match("OPS7") and PakettiIsValidAudioFile(line) then
                table.insert(files, line)
            end
        end
        local success, msg, code = handle:close()
        if not success then
            print("Warning: Command execution had issues: " .. tostring(msg))
            -- Don't show error to user for minor issues, just log it
        end
    else
        renoise.app():show_error("Failed to execute directory listing command: " .. command)
    end
    
    print("PakettiGetFilesInDirectory: Found " .. #files .. " audio files")
    return files
end
---
-- pakettiThemeSelectorRenoiseStartFavorites() and
-- pakettiThemeSelectorPickRandomThemeFromAll() used to be duplicated here, with
-- their own themes list and their own selected_theme_index. PakettiThemeSelector.lua
-- now owns the single implementation of both; PakettiOnNewDocument calls them
-- from there. (That module is loaded well before any new-document event fires.)


--local PakettiAutomationDoofer=false

-- Function to generate bell curve BPM using RandomBPMMin/Max preferences (step 5)
function pakettiGenerateBellCurveBPM()
  local bpm_min = renoise.tool().preferences.RandomBPMMin.value
  local bpm_max = renoise.tool().preferences.RandomBPMMax.value

  -- Generate 6 random numbers and average them for bell curve approximation
  local sum = 0
  for i = 1, 6 do
    sum = sum + math.random()
  end
  local normalized = sum / 6  -- Now we have a value roughly 0-1 with bell curve distribution

  -- Map to BPM range with center at midpoint
  local range = bpm_max - bpm_min
  local center = bpm_min + range / 2
  local half_range = range / 2

  -- Convert normalized (0-1) to (-1 to 1) centered distribution
  local centered = (normalized - 0.5) * 2

  -- Apply to center point with scaling
  local bpm = center + (centered * half_range)

  -- Clamp to valid range and round to nearest 5
  bpm = math.max(bpm_min, math.min(bpm_max, bpm))
  bpm = math.floor(bpm / 5 + 0.5) * 5

  return bpm
end

-- Function to detect if this is a fresh new song (not a loaded song)
-- Used by app_new_document_observable to distinguish File->New vs File->Load
function pakettiIsNewSong()
  local song = renoise.song()
  
  -- Check for new song characteristics (not loaded from file)
  local is_new = true
  
  -- Primary check: loaded songs have filenames, new songs don't
  if song.file_name ~= "" then
    is_new = false
  end
  
  -- Secondary check: if instrument slots have samples loaded
  for i = 1, math.min(8, #song.instruments) do  -- Check first 8 instruments
    local instrument = song.instruments[i]
    if #instrument.samples > 0 then
      -- Check if any sample has actual content
      for _, sample in ipairs(instrument.samples) do
        if sample.sample_buffer.has_sample_data then
          is_new = false
          break
        end
      end
      if not is_new then break end
    end
  end
  
  -- Tertiary check: if pattern has been modified (contains notes)
  local pattern = song:pattern(1)
  for track_idx = 1, math.min(4, #song.tracks) do  -- Check first few tracks
    local track = pattern:track(track_idx)
    for line_idx = 1, math.min(64, pattern.number_of_lines) do
      local line = track:line(line_idx)
      for _, note_col in ipairs(line.note_columns) do
        if not note_col.is_empty then
          is_new = false
          break
        end
      end
      if not is_new then break end
    end
    if not is_new then break end
  end
  
  -- Quaternary check: if tracks have DSP devices beyond Vol/Pan/Width
  for i = 1, math.min(8, #song.tracks) do  -- Check first 8 tracks
    local track = song:track(i)
    if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
      -- Check if track has more than 1 DSP device (first is always Vol/Pan/Width)
      if #track.devices > 1 then
        is_new = false
        break
      end
    end
  end
  
  -- Quinternary check: if song has been playing (edit position moved)  
  if song.transport.edit_pos.line > 1 then
    is_new = false
  end
  
  -- Note: BPM check removed as suggested - don't check if BPM is default
  
  return is_new
end

-- =============================================================================
-- PakettiOnNewDocument: SINGLE consolidated handler for app_new_document_observable
-- Replaces the previous 3 separate handlers: startup_(), startup(), handleNewDocument()
-- =============================================================================
-- Runs one startup step in isolation. Without this a single failing step aborts
-- every step below it, and because this is an app_new_document_observable
-- notifier, an uncaught error can get Renoise to disable the tool's notifiers
-- outright (only a full Renoise restart brings them back).
local function PakettiNewDocumentStep(step_name, fn)
  local ok, err = pcall(fn)
  if not ok then
    print(string.format("Paketti: new-document step '%s' failed: %s", step_name, tostring(err)))
  end
  return ok
end

function PakettiOnNewDocument()
  local song = renoise.song()
  local transport = song.transport

  -- 1. BPM randomization for NEW songs only (not loaded songs)
  PakettiNewDocumentStep("randomize BPM", function()
  if preferences.pakettiRandomizeBPMOnNewSong.value and pakettiIsNewSong() then
    math.randomseed(os.time())
    local random_bpm = pakettiGenerateBellCurveBPM()
    transport.bpm = random_bpm
    renoise.app():show_status(string.format("Paketti: Randomized BPM to %d (new song created)", random_bpm))
  end
  end)

  -- 2. Set instrument active tab to 1 (Samples tab)
  -- TODO: Make this a preference (pakettiSetInstrumentActiveTabOnStartup) to allow user control
  -- song.instruments[song.selected_instrument_index].active_tab = 1

  -- 3. Auto-open DSP external editors if preference enabled.
  -- Uses the SETTER, not the toggle: the toggle flipped state, so with the
  -- preference on this turned auto-open ON for one song and OFF for the next.
  -- The setter is also what re-attaches the track-index notifier, which died
  -- with the previous song. (PakettiLoaders.lua is API 5+, hence the guard.)
  PakettiNewDocumentStep("auto-open track DSP editors", function()
    if preferences.pakettiAlwaysOpenDSPsOnTrack.value
       and type(PakettiSetAutomaticallyOpenTrackDeviceEditors) == "function" then
      PakettiSetAutomaticallyOpenTrackDeviceEditors(true)
    end
  end)

  -- 4. Auto-open Sample FX chain devices if preference enabled
  PakettiNewDocumentStep("auto-open sample FX chain editors", function()
    if preferences.pakettiAlwaysOpenSampleFXChainDevices.value
       and type(PakettiInitializeSampleFXChainAutoOpen) == "function" then
      PakettiInitializeSampleFXChainAutoOpen()
    end
  end)

  -- 5. Reset track color blends for edit mode preference
  PakettiNewDocumentStep("edit-mode track color blends", function()
    if preferences.pakettiEditMode.value == 2 and transport.edit_mode then
      for i = 1, #song.tracks do
        song.tracks[i].color_blend = 0
      end
    end
  end)

  -- 6. Apply Keep Sequence Sorted preference
  PakettiNewDocumentStep("keep sequence sorted", function()
    if preferences.pakettiKeepSequenceSorted.value == 1 then
      song.sequencer.keep_sequence_sorted = false
      print("Paketti: Keep Sequence Sorted set to false on startup")
    elseif preferences.pakettiKeepSequenceSorted.value == 2 then
      song.sequencer.keep_sequence_sorted = true
      print("Paketti: Keep Sequence Sorted set to true on startup")
    end
    -- Mode 0 (Do Nothing) - don't modify the setting
  end)

  -- 7. Enable global groove if preference enabled
  PakettiNewDocumentStep("global groove", function()
    if preferences.pakettiEnableGlobalGrooveOnStartup.value then
      transport.groove_enabled = true
    end
  end)

  -- 8. Load marker position from preferences
  -- TODO: Consider making this preference-gated (pakettiLoadMarkerOnStartup)
  PakettiNewDocumentStep("load marker", function()
    if type(PakettiLoadMarkerFromPreferences) == "function" then
      PakettiLoadMarkerFromPreferences()
    end
  end)

  -- 9. Initialize Pattern Status Monitor from preference
  -- (PakettiPatternEditorCheatSheet.lua is API 5+, hence the guard.)
  PakettiNewDocumentStep("pattern status monitor", function()
    PakettiPatternStatusMonitorEnabled = preferences.pakettiPatternStatusMonitor.value
    if PakettiPatternStatusMonitorEnabled and type(enable_pattern_status_monitor) == "function" then
      enable_pattern_status_monitor()
    end
  end)

  -- 10. Initialize Follow Page Pattern from preference
  PakettiNewDocumentStep("follow page pattern", function()
    if type(PakettiFollowPagePatternOnNewDocument) == "function" then
      PakettiFollowPagePatternOnNewDocument()
    end
  end)

  -- 11. Initialize Audition on Line Change from preference (API 6.2+ only).
  -- Uses the SETTER, not the toggle. This used to assign
  -- PakettiAuditionOnLineChangeEnabled = true and then call the toggle, which
  -- read that same variable and therefore took its OFF branch -- switching the
  -- feature off on the first new document AND writing the preference to false,
  -- so it could never survive a restart.
  PakettiNewDocumentStep("audition on line change", function()
    if PAKETTI_HAS_TRIGGER_LINE and preferences.pakettiAuditionOnLineChangeEnabled
       and preferences.pakettiAuditionOnLineChangeEnabled.value
       and type(PakettiSetAuditionCurrentLineOnRowChange) == "function" then
      PakettiSetAuditionCurrentLineOnRowChange(true)
    end
  end)

  -- 11b. Initialize Trigger on Input from preference (API 6.2+ only)
  PakettiNewDocumentStep("trigger on input", function()
    if PAKETTI_HAS_TRIGGER_LINE and type(PakettiTriggerOnInputOnNewDocument) == "function" then
      PakettiTriggerOnInputOnNewDocument()
    end
  end)

  -- 12. Initialize PlayerPro Always Open Dialog system (only if preference enabled)
  PakettiNewDocumentStep("PlayerPro always open", function()
    if preferences.pakettiPlayerProAlwaysOpen and preferences.pakettiPlayerProAlwaysOpen.value then
      if renoise.app().window.active_middle_frame == renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR then
        pakettiPlayerProInitializeAlwaysOpen()
      else
        pakettiPlayerProStartMiddleFrameObserver()
      end
    end
  end)

  -- 13. Initialize Automatic Rename Track system
  PakettiNewDocumentStep("automatic rename track", function()
    if preferences.pakettiAutomaticRenameTrack.value then
      pakettiStartAutomaticRenameTrack()
    end
  end)

  -- 14. Load random/favorite theme if preference enabled.
  -- PakettiThemeSelector.lua bails out early when the Themes folder is empty,
  -- so these globals are not guaranteed to exist.
  PakettiNewDocumentStep("startup theme", function()
    if preferences.pakettiThemeSelector.RenoiseLaunchRandomLoad.value then
      if type(pakettiThemeSelectorPickRandomThemeFromAll) == "function" then
        pakettiThemeSelectorPickRandomThemeFromAll()
      end
    elseif preferences.pakettiThemeSelector.RenoiseLaunchFavoritesLoad.value then
      if type(pakettiThemeSelectorRenoiseStartFavorites) == "function" then
        pakettiThemeSelectorRenoiseStartFavorites()
      end
    end
  end)

  -- 15. Show oblique strategies if preference enabled
  -- (PakettiRequests.lua is API 5+, hence the guard.)
  PakettiNewDocumentStep("oblique strategies", function()
    if preferences.pakettiObliqueStrategiesOnStartup.value
       and type(shuffle_oblique_strategies) == "function" then
      shuffle_oblique_strategies()
    end
  end)

  -- 16. Monitor Doofer macros (if enabled).
  -- PakettiAutomationDoofer latches true the first time "Paketti Automation Hack"
  -- runs and is never reset, so this fires on every later song too. The two
  -- Doofers live IN the song, so a new or unrelated song does not have them --
  -- previously that passed nil devices straight into monitor_doofer*_macros and
  -- errored. Verify they are actually there, exactly as initialize_doofer_monitoring
  -- does, and quietly stand down if they are not.
  PakettiNewDocumentStep("doofer macro monitoring", function()
    if PakettiAutomationDoofer ~= true then return end
    local masterTrack = song.sequencer_track_count + 1
    local master = song.tracks[masterTrack]
    if not master then return end
    local doofer1, doofer2 = master.devices[2], master.devices[3]
    if not (doofer1 and doofer2) then return end
    if doofer1.display_name ~= "Paketti Automation" or doofer2.display_name ~= "Paketti Automation 2" then
      return
    end
    monitor_doofer2_macros(doofer2)
    monitor_doofer1_macros(doofer1)
  end)
end

-- Register the SINGLE consolidated handler (no else branch that removes!)
if not renoise.tool().app_new_document_observable:has_notifier(PakettiOnNewDocument) then
  renoise.tool().app_new_document_observable:add_notifier(PakettiOnNewDocument)
end  

-- Function to toggle global groove on startup preference
function pakettiToggleGlobalGrooveOnStartup()
  local prefs = renoise.tool().preferences
  prefs.pakettiEnableGlobalGrooveOnStartup.value = not prefs.pakettiEnableGlobalGrooveOnStartup.value
  local state = prefs.pakettiEnableGlobalGrooveOnStartup.value and "enabled" or "disabled"
  renoise.app():show_status("Global Groove on startup is now " .. state .. ".")
end

-- Function to toggle BPM randomization on new songs
function pakettiToggleRandomizeBPMOnNewSong()
  local prefs = renoise.tool().preferences
  prefs.pakettiRandomizeBPMOnNewSong.value = not prefs.pakettiRandomizeBPMOnNewSong.value
  local state = prefs.pakettiRandomizeBPMOnNewSong.value and "enabled" or "disabled"
  renoise.app():show_status("BPM randomization on new songs is now " .. state .. ".")
end

-- Function to manually randomize BPM (for testing or manual use)
function pakettiRandomizeBPMNow()
  math.randomseed(os.time())
  local random_bpm = pakettiGenerateBellCurveBPM()
  renoise.song().transport.bpm = random_bpm
  renoise.app():show_status(string.format("Paketti: Manually randomized BPM to %d", random_bpm))
end

-- Automatic Rename Track system
local automatic_rename_timer_func = nil
local last_rename_time = 0

function pakettiStartAutomaticRenameTrack()
  -- Stop any existing timer first
  pakettiStopAutomaticRenameTrack()
  
  -- Do initial scan of ALL tracks when first enabled
  if type(rename_tracks_by_played_samples) == "function" then
    rename_tracks_by_played_samples()
  end
  
  -- Create the timer function and store the reference BEFORE adding as notifier
  automatic_rename_timer_func = function()
    local current_time = os.clock()
    
    -- Only run every 200ms (0.2 seconds)
    if current_time - last_rename_time >= 0.2 then
      last_rename_time = current_time
      
      -- Only run if the function exists (PakettiMidi.lua is loaded)
      -- Use the selected track version for continuous monitoring
      if type(rename_selected_track_by_played_samples) == "function" then
        rename_selected_track_by_played_samples()
      end
    end
  end
  
  -- Add the stored function reference as notifier
  renoise.tool().app_idle_observable:add_notifier(automatic_rename_timer_func)
end

function pakettiStopAutomaticRenameTrack()
  if automatic_rename_timer_func then
    if renoise.tool().app_idle_observable:has_notifier(automatic_rename_timer_func) then
      renoise.tool().app_idle_observable:remove_notifier(automatic_rename_timer_func)
    end
    automatic_rename_timer_func = nil
  end
end

function pakettiToggleAutomaticRenameTrack()
  preferences.pakettiAutomaticRenameTrack.value = not preferences.pakettiAutomaticRenameTrack.value
  
  if preferences.pakettiAutomaticRenameTrack.value then
    pakettiStartAutomaticRenameTrack()
    renoise.app():show_status("Automatic Rename Track enabled")
  else
    pakettiStopAutomaticRenameTrack()
    renoise.app():show_status("Automatic Rename Track disabled")
  end
end


function pakettiToggleSelectTrackSelectInstrument()
  preferences.PakettiSelectTrackSelectInstrument.value = not preferences.PakettiSelectTrackSelectInstrument.value
  
  if preferences.PakettiSelectTrackSelectInstrument.value then
    renoise.app():show_status("Select Track Selects Instrument enabled")
  else
    renoise.app():show_status("Select Track Selects Instrument disabled")
  end
end


--------
-- Global helper function to find Volume AHDSR device in an instrument
-- Returns the device object if found, nil otherwise
-- This is defined globally in main.lua so ALL modules can use it regardless of load order
function find_volume_ahdsr_device(instrument)
  if not instrument or not instrument.sample_modulation_sets or #instrument.sample_modulation_sets == 0 then
    return nil
  end
  
  -- Search through all modulation sets and their devices
  for _, mod_set in ipairs(instrument.sample_modulation_sets) do
    if mod_set.devices then
      for _, device in ipairs(mod_set.devices) do
        if device.name == "Volume AHDSR" then
          return device
        end
      end
    end
  end
  
  return nil
end
--------
timed_require("rx")
timed_require("base64float")
timed_require("PakettiDeflate")
timed_require("Paketti0G01_Loader")
-- Loaded right after the preferences/menu layer so its warning is among the
-- first things a user sees. Warns when the Renoise 3.1 build (Paketti31) has
-- been installed into Renoise 3.2+, where it half-works and reads as bugs.
timed_require("PakettiVersionGuard")
timed_require("PakettiShortcutHints")

-- ============================================================================
-- TOOL PROXY - Replaces renoise.tool() with a proxy that intercepts:
--   1. add_menu_entry: appends shortcut hints from PakettiShortcutHintsTable
--   2. add_keybinding: conditional registration via master toggle
--   3. add_midi_mapping: conditional registration via master toggle
-- We MUST replace renoise.tool itself (not assign methods on its return value)
-- because renoise.tool() returns a new wrapper object on every call.
-- Must be set up AFTER PakettiShortcutHints and Paketti0G01_Loader,
-- but BEFORE any other modules that register menu entries/keybindings.
-- ============================================================================

local original_renoise_tool = renoise.tool
local real_tool = original_renoise_tool()
local tool_proxy = nil

-- Global counters for what actually gets registered
PakettiActualRegistrations = {
  keybindings = 0,
  keybindings_skipped = 0,
  midi_mappings = 0,
  midi_mappings_skipped = 0
}

-- Intercepted: add_menu_entry with shortcut hints + deferred queue
-- During normal loading: queues entries into PakettiPendingMenuEntries for sorted flush.
-- During flush (PakettiFlushingInProgress=true): adds hints and registers immediately.
-- Before Paketti0G01_Loader loads (PakettiPendingMenuEntries=nil): registers immediately.
local function proxy_add_menu_entry(proxy_self, args)
  -- If the pending queue exists and we're NOT flushing, queue for later
  if PakettiPendingMenuEntries and not PakettiFlushingInProgress then
    -- Honor master toggle + per-context preference for direct callers too.
    -- PakettiAddMenuEntry helper handles this for its 860 callsites; the other
    -- ~2,390 direct renoise.tool():add_menu_entry{...} calls go through here.
    -- Short-circuiting at queue time means no sort cost and no flush cost for
    -- entries the user has disabled in the Menu Configuration dialog.
    if args and PakettiShouldRegisterMenuEntry and not PakettiShouldRegisterMenuEntry(args.name) then
      return
    end
    table.insert(PakettiPendingMenuEntries, args)
    return
  end
  -- Otherwise register immediately (with shortcut hints)
  if args and args.name and PakettiShortcutHintsTable then
    local name = args.name
    local prefix = ""
    if name:sub(1, 2) == "--" then
      prefix = "--"
      name = name:sub(3)
    end
    local hint = PakettiGetMenuShortcutHint(name)
    if hint ~= "" then
      args.name = prefix .. name .. hint
    end
  end
  return real_tool:add_menu_entry(args)
end

-- Renoise 3.5 keyboard-shortcut scopes (the "category" list in the keyboard prefs).
-- A keybinding registered under ANY other scope is listed and mappable but NEVER
-- invoked when the key is pressed (per the Renoise API) — dead weight. We refuse to
-- register those, and collect them in PakettiDeadKeybindings for docs/DEAD-SHORTCUTS.md.
local PAKETTI_VALID_KB_SCOPES = {
  ["Global"]=true, ["Automation"]=true, ["Disk Browser"]=true, ["DSP Chain"]=true,
  ["Instrument Box"]=true, ["Mixer"]=true, ["Pattern Editor"]=true, ["Pattern Matrix"]=true,
  ["Pattern Sequencer"]=true, ["Phrase Editor"]=true, ["Phrase Map"]=true,
  ["Phrase Script Editor"]=true, ["Sample Editor"]=true, ["Sample FX Mixer"]=true,
  ["Sample Keyzones"]=true, ["Sample Modulation Matrix"]=true,
}
PakettiDeadKeybindings = {}

-- Some menu CONTEXTS share a name with no keybinding scope, but DO have a real
-- keybinding scope under a different name. Rewrite those keybindings to the real
-- scope so they fire (rather than dropping them). Only keybindings pass through
-- here, so the matching menu entries keep their context name untouched. Mirrors
-- Paketti's own menu→identifier intent (PakettiKeyBindings.lua).
local PAKETTI_KB_SCOPE_REMAP = {
  ["Sample Mappings"] = "Sample Keyzones",
}
PakettiRemappedKeybindings = {}
PakettiUnexpectedDeadKeybindings = {}

-- Menu CONTEXTS that look like scopes but are NOT keybinding categories AND have no
-- keybinding equivalent to rescue them to. Their keybindings are intentionally
-- disabled here. Every one has a twin under a valid scope (Global / Instrument Box /
-- Sample Editor), so nothing becomes keyboard-unreachable. Listed explicitly so the
-- drop is deliberate and greppable — not just an incidental catch.
local PAKETTI_DISABLED_KB_SCOPES = {
  ["Sample Navigator"] = true,   -- 501 transpose/slice-move/loop bindings; twins under Global/Instrument Box/Sample Editor
}

-- Intercepted: add_keybinding with conditional registration + scope validation
local function proxy_add_keybinding(proxy_self, args)
  local scope = args and args.name and args.name:match("^([^:]+):")
  -- Rescue a known-misnamed scope (menu context used where a keybinding scope was meant).
  if scope and PAKETTI_KB_SCOPE_REMAP[scope] then
    local real = PAKETTI_KB_SCOPE_REMAP[scope]
    PakettiRemappedKeybindings[#PakettiRemappedKeybindings + 1] = args.name
    args.name = real .. args.name:sub(#scope + 1)
    scope = real
  end
  -- Intentionally-disabled scopes (known dead menu-contexts; see table above).
  if scope and PAKETTI_DISABLED_KB_SCOPES[scope] then
    PakettiDeadKeybindings[#PakettiDeadKeybindings + 1] = args.name
    return false
  end
  -- Any OTHER non-real scope is also dead (most likely a fresh typo) — drop it too,
  -- but bucket separately so it stands out as something to fix or remap, not a known one.
  if scope and not PAKETTI_VALID_KB_SCOPES[scope] then
    PakettiUnexpectedDeadKeybindings[#PakettiUnexpectedDeadKeybindings + 1] = args.name
    return false
  end
  if PakettiShouldRegisterKeybindings and PakettiShouldRegisterKeybindings() then
    real_tool:add_keybinding(args)
    PakettiActualRegistrations.keybindings = PakettiActualRegistrations.keybindings + 1
    return true
  else
    PakettiActualRegistrations.keybindings_skipped = PakettiActualRegistrations.keybindings_skipped + 1
    return false
  end
end

-- Intercepted: add_midi_mapping with conditional registration
local function proxy_add_midi_mapping(proxy_self, args)
  if PakettiShouldRegisterMidiMappings and PakettiShouldRegisterMidiMappings() then
    real_tool:add_midi_mapping(args)
    PakettiActualRegistrations.midi_mappings = PakettiActualRegistrations.midi_mappings + 1
    return true
  else
    PakettiActualRegistrations.midi_mappings_skipped = PakettiActualRegistrations.midi_mappings_skipped + 1
    return false
  end
end

-- Build the proxy table with metatable
tool_proxy = setmetatable({}, {
  __index = function(self, key)
    -- Return intercepted methods
    if key == "add_menu_entry" then return proxy_add_menu_entry end
    if key == "add_keybinding" then return proxy_add_keybinding end
    if key == "add_midi_mapping" then return proxy_add_midi_mapping end
    -- For everything else, delegate to the real tool
    local val = real_tool[key]
    if type(val) == "function" then
      return function(proxy_self, ...)
        return real_tool[key](real_tool, ...)
      end
    end
    return val
  end,
  __newindex = function(self, key, value)
    real_tool[key] = value
  end
})

-- Replace renoise.tool with our proxy function
renoise.tool = function()
  return tool_proxy
end

-- Keep backward compatibility for any code referencing these globals
function PakettiWrappedAddKeybinding(tool, args)
  return proxy_add_keybinding(tool, args)
end

function PakettiWrappedAddMidiMapping(tool, args)
  return proxy_add_midi_mapping(tool, args)
end

local _hint_count = 0
for _ in pairs(PakettiShortcutHintsTable) do _hint_count = _hint_count + 1 end
print("PakettiShortcutHints: renoise.tool() proxy installed, hint table has " .. _hint_count .. " entries")

-- ============================================================================
-- Registrations that must wait for the proxy above.
-- These three features are declared much earlier in this file (whichSubcolumn,
-- pakettiToggleTimedRequireDebug, pakettiToggleSelectTrackSelectInstrument),
-- but registering them up there bypassed the proxy entirely: no master toggle,
-- no Menu Configuration entry, no shortcut hint, no sorted flush, and missing
-- from the startup counts. Registered here instead so they behave like every
-- other Paketti registration.
-- ============================================================================
PakettiAddMenuEntry{name="Main Menu:Tools:Paketti:!Preferences:Which Sub-Column?", invoke=whichSubcolumn}
renoise.tool():add_keybinding{name="Pattern Editor:Paketti:Which Sub-Column?", invoke=whichSubcolumn}

PakettiAddMenuEntry{name="Main Menu:Tools:Paketti:!Preferences:Toggle Timed Require Debug", invoke=pakettiToggleTimedRequireDebug}
renoise.tool():add_keybinding{name="Global:Paketti:Toggle Timed Require Debug", invoke=pakettiToggleTimedRequireDebug}

renoise.tool():add_keybinding{name="Global:Paketti:Toggle Select Track Selects Instrument",invoke=function() pakettiToggleSelectTrackSelectInstrument() end}
renoise.tool():add_midi_mapping{name="Paketti:Toggle Select Track Selects Instrument",invoke=function(message) if message:is_trigger() then pakettiToggleSelectTrackSelectInstrument() end end}


-- ============================================================================
-- MODULE LOADING: Grouped by minimum API version required
-- ============================================================================

-- ----------------------------------------------------------------------------
-- API 4+ modules (safe for Renoise 2.8+) — load unconditionally
-- ----------------------------------------------------------------------------
timed_require("PakettiDebug")
timed_require("PakettieSpeak")
timed_require("PakettiLaunchApp")
timed_require("PakettiDeviceChains")
timed_require("PakettiMasterBandpass")
timed_require("PakettiExecute")
timed_require("PakettiSandbox")
timed_require("PakettiTupletGenerator")
timed_require("PakettiLoadPlugins")
timed_require("PakettiPluginSlots")
timed_require("PakettiPatternSequencer")
timed_require("PakettiRemoveEmptyColumns")
timed_require("PakettiSplitByInstrument")
timed_require("PakettiFindMultiInstrumentColumns")
timed_require("PakettiRemoveMissingPlugins")
timed_require("PakettiFollowPagePattern")
timed_require("PakettiPatternNameLoop")
timed_require("PakettiPatternMatrix")
timed_require("PakettiYTDLP")
timed_require("PakettiStretch")
timed_require("PakettiHoldToFill")
timed_require("PakettiNoteReleaseGate")
timed_require("PakettiFuzzySearchUtil")
timed_require("PakettiFuzzySampleSearch")
timed_require("PakettiKeyBindings")
timed_require("PakettiControls")
timed_require("PakettiLull")
timed_require("PakettiWavetabler")
timed_require("PakettiAKWF")

--- Other trackers
timed_require("PakettiImpulseTracker")
timed_require("PakettiPlayerProSuite")
timed_require("PakettiOctaMEDSuite")
timed_require("PakettiPatternPreset")
timed_require("PakettiClipboard")

timed_require("PakettiZDxx")
timed_require("PakettiThemeSelector")
timed_require("PakettiMidiPopulator")
timed_require("PakettiAutomation")
timed_require("PakettiAutomationCurves")
timed_require("PakettiAutomationInterpolate")
timed_require("PakettiRandomizeEffect")
timed_require("PakettiDeviceCopyDialog")
timed_require("PakettiSidechainCurves")
timed_require("PakettiSidechainDoofer")
timed_require("PakettiAutomateLastTouched")
timed_require("PakettiMainMenuEntries")
timed_require("PakettiDialogOfDialogsSmokeTest")
timed_require("PakettiDynamicViews")
timed_require("PakettiExperimental_BlockLoopFollow")
timed_require("PakettiSliceSafely")
timed_require("Research/FormulaDeviceManual")
timed_require("PakettiPatternIterator")
timed_require("PakettiMPCCycler")

--- File Import / Export (API 4-safe)
timed_require("PakettiIFFLoader")
timed_require("PakettiDWVW")
timed_require("PakettiTyphoon")
timed_require("PakettiITIImport")
timed_require("PakettiITIExport")

timed_require("process_slicer")
timed_require("PakettiSubColumnModifier")
timed_require("PakettiPatternLength")
timed_require("PakettiKeyzoneDistributor")
timed_require("PakettiBeatsyncSeamless")
timed_require("PakettiGlobalGrooveToDelayValues")
timed_require("PakettiAmigo")
timed_require("PakettiSliceFades")
timed_require("PakettiRePitch")
timed_require("PakettiDeviceValues")
timed_require("PakettiMIDIMappings")
timed_require("PakettiMIDIMappingCategories")
timed_require("legacy_v2_8_tools")
timed_require("PakettiPitchControl")
timed_require("hotelsinus_stepseq/hotelsinus_stepseq")
timed_require("PakettiTuningDisplay")
timed_require("Sononymph/AppMain")
timed_require("PakettiMetricModulation")
timed_require("PakettiXRNIT")
timed_require("PakettiViews")
timed_require("PakettiMixerParameterExposer")
timed_require("PakettiTransposeBlock")
timed_require("PakettiBeatstructureEditor")
timed_require("PakettiCaptureLastTake")
timed_require("PakettiTrackInstrumentOrganize")
timed_require("PakettiOpenMPTLinearKeyboardLayer")
timed_require("PakettiSampleBrain")
timed_require("PakettiSlabOPatterns")
timed_require("PakettiSwitcharoo")
timed_require("PakettiChords")
timed_require("PakettiInstrumentTranspose")
timed_require("PakettiBPM")
timed_require("PakettiTrackNav")
timed_require("PakettiSampleClipboard")
timed_require("PakettiDuplicateInstrumentFinder")
timed_require("PakettiMarks")
timed_require("PakettiInterpolateBeyond")
timed_require("PakettiMultitimbralMidiInput")
timed_require("PakettiFrameCalculator")
timed_require("PakettiActionSelector")
timed_require("PakettiAutocomplete")
timed_require("PakettiNoteSplit")
timed_require("PakettiNudge")

-- ----------------------------------------------------------------------------
-- API 5+ modules (Renoise 3.0+) — require slice_markers, phrases,
-- sample_modulation_sets, and/or sample_device_chains
-- ----------------------------------------------------------------------------
if PAKETTI_API >= 5 then
  timed_require("PakettiChordsPlus")
  timed_require("PakettiLoadDevices")
  timed_require("PakettiWonkify")
  timed_require("PakettiInstrumentBox")
  timed_require("PakettiStacker")
  timed_require("PakettiRecorder")
  timed_require("PakettiBeatDetect")
  timed_require("PakettiTransientNavigation")
  timed_require("PakettiAudioProcessing")
  timed_require("PakettiPatternEditorCheatSheet")
  timed_require("PakettiGater")
  timed_require("PakettiUnisonGenerator")
  timed_require("PakettiMidi")
  timed_require("PakettiExperimental_Verify")
  timed_require("PakettiFill")
  timed_require("PakettiLoaders")
  timed_require("PakettiPatternEditor")
  timed_require("PakettiPatternNoteTransforms")
  timed_require("PakettiParameterLock")
  timed_require("PakettiTkna")
  timed_require("PakettiSamples")
  timed_require("PakettiStemLoader")
  timed_require("PakettiSlicePro")
  timed_require("PakettiSampleFXChainSlicer")
  timed_require("PakettiZeroCrossings")
  timed_require("PakettiXRNSProbe")
  timed_require("PakettiSteppers")
  timed_require("PakettiPatternDelayViewer")

  --- File Import / Export (API 5+)
  timed_require("PakettiREXLoader")
  timed_require("PakettiRX2Loader")
  timed_require("PakettiWavCueExtract")
  timed_require("PakettiVideoSlicer")
  timed_require("PakettiSF2Loader")
  timed_require("PakettiFSPath")
  timed_require("PakettiAbleton")
  timed_require("PakettiSFZExport")
  timed_require("PakettiDT2Export")
  timed_require("PakettiOPXYExport")
  timed_require("PakettiSamplerExports")
  timed_require("PakettiOP1Export")
  timed_require("PakettiAppleLoopExport")
  timed_require("PakettiSlicedImport")
  timed_require("PakettiRX2Reader")
  timed_require("PakettiRX2Decode")
  timed_require("PakettiRX2Encode")
  timed_require("PakettiEXS24Parser")
  timed_require("PakettiEXS24Loader")
  timed_require("PakettiMODParser")
  timed_require("PakettiMODLoader")
  timed_require("PakettiXRNIToWAV")
  timed_require("PakettiMODToXRNI")
  timed_require("PakettiMODAmigo")
  timed_require("PakettiExpandLoadable")
  timed_require("PakettiOTExport")
  timed_require("PakettiXIExport")
  timed_require("PakettiWTImport")
  -- Foreign hardware-sampler importers (Korg / Reason / Roland). Support file
  -- MUST load before the vendor loaders that use its shared readers.
  timed_require("PakettiForeignFormatSupport")
  timed_require("PakettiKorg")
  timed_require("PakettiReasonNNXT")
  timed_require("PakettiRolandMV8000")
  -- Akai hardware-sampler importers. The parser files MUST load before
  -- PakettiAkaiFormats (the umbrella), whose "Import Any" dispatch and menu
  -- entries call the per-format globals. Disk-browser hooks are registered in
  -- PakettiImport.lua, gated by the pakettiImportAkai preference.
  timed_require("PakettiAkaiS900")
  timed_require("PakettiAkaiS1000")
  timed_require("PakettiAkaiS3000")
  timed_require("PakettiAkaiMPC2000")
  timed_require("PakettiAkaiPrograms")
  timed_require("PakettiAKAI")
  timed_require("PakettiAkaiFormats")

  timed_require("PakettiProcess")
  timed_require("PakettiLoopCrossfade")
  timed_require("PakettiHexSliceLoop")
  timed_require("PakettiMergeInstruments")
  timed_require("PakettiXMLizer")
  timed_require("PakettiCommandWheel")
  timed_require("PakettiMicrotonalTunings")
  timed_require("PakettiScalaTuningMap")
  timed_require("PakettiOctaCycle")
  timed_require("PakettiOTSTRDImporter")
  timed_require("PakettiCCizerLoader")
  timed_require("PakettiSysexizer")
  timed_require("PakettiYamahaRefaceCS")
  timed_require("PakettiDigitakt")
  timed_require("PakettiForeignSnippets")
  timed_require("PakettiManualSlicer")
  timed_require("PakettiChebyshevWaveshaper")
  timed_require("PakettiPresetPlusPlus")
  timed_require("PakettiClearance")
  timed_require("PakettiRoutings")
  timed_require("PakettiSlice")
  timed_require("PakettiGlider")
  timed_require("PakettiPTILoader")
  timed_require("PakettiBatchExport")
  timed_require("PakettiPolyendSuite")
  timed_require("PakettiPolyendSliceSwitcher")
  timed_require("PakettiPolyendMelodicSliceExport")
  local PakettiPolyendPatternDataEnabled = true
  if PakettiPolyendPatternDataEnabled then
    timed_require("PakettiPolyendPatternData")
  end
  timed_require("PakettiImageToSample")
  timed_require("PakettiSliceEffectStepSequencer")
  timed_require("PakettiMetaSynth")
  timed_require("PakettiRequests")
  timed_require("PakettiAutoSamplify")
  timed_require("PakettiRender")
  timed_require("PakettiStemSlicer")
  timed_require("PakettiOldschoolSlicePitch")
  timed_require("PakettiEightOneTwenty")
  timed_require("PakettiTrackMuteController")
  timed_require("PakettiMidiImport")
  timed_require("PakettiSliceToolsDialog")
  timed_require("PakettiDynamicMacroToolbar")
end -- PAKETTI_API >= 5

-- ----------------------------------------------------------------------------
-- API 6.2+ phrase modules (Renoise 3.5.4+)
-- ----------------------------------------------------------------------------
if PAKETTI_HAS_PHRASES then
  timed_require("PakettiPhraseEditor")
  timed_require("PakettiPhraseWorkflow")
  timed_require("PakettiPhraseTransportRecording")
end

-- ----------------------------------------------------------------------------
-- API 6.2+ modules (Renoise 3.5.4+) — require canvas, phrase.script, etc.
-- ----------------------------------------------------------------------------
if PAKETTI_API >= 6.2 then
  timed_require("Paketti35")
  timed_require("PakettiArpeggiator")
  timed_require("PakettiPCMWriter")
  --timed_require("PakettiZyklusMPS1")
  timed_require("PakettiCanvasFont")
  timed_require("PakettiCanvasFontMono")
  timed_require("PakettiCanvasFontPreview")
  timed_require("PakettiLoadSampleBrowser")
  timed_require("PakettiCanvasExperiments")
  timed_require("PakettiSampleEffectGenerator")
  timed_require("PakettiNotepadRun")
  timed_require("PakettiEQ30")
  timed_require("PakettiHyperEdit")
  timed_require("PakettiFileWarehouse")
  timed_require("PakettiEquationCalculator")
  timed_require("PakettiMultitapExperiment")
  timed_require("PakettiPlayerProWaveformViewer")
  timed_require("PakettiAutomationStack")
  timed_require("PakettiPhraseGenerator")
  timed_require("PakettiClaudeChat")
  timed_require("PakettiClaudeProbe")
  timed_require("PakettiMCPMain")
  timed_require("PakettiTriggerOnInput")
  timed_require("PakettiHack")
  timed_require("PakettiCalculator")
else
  -- Fallback stub for PCMWriter functions on older API versions
  function PCMWriterIsCreatingSamples()
    return false
  end
  function PCMWriterSetCreatingSamples(creating)
  end
end

--timed_require("PakettiExperimentalDialog")
--timed_require("PakettiTreeStructure")
--timed_require("PakettiCustomization")
--timed_require("PakettiAKAI")

-- PakettiImport MUST be loaded after all other modules so their loader functions are available
-- This centralizes all file import hook registrations with preference checks
timed_require("PakettiImport")

timed_require("PakettiMusicMouse")

timed_require("PakettiStepMute")

--always have this at the end: PakettiMenuConfig MUST be at the end. otherwise there will be errors.
timed_require("PakettiMenuConfig")

-- Initialize Zero Crossings auto-snap system (must be called after all modules are loaded)
if PakettiZeroCrossingsInitAutoSnap then
  PakettiZeroCrossingsInitAutoSnap()
end

local total_time = os.clock() - init_time
if PakettiTimedRequireDebug then
    print(string.format("Total load time: %.2f ms (%.3f seconds)", total_time * 1000, total_time))
end

-- Log registration counts on startup
local function PakettiLogStartupCounts()
  -- Use the counting function from Paketti0G01_Loader
  if PakettiCountRegistrations then
    local counts = PakettiCountRegistrations()
    print("-------------------------------------------")
    print("PAKETTI LOADED SUCCESSFULLY")
    print("-------------------------------------------")
    print("Source File Counts:")
    print(string.format("  Menu Entries:   %d in code (%d commented)", counts.menus, counts.menus_commented))
    print(string.format("  Keybindings:    %d in code (%d commented)", counts.keybindings, counts.keybindings_commented))
    print(string.format("  MIDI Mappings:  %d in code (%d commented)", counts.midi_mappings, counts.midi_mappings_commented))
    print("-------------------------------------------")
    
    -- Show actual registrations (what was actually registered based on toggles)
    if PakettiActualRegistrations then
      print("Actual Registrations (based on master toggles):")
      print(string.format("  Keybindings:    %d registered, %d skipped", 
        PakettiActualRegistrations.keybindings, 
        PakettiActualRegistrations.keybindings_skipped))
      print(string.format("  MIDI Mappings:  %d registered, %d skipped", 
        PakettiActualRegistrations.midi_mappings, 
        PakettiActualRegistrations.midi_mappings_skipped))
      print("-------------------------------------------")
    end
    
    -- Also show master toggle status
    if preferences and preferences.pakettiMenuConfig then
      local menus_status = "ON"
      local keys_status = "ON"
      local midi_status = "ON"
      
      if preferences.pakettiMenuConfig.MasterMenusEnabled and not preferences.pakettiMenuConfig.MasterMenusEnabled.value then
        menus_status = "OFF"
      end
      if preferences.pakettiMenuConfig.MasterKeybindingsEnabled and not preferences.pakettiMenuConfig.MasterKeybindingsEnabled.value then
        keys_status = "OFF"
      end
      if preferences.pakettiMenuConfig.MasterMidiMappingsEnabled and not preferences.pakettiMenuConfig.MasterMidiMappingsEnabled.value then
        midi_status = "OFF"
      end
      
      print(string.format("Master Toggles: Menus=%s, Keys=%s, MIDI=%s", menus_status, keys_status, midi_status))
      print("-------------------------------------------")
    end
  else
    print("Paketti: PakettiCountRegistrations function not available")
  end
end

-- Run startup logging
PakettiLogStartupCounts()

-- Function to randomly pick a Paketti feature for documentation
function pakettiRandomFeatureForDocumentation()
  trueRandomSeed()
  
  local lua_files = PakettiGetAllLuaFiles()
  local bundle_path = renoise.tool().bundle_path
  local all_features = {}
  
  -- Parse each lua file for registrations
  for _, lua_file in ipairs(lua_files) do
    local file_path = bundle_path .. lua_file .. ".lua"
    local file = io.open(file_path, "r")
    
    if file then
      local content = file:read("*all")
      file:close()
      
      -- More flexible pattern matching that handles multiline and various formats
      -- Just match add_menu_entry/add_keybinding/add_midi_mapping regardless of what comes before
      
      -- Find all add_menu_entry with name parameter
      for name in content:gmatch('add_menu_entry%s*{[^}]-name%s*=%s*"([^"]+)"') do
        table.insert(all_features, {type = "Menu Entry", name = name, file = lua_file})
      end
      
      -- Find all add_keybinding with name parameter
      for name in content:gmatch('add_keybinding%s*{[^}]-name%s*=%s*"([^"]+)"') do
        table.insert(all_features, {type = "Keybinding", name = name, file = lua_file})
      end
      
      -- Find all add_midi_mapping with name parameter
      for name in content:gmatch('add_midi_mapping%s*{[^}]-name%s*=%s*"([^"]+)"') do
        table.insert(all_features, {type = "MIDI Mapping", name = name, file = lua_file})
      end
    end
  end
  
  if #all_features == 0 then
    print("No Paketti features found!")
    return
  end
  
  -- Pick random feature
  local feature = all_features[math.random(1, #all_features)]
  local short_name = feature.name:match(".*:(.+)$") or feature.name
  
  -- Strip ... suffixes for comparison purposes
  local function strip_for_comparison(name)
    -- Remove trailing ... (dialog indicator)
    return name:gsub("%.%.%.$", "")
  end
  
  local short_name_clean = strip_for_comparison(short_name)
  
  -- Find ALL registrations with the same short name (ignoring ... markers)
  local related_features = {}
  for _, f in ipairs(all_features) do
    local f_short = f.name:match(".*:(.+)$") or f.name
    local f_short_clean = strip_for_comparison(f_short)
    if f_short_clean == short_name_clean then
      table.insert(related_features, f)
    end
  end
  
  print("----------------------------------------")
  print("RANDOM PAKETTI FEATURE FOR DOCUMENTATION")
  --print("----------------------------------------")
  print("Feature: " .. short_name)
  print("")
  print("All Registrations (" .. #related_features .. "):")
  for _, f in ipairs(related_features) do
    print("  [" .. f.type .. "] " .. f.name .. " (" .. f.file .. ".lua)")
  end
  print("----------------------------------------")
  
  renoise.app():show_status(string.format("Random: %s (%d registrations)", short_name, #related_features))
end

renoise.tool():add_keybinding{name="Global:Paketti:Random Feature for Documentation", invoke=pakettiRandomFeatureForDocumentation}
PakettiAddMenuEntry{name="Main Menu:Tools:Paketti:!Preferences:Random Feature for Documentation", invoke=pakettiRandomFeatureForDocumentation}

-- Auto-run random feature picker at startup (for development/documentation purposes)
-- GitHub Actions changes this to false during release builds.
_PAKETTI_RANDOM_FEATURE_ON_STARTUP = true
if _PAKETTI_RANDOM_FEATURE_ON_STARTUP then
  pakettiRandomFeatureForDocumentation()
end

-- Auto-reload debug: Set to true during development to auto-reload tool when files change.
-- GitHub Actions changes this to false during release builds.
-- WARNING: When true, any file save triggers full tool reload which re-executes all notifiers.
_AUTO_RELOAD_DEBUG = true

-- Initialize Block Loop Follow based on preference
if preferences.PakettiBlockLoopFollowEnabled.value and type(PakettiBlockLoopFollowEnable) == "function" then
  PakettiBlockLoopFollowEnable()
end

-- ============================================================================
-- FINAL STEP: Flush all queued menu entries in sorted (alphabetical) order.
-- This MUST be the LAST thing in main.lua, after ALL modules have loaded
-- and all PakettiAddMenuEntry / renoise.tool():add_menu_entry calls are done.
-- ============================================================================
PakettiFlushMenuEntries()

--dbug(renoise.song())
-- Added: PakettiSelectNextInstrument, PakettiSelectPreviousInstrument
