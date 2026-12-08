--[[============================================================================
PakettiDebug.lua — diagnostics for support reports

Two tools live here:

  * PakettiDumpAllSettings() — writes a single text file with EVERY Paketti
    preference (every path, checkbox and value), plus an environment header and
    the resolved RX2 decoder paths. This is the "give me all the info" method:
    when something misbehaves, dump this and send it in.

  * PakettiWavHookProbeRegister() — an experiment. Renoise is supposed to own
    .wav loading, so Paketti cannot normally intercept a dragged .wav. This
    registers a .wav sample import hook at runtime and, on the next .wav, shows
    a dialog proving the hook fired. If it fires, Paketti CAN control .wav drops
    (and "N dropped files = N instruments" becomes buildable). The hook stays
    active until Renoise is restarted.
============================================================================]]--

local separator = package.config:sub(1,1)

--------------------------------------------------------------------------------
-- Full settings dump
--------------------------------------------------------------------------------

local function paketti_debug_desktop_dir()
  local home = os.getenv("HOME") or os.getenv("USERPROFILE")
  if home and home ~= "" then return home .. separator .. "Desktop" end
  return nil
end

--- Turn the preferences XML into a flat "Section.Name = value" listing.
local function paketti_flatten_xml(xml)
  local out, stack = {}, {}
  for raw in (xml .. "\n"):gmatch("(.-)\n") do
    local line = raw:gsub("\r", "")
    local tag, val = line:match("^%s*<([%w_]+)>(.-)</[%w_]+>%s*$")
    if tag then
      local prefix = (#stack > 0) and (table.concat(stack, ".") .. ".") or ""
      out[#out + 1] = prefix .. tag .. " = " .. val
    else
      local open = line:match("^%s*<([%w_]+)>%s*$")
      if open then
        stack[#stack + 1] = open
      else
        local close = line:match("^%s*</([%w_]+)>%s*$")
        if close and #stack > 0 then stack[#stack] = nil end
      end
    end
  end
  return table.concat(out, "\n")
end

function PakettiDumpAllSettings()
  local bundle = renoise.tool().bundle_path
  local xml_name = "PakettiSettingsDump.xml"
  local xml_path = bundle .. xml_name

  -- Write the complete preferences document to XML (relative = bundle folder).
  local saved = pcall(function() preferences:save_as(xml_name) end)

  local xml = ""
  if saved then
    local f = io.open(xml_path, "r")
    if f then xml = f:read("*a") or "" f:close() end
    pcall(function() os.remove(xml_path) end)
  end

  -- Build the report.
  local L = {}
  local function add(s) L[#L + 1] = s end

  add("PAKETTI SETTINGS DUMP")
  add("Generated: " .. os.date("%Y-%m-%d %H:%M:%S"))
  add("")
  add("-- Environment --")
  add("OS platform:   " .. tostring(os.platform()))
  add("Renoise:       " .. tostring(renoise.RENOISE_VERSION))
  add("API version:   " .. tostring(renoise.API_VERSION))
  add("Tool bundle:   " .. tostring(bundle))
  add("TEMP/TMPDIR:   " .. tostring(os.getenv("TEMP") or os.getenv("TMPDIR") or "(unset)"))
  add("HOME:          " .. tostring(os.getenv("HOME") or os.getenv("USERPROFILE") or "(unset)"))
  add("")

  -- Resolved RX2 decoder paths, since those are a common support question.
  if type(rawget(_G, "PakettiRX2SetupDecoderPaths")) == "function" then
    local ok, _, rex_path, sdk = pcall(PakettiRX2SetupDecoderPaths)
    add("-- RX2 decoder (resolved) --")
    if ok then
      add("Decoder path:  " .. tostring(rex_path))
      add("SDK path:      " .. tostring(sdk))
      add("Decoder exists: " .. tostring(rex_path and io.exists(rex_path) or false))
    else
      add("Could not resolve decoder paths.")
    end
    add("")
  end

  add("-- All Paketti preferences (flattened) --")
  if xml ~= "" then
    add(paketti_flatten_xml(xml))
  else
    add("(could not read preferences XML)")
  end
  add("")

  -- Everything above (environment + RX2 paths + flattened preferences) is the
  -- human-readable report that goes into the email body. The raw XML is appended
  -- only to the saved file -- it is redundant for a reader and doubles the size.
  local body_report = table.concat(L, "\n")

  add("-- All Paketti preferences (raw XML) --")
  add(xml ~= "" and xml or "(none)")

  local report = table.concat(L, "\n")

  -- Write the text file somewhere easy to find.
  local dir = paketti_debug_desktop_dir() or bundle
  local out_path = dir .. separator .. "PakettiSettingsDump.txt"
  local wf = io.open(out_path, "w")
  if not wf then
    -- fall back to the bundle folder
    out_path = bundle .. "PakettiSettingsDump.txt"
    wf = io.open(out_path, "w")
  end
  if wf then wf:write(report) wf:close() end

  print("================ PAKETTI SETTINGS DUMP ================")
  print(report)
  print("======================================================")

  -- Show a dialog with the path and a preview.
  local vb = renoise.ViewBuilder()
  local dialog
  local content = vb:column{
    margin = 10, spacing = 8,
    vb:text{ text = "Paketti settings dumped", style = "strong" },
    vb:text{ text = "Saved to:" },
    vb:text{ text = out_path, font = "mono" },
    vb:multiline_text{ text = report, width = 600, height = 420, font = "mono" },
    vb:row{ spacing = 8,
      vb:button{ text = "Email this report to esaruoho@gmail.com", width = 300,
        notifier = function()
          -- RFC 3986 percent-encode: keep only unreserved chars literal.
          local function urlencode(s)
            return (tostring(s):gsub("[^%w%-_%.~]", function(c)
              return string.format("%%%02X", string.byte(c)) end))
          end
          -- Per-platform body, no ambiguity for the sender:
          --  * Windows launches the mailto via `cmd /c start`, whose command line
          --    is capped near 8 KB, so the ~69 KB report cannot ride in the body.
          --    The body is a plain instruction to attach the saved file instead.
          --  * macOS/Linux pass the URL straight to the mail client, so the whole
          --    readable report goes in the body and the sender just hits Send.
          local plat = os.platform()
          local body
          if plat == "WINDOWS" then
            body = "Windows limits how much text an email link can carry, so the "
              .. "Paketti settings report could not be placed in this email.\n\n"
              .. "Please attach this file before sending:\n" .. out_path .. "\n\n"
              .. "(It is on your Desktop, named PakettiSettingsDump.txt.)"
          else
            body = body_report
          end
          local url = "mailto:esaruoho@gmail.com?subject="
            .. urlencode("Paketti settings dump")
            .. "&body=" .. urlencode(body)
          if plat == "WINDOWS" then
            pcall(function() os.execute('cmd /c start "" "' .. url .. '"') end)
          elseif plat == "MACINTOSH" then
            pcall(function() os.execute('open "' .. url .. '"') end)
          else
            pcall(function() os.execute('xdg-open "' .. url .. '" >/dev/null 2>&1 &') end)
          end
        end },
      vb:button{ text = "Close", width = 100,
        notifier = function() if dialog and dialog.visible then dialog:close() end end },
    },
  }
  dialog = renoise.app():show_custom_dialog("Paketti Settings Dump", content)
  renoise.app():show_status("Paketti settings dumped to: " .. out_path)
end

PakettiAddMenuEntry{name="Main Menu:Tools:Paketti:!Preferences:Dump All Settings to Text File...",
  invoke=function() PakettiDumpAllSettings() end}
PakettiAddMenuEntry{name="Main Menu:Tools:Paketti:Dump All Paketti Settings to Text File...",
  invoke=function() PakettiDumpAllSettings() end}
renoise.tool():add_keybinding{name="Global:Paketti:Dump All Settings to Text File",
  invoke=function() PakettiDumpAllSettings() end}

--------------------------------------------------------------------------------
-- Additive WAV/AIFF/AIF/FLAC/MP3 import hook
--
-- Renoise owns .wav loading, so this is a live test of whether Paketti can
-- intercept a dragged .wav at all. When the "Paketti WAV Import Hook"
-- preference is on, Paketti registers sample import hooks for these formats. If Renoise
-- honours it, each dragged .wav is imported by Paketti -- one new pakettified
-- instrument per file (which is exactly "N dropped files = N instruments"). If
-- Renoise refuses the registration, we learn that and nothing changes.
--
-- Hooks are removed while the recorder is visible or the preference is off,
-- and restored on idle when enabled with the recorder hidden.
--------------------------------------------------------------------------------
local paketti_wav_hook_registered = false
local paketti_wav_owned_hooks = {}

-- REPORT-CARD >> features/wav-import-destination.feature
-- Remember pre-existing slots between drops, including intentionally empty ones.
-- Only a new, blank destination created by Renoise during this drop is reusable.
local paketti_wav_existing = {}
local paketti_wav_pending = {}

local function paketti_wav_finish_sample(inst, smp, cues)
  -- The host may have inserted placeholders after invoke returned. Locate the
  -- exact loaded sample rather than assuming it is still at sample index 1.
  local present = false
  for _, sample in ipairs(inst.samples) do
    if sample == smp then present = true; break end
  end
  if not present or not smp.sample_buffer.has_sample_data then return end
  for i = #inst.samples, 1, -1 do
    if inst.samples[i] ~= smp and not inst.samples[i].is_slice_alias
        and not inst.samples[i].sample_buffer.has_sample_data then
      inst:delete_sample_at(i)
    end
  end
  smp.sample_mapping.base_note = 48
  smp.sample_mapping.note_range = {0, 119}
  smp.sample_mapping.velocity_range = {0, 127}
  if cues and #cues > 1 then
    -- RIFF cue offsets are zero-based sample frames; Renoise slices are one-based.
    local positions, seen = {1}, {[1] = true}
    local frames = smp.sample_buffer.number_of_frames
    for _, cue in ipairs(cues) do
      local pos = cue.offset + 1
      if pos >= 1 and pos <= frames and pos == math.floor(pos) and not seen[pos] then
        positions[#positions + 1] = pos
        seen[pos] = true
      end
    end
    table.sort(positions)
    -- Replace any native cue interpretation to avoid duplicate/off-by-one slices.
    local old = {}
    for _, pos in ipairs(smp.slice_markers) do old[#old + 1] = pos end
    for _, pos in ipairs(old) do smp:delete_slice_marker(pos) end
    for i = 1, math.min(255, #positions) do smp:insert_slice_marker(positions[i]) end
  end
end

local function paketti_wav_remember_instruments()
  local ok, song = pcall(renoise.song)
  if not ok or not song then return end
  local pending = paketti_wav_pending
  paketti_wav_pending = {}
  for _, item in ipairs(pending) do
    -- A document switch or instrument deletion invalidates the queued target.
    if item.song == song then
      for _, inst in ipairs(song.instruments) do
        if inst == item.instrument then
          local ok_finish, err = pcall(paketti_wav_finish_sample, inst, item.sample, item.cues)
          if not ok_finish then
            print("-- Paketti WAV post-drop cleanup failed: " .. tostring(err))
            renoise.app():show_status("Paketti WAV cleanup failed: " .. tostring(err))
          else
            if item.cues and #item.cues > 1 and type(rawget(_G, "PakettiAmigoHandleSlicedImport")) == "function" then
              local inst_idx = nil
              for idx, i in ipairs(song.instruments) do
                if i == inst then inst_idx = idx; break end
              end
              if inst_idx then
                pcall(PakettiAmigoHandleSlicedImport, inst_idx, "WAV+CUE")
              end
            end
          end
          break
        end
      end
    end
  end
  paketti_wav_existing = {}
  for _, inst in ipairs(song.instruments) do paketti_wav_existing[inst] = true end
end
paketti_wav_remember_instruments()
renoise.tool().app_idle_observable:add_notifier(paketti_wav_remember_instruments)

local function paketti_wav_blank_destination(inst)
  if not inst or paketti_wav_existing[inst] or inst.name ~= "" then return false end
  if #inst.phrases > 0 or #inst.sample_device_chains > 0 then return false end
  if inst.plugin_properties.plugin_loaded then return false end
  if inst.midi_output_properties.device_name ~= "" then return false end
  for _, sample in ipairs(inst.samples) do
    if sample.sample_buffer.has_sample_data then return false end
  end
  return true
end


PakettiWavImportHookBypass = false

local function paketti_wav_basename(file_name)
  local n = tostring(file_name):match("[^/\\]+$") or "Sample"
  return (n:gsub("%.[^.]+$", ""))
end

local function paketti_wav_is_internal_file(file_name)
  if PakettiWavImportHookBypass then return true end

  local fn = tostring(file_name)
  local base = paketti_wav_basename(fn)

  -- Renoise recorded sample buffer cache & temporary workspace files:
  -- Matches TempSampleRef*, Renoise_TmpPath-*, Renoise_TmpFile-*, /Renoise-<session>/
  if fn:find("TempSampleRef")
      or fn:find("Renoise_Tmp")
      or fn:find("[/\\]Renoise%-%d+[%-_]")
      or base:match("^TempSampleRef")
      or base:match("^Renoise_Tmp") then
    return true
  end

  -- Renoise internal application UI audio & skin files (e.g. Skin/Metronome.wav):
  if base:lower() == "metronome"
      or fn:find("[/\\]Resources[/\\]Skin[/\\]")
      or fn:find("[/\\]Skin[/\\]") then
    return true
  end

  return false
end

local function paketti_wav_file_exists(path)
  if type(io.exists) == "function" then return io.exists(path) end
  local f = io.open(path, "rb")
  if f then f:close(); return true end
  return false
end

--- The actual import. Returns true if Renoise should consider the file handled.
-- Crash-evidence log (2026-12-08): every hook call is appended to a log file
-- and flushed BEFORE the hook does anything, so if Renoise crashes inside the
-- call, the path Renoise passed is already on disk.
-- macOS/Linux: ~/Library/Logs/Paketti-WavImportHook.log (or ~/Paketti-WavImportHook.log)
-- Windows: %TEMP%\Paketti-WavImportHook.log
local function paketti_wav_hook_log_path()
  local home = os.getenv("HOME")
  if home and home ~= "" then
    if io.exists(home .. "/Library/Logs") then
      return home .. "/Library/Logs/Paketti-WavImportHook.log"
    end
    return home .. "/Paketti-WavImportHook.log"
  end
  local tmp = os.getenv("TEMP") or os.getenv("TMP") or "."
  return tmp .. "\\Paketti-WavImportHook.log"
end

local function paketti_wav_hook_log_call(file_name)
  pcall(function()
    local depth = 0
    while debug.getinfo(depth + 1) do depth = depth + 1 end
    local rec = false
    pcall(function() rec = renoise.app().window.sample_record_dialog_is_visible end)
    local f = io.open(paketti_wav_hook_log_path(), "a")
    if not f then return end
    f:write(os.date("%Y-%m-%d %H:%M:%S"), "  file=", tostring(file_name),
      "  luadepth=", tostring(depth), "  recorder_open=", tostring(rec),
      "  internal=", tostring(paketti_wav_is_internal_file(file_name)), "\n")
    f:write(debug.traceback("  stack:", 3), "\n")
    f:flush()
    f:close()
  end)
end

function PakettiWavImportHookInvoke(file_name)
  paketti_wav_hook_log_call(file_name)
  -- Recorder visibility disables hook registration; guard any in-flight call too.
  if renoise.app().window.sample_record_dialog_is_visible then return false end

  -- Programmatic bypass or Renoise internal files (recording cache, skin audio)
  if paketti_wav_is_internal_file(file_name) then return false end

  -- Check if this WAV was already imported as part of an Octatrack .ot pair
  local ot_pairs = rawget(_G, "PakettiRecentlyImportedOTPairs")
  if ot_pairs and ot_pairs[file_name] then
    local elapsed = os.clock() - ot_pairs[file_name]
    if elapsed >= 0 and elapsed < 5 then
      print("-- Paketti WAV Hook: skipping duplicate for recently imported OT pair: " .. file_name)
      return true
    end
  end

  -- If this WAV has an accompanying .ot file in the same folder, delegate to OT slice importer
  local ot_sibling = tostring(file_name):gsub("%.[^.]+$", ".ot")
  if paketti_wav_file_exists(ot_sibling) and type(rawget(_G, "ot_import_filehook")) == "function" then
    print("-- Paketti WAV Hook: detected sibling .ot file " .. ot_sibling .. ", delegating to OT slice importer")
    local ok = pcall(ot_import_filehook, ot_sibling)
    if ok then return true end
  end

  local on = preferences and preferences.pakettiWavImportHook
    and preferences.pakettiWavImportHook.value

  if not on then
    -- Preference off: load the file as a plain sample in the current
    -- instrument, so .wav loading is never left broken when the hook is still
    -- registered from earlier in the session.
    local ok = pcall(function()
      local song = renoise.song()
      local inst = song.selected_instrument
      local idx = #inst.samples + 1
      inst:insert_sample_at(idx)
      song.selected_sample_index = idx
      inst.samples[idx].sample_buffer:load_from(file_name)
      inst.samples[idx].name = paketti_wav_basename(file_name)
    end)
    return ok
  end

  -- Preference on: one new pakettified instrument per dragged .wav.
  local mon
  if type(rawget(_G, "PakettiTemporarilyDisableNewSampleMonitoring")) == "function" then
    mon = PakettiTemporarilyDisableNewSampleMonitoring()
  end
  local ok, err = pcall(function()
    local song = renoise.song()
    if not paketti_wav_blank_destination(song.selected_instrument) then
      local index = song.selected_instrument_index + 1
      if not safeInsertInstrumentAt(song, index) then
        error("could not insert instrument")
      end
      song.selected_instrument_index = index
    end
    paketti_wav_existing[song.selected_instrument] = true
    if type(rawget(_G, "pakettiPreferencesDefaultInstrumentLoader")) == "function" then
      pakettiPreferencesDefaultInstrumentLoader()  -- pakettify (loads the 12st template)
    end
    local inst = song.selected_instrument
    if #inst.samples == 0 then inst:insert_sample_at(1) end
    song.selected_sample_index = 1
    local smp = inst.samples[1]
    local cues
    if tostring(file_name):lower():match("%.wav$")
        and type(rawget(_G, "PakettiWavCueParseWavCues")) == "function" then
      local parsed, info = pcall(PakettiWavCueParseWavCues, file_name)
      if parsed and info and info.cues and #info.cues > 1 then cues = info.cues end
    end
    if not smp.sample_buffer:load_from(file_name) then
      error("could not load WAV sample: " .. tostring(file_name))
    end
    local name = paketti_wav_basename(file_name)
    inst.name = name
    smp.name = name

    paketti_wav_finish_sample(inst, smp)
    -- Renoise completes its sample-slot allocation and key mapping AFTER this
    -- callback. Finalize every imported destination again on the next idle.
    paketti_wav_pending[#paketti_wav_pending + 1] = {
      song = song, instrument = inst, sample = smp, cues = cues
    }

    renoise.app():show_status("Paketti WAV hook: imported '" .. name .. "' as a new instrument")
    print("-- PakettiWavImportHook: imported '" .. name .. "' from " .. tostring(file_name))
  end)
  if type(rawget(_G, "PakettiRestoreNewSampleMonitoring")) == "function" then
    PakettiRestoreNewSampleMonitoring(mon)
  end
  if not ok then
    renoise.app():show_status("Paketti WAV hook failed: " .. tostring(err))
    print("-- PakettiWavImportHook: FAILED on " .. tostring(file_name) .. ": " .. tostring(err))
    return false
  end
  return true
end

--- Register the hook if it isn't already. Returns ok, message.
-- DISABLED 2026-12-07: Renoise reloads sample files internally (e.g. during
-- sample:copy_from() in Duplicate Instrument / Pakettify) and routes that reload
-- through any registered sample import hook. Running the hook inside that reload
-- crashes Renoise (SIGSEGV in TFileHandler::LoadHookedFile, see Renoise.log).
-- Until that is solved the hook is never registered; .wav etc load natively.
PAKETTI_WAV_IMPORT_HOOK_DISABLED = false

-- Copy guard (2026-12-07, UNTESTED live): wrap Sample:copy_from and
-- Instrument:copy_from once, centrally, so the import hook is removed for the
-- whole duration of every copy (212 call sites in 39 files go through these).
-- The idle sync puts the hook back afterwards. If the wrap cannot be installed,
-- PAKETTI_WAV_COPY_GUARD_OK stays false and the hook must stay off.
PAKETTI_WAV_COPY_GUARD_OK = false
PAKETTI_WAV_COPY_GUARD_ENABLED = false
do
  local function paketti_wav_guard_class(cls)
    local orig = cls and cls.copy_from
    if type(orig) ~= "function" then return false end
    local wrapped = function(self, other)
      if paketti_wav_hook_registered then PakettiWavImportHookUnregister() end
      local ok, err = pcall(orig, self, other)
      if not ok then error(err, 2) end
    end
    cls.copy_from = wrapped
    return rawequal(cls.copy_from, wrapped)
  end
  -- While the hook is switched off, leave Renoise's copy_from completely untouched.
  local ok, result = pcall(function()
    -- Copy guard stays OFF while we collect crash evidence: it would hide the
    -- very hook call we need to see logged.
    if PAKETTI_WAV_IMPORT_HOOK_DISABLED or not PAKETTI_WAV_COPY_GUARD_ENABLED then return false end
    return paketti_wav_guard_class(renoise.Sample) and paketti_wav_guard_class(renoise.Instrument)
  end)
  PAKETTI_WAV_COPY_GUARD_OK = (ok and result == true)
  print("-- Paketti WAV copy guard installed: " .. tostring(PAKETTI_WAV_COPY_GUARD_OK))
end

function PakettiWavImportHookRegister()
  if PAKETTI_WAV_IMPORT_HOOK_DISABLED then
    PakettiWavImportHookUnregister()
    return false, "Paketti Audio Import Hook is disabled (it crashed Renoise on Duplicate Instrument / Pakettify)"
  end
  if renoise.app().window.sample_record_dialog_is_visible then return true, "recorder visible" end
  if paketti_wav_hook_registered then return true, "already registered" end
  local ok, err = pcall(function()
    for _, ext in ipairs({"wav", "aiff", "aif", "flac", "mp3"}) do
      if not renoise.tool():has_file_import_hook("sample", {ext}) then
        renoise.tool():add_file_import_hook{
          category = "sample",
          extensions = {ext},
          invoke = function(file_name) return PakettiWavImportHookInvoke(file_name) end,
        }
        paketti_wav_owned_hooks[ext] = true
      end
    end
  end)
  if ok then paketti_wav_hook_registered = true end
  return ok, err
end

function PakettiWavImportHookUnregister()
  for ext in pairs(paketti_wav_owned_hooks) do
    pcall(function() renoise.tool():remove_file_import_hook("sample", {ext}) end)
    paketti_wav_owned_hooks[ext] = nil
  end
  paketti_wav_hook_registered = false
end

-- REPORT-CARD >> features/wav-import-destination.feature
-- No recorder visibility observable exists; synchronize registration on idle.
function PakettiWavImportHookSync()
  local is_recording = false
  if type(rawget(_G, "pakettiAmIRecording")) == "function" then
    is_recording = pakettiAmIRecording()
  else
    local ok_win, win = pcall(function() return renoise.app().window end)
    is_recording = ok_win and win and win.sample_record_dialog_is_visible
  end
  local bypassed = rawget(_G, "PakettiWavImportHookBypass")

  local enabled = preferences and preferences.pakettiWavImportHook
    and preferences.pakettiWavImportHook.value
    and not is_recording
    and not bypassed

  if enabled then
    if not paketti_wav_hook_registered then PakettiWavImportHookRegister() end
  else
    PakettiWavImportHookUnregister()
  end
end
renoise.tool().app_idle_observable:add_notifier(PakettiWavImportHookSync)

--- Menu/keybinding toggle: flips the preference and registers on first enable.
function PakettiToggleWavImportHook()
  local p = preferences.pakettiWavImportHook
  p.value = not p.value
  preferences:save_as("preferences.xml")
  if p.value then
    local ok, err = PakettiWavImportHookRegister()
    if ok then
      renoise.app():show_message(
        "Paketti Audio Import Hook ENABLED.\n\n"
        .. "Drag WAV, AIFF, AIF, FLAC or MP3 into Renoise. Each file "
        .. "becomes its own pakettified instrument.\n\n"
        .. "If dragging audio still behaves the way Renoise normally does, then "
        .. "Renoise did not intercept that audio format.")
    else
      p.value = false
      preferences:save_as("preferences.xml")
      renoise.app():show_message(
        "Renoise refused an audio import hook:\n\n" .. tostring(err)
        .. "\n\nPaketti cannot intercept those audio drops on this Renoise, so 'N "
        .. "dropped files = N instruments' has to be done after the fact with "
        .. "'Isolate Slices or Samples to New Instruments'.")
    end
  else
    PakettiWavImportHookSync()
    renoise.app():show_message(
      "Paketti Audio Import Hook set to OFF.\n\n"
      .. "New audio drags load the normal way again. (The hook itself only fully "
      .. "is now unregistered.)")
  end
end

-- Register at load if the preference is already on.
if preferences and preferences.pakettiWavImportHook
   and preferences.pakettiWavImportHook.value then
  local ok, err = PakettiWavImportHookRegister()
  if ok then
    print("-- Paketti WAV import hook: registered at load")
  else
    print("-- Paketti WAV import hook: registration refused -> " .. tostring(err))
  end
end

-- Primary user-facing switch: Main Menu:Options:Paketti Advanced WAV Loading.
-- ON = Paketti intercepts WAV/AIFF/AIF/FLAC/MP3 drags + Disk Browser loads (one
-- pakettified instrument per file, .wav cue headers become slices). OFF = plain
-- Renoise loading. The custom invoke registers the hook on first enable and shows
-- the explanatory message; pref= derives the strict-boolean checkmark (house rule 2).
PakettiAddMenuOptionsEntry{
  name = "Paketti Advanced WAV Loading",
  invoke = PakettiToggleWavImportHook,
  pref = preferences.pakettiWavImportHook }
PakettiAddMenuToggleEntry{
  name = "Main Menu:Tools:Paketti:Experimental:Paketti Advanced WAV Loading (WAV/AIFF/AIF/FLAC/MP3)",
  invoke = PakettiToggleWavImportHook,
  pref = preferences.pakettiWavImportHook }
renoise.tool():add_keybinding{name="Global:Paketti:Toggle WAV Import Hook",
  invoke=function() PakettiToggleWavImportHook() end}
