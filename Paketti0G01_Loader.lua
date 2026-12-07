local dialog
local upperbuttonwidth=160
local checkbox_spacing=20  -- Variable for checkbox spacing - adjust this to change spacing between checkboxes
local column1_width=430      -- Column 1 width (first column)
local column2_width=570      -- Column 2 width - widest row: text(150) + popup(100) + space(20) + text(150) + popup(200) = 620 + 20px buffer
local column3_width=460      -- Column 3 width

local vb = renoise.ViewBuilder()
local initial_value = nil
local dialog = nil
local separator = package.config:sub(1,1)  -- Gets \ for Windows, / for Unix

local DEBUG = false



local filter_types = {"None", "LP Clean", "LP K35", "LP Moog", "LP Diode", "HP Clean","HP K35", "HP Moog", "BP Clean", "BP K35", "BP Moog", "BandPass","BandStop", "Vowel", "Comb", "Decimator", "Dist Shape", "Dist Fold","AM Sine", "AM Triangle", "AM Saw", "AM Pulse"}

local filter_type_map = {}
for i, v in ipairs(filter_types) do
  filter_type_map[v] = i
end

-- Function to get the index of a filter type using the lookup table
local function get_filter_type_index(filter_type)
  local index = filter_type_map[filter_type]
  if index then
    if DEBUG then
      print("Found filter type: " .. filter_type .. " at index: " .. index)
    end
    return index
  else
    if DEBUG then
      print("Filter type not found, defaulting to index 1 ('None').")
    end
    return 1 -- Default to "None" if not found
  end
end

-- Initialize the filter index
local cached_filter_index = 1

local sample_rates = {22050, 44100, 48000, 88200, 96000, 192000}

-- Function to find the index of the sample rate
local function find_sample_rate_index(rate)
    for i, v in ipairs(sample_rates) do
        if v == rate then
            return i
        end
    end
    return 1 -- default to 22050 if not found
end

local os_name=os.platform()
local default_executable
if os_name=="WINDOWS"then default_executable="C:\\Program Files\\espeak\\espeak.exe"
elseif os_name=="MACINTOSH"then default_executable="/opt/homebrew/bin/espeak-ng"
else default_executable="/usr/bin/espeak-ng" end

-- Define the PakettiPluginEntry class
renoise.Document.create("PakettiPluginEntry") {
  name = renoise.Document.ObservableString(),
  path = renoise.Document.ObservableString(),
}
-- Function to create a new PakettiPluginEntry
function create_plugin_entry(name, path)
  local entry = renoise.Document.instantiate("PakettiPluginEntry")
  entry.name.value = name
  entry.path.value = path
  return entry
end

renoise.Document.create("PakettiDeviceEntry") {
  name = renoise.Document.ObservableString(),
  path = renoise.Document.ObservableString(),
  device_type = renoise.Document.ObservableString(),
}

-- Function to create a new PakettiDeviceEntry
function create_device_entry(name, path, device_type)
  local entry = renoise.Document.instantiate("PakettiDeviceEntry")
  entry.name.value = name
  entry.path.value = path
  entry.device_type.value = device_type
  return entry
end

renoise.Document.create("PakettiParameterEditorConfigParamEntry") {
  parameter_index = renoise.Document.ObservableNumber(0),
  visible = renoise.Document.ObservableBoolean(true),
  display_name = renoise.Document.ObservableString(""),
  sort_order = renoise.Document.ObservableNumber(0),
}

function PakettiCreateParameterEditorConfigParamEntry(parameter_index, visible, display_name, sort_order)
  local entry = renoise.Document.instantiate("PakettiParameterEditorConfigParamEntry")
  entry.parameter_index.value = parameter_index or 0
  entry.visible.value = (visible ~= false)
  entry.display_name.value = display_name or ""
  entry.sort_order.value = sort_order or 0
  return entry
end

renoise.Document.create("PakettiParameterEditorConfigEntry") {
  device_path = renoise.Document.ObservableString(""),
  device_name = renoise.Document.ObservableString(""),
  params = renoise.Document.DocumentList(),
}

function PakettiCreateParameterEditorConfigEntry(device_path, device_name)
  local entry = renoise.Document.instantiate("PakettiParameterEditorConfigEntry")
  entry.device_path.value = device_path or ""
  entry.device_name.value = device_name or ""
  return entry
end

function PakettiFindParameterEditorConfig(device_path)
  if not preferences or not preferences.PakettiParameterEditorConfigs or not device_path or device_path == "" then
    return nil, nil
  end

  for i = 1, #preferences.PakettiParameterEditorConfigs do
    local entry = preferences.PakettiParameterEditorConfigs:property(i)
    if entry and entry.device_path and entry.device_path.value == device_path then
      return entry, i
    end
  end

  return nil, nil
end

function PakettiRemoveParameterEditorConfig(device_path)
  local _, index = PakettiFindParameterEditorConfig(device_path)
  if not index then
    return false
  end

  preferences.PakettiParameterEditorConfigs:remove(index)
  return true
end

function PakettiUpsertParameterEditorConfig(device_path, device_name, param_rows)
  if not preferences or not preferences.PakettiParameterEditorConfigs or not device_path or device_path == "" then
    return nil
  end

  local entry = nil
  local existing_entry, existing_index = PakettiFindParameterEditorConfig(device_path)
  if existing_entry then
    entry = existing_entry
    entry.device_name.value = device_name or entry.device_name.value
    for i = #entry.params, 1, -1 do
      entry.params:remove(i)
    end
  else
    entry = PakettiCreateParameterEditorConfigEntry(device_path, device_name)
    preferences.PakettiParameterEditorConfigs:insert(#preferences.PakettiParameterEditorConfigs + 1, entry)
  end

  if param_rows then
    for i, row in ipairs(param_rows) do
      entry.params:insert(#entry.params + 1, PakettiCreateParameterEditorConfigParamEntry(
        row.parameter_index,
        row.visible,
        row.display_name,
        row.sort_order or i
      ))
    end
  end

  return entry, existing_index
end

-- FEATURE-CARD >> features/execute-command-slots.feature
function PakettiCreateExecutePreferences()
  local execute_preferences = {}

  for i = 1, 128 do
    local slot = string.format("Slot%03d", i)
    execute_preferences[slot .. "Label"] = renoise.Document.ObservableString("")
    execute_preferences[slot .. "Command"] = renoise.Document.ObservableString("")
  end

  -- Legacy 10-slot Launch App preferences. PakettiExecute.lua migrates these
  -- into the new command slots when an old preferences.xml still contains them.
  for i = 1, 10 do
    local slot = string.format("App%02d", i)
    execute_preferences[slot] = renoise.Document.ObservableString("")
    execute_preferences[slot .. "Argument"] = renoise.Document.ObservableString("")
  end

  return execute_preferences
end

preferences = renoise.Document.create("ScriptingToolPreferences") {
  singlewaveformwriterhex=true,
  singlewaveformwriterbootscene=1,  -- Single Cycle Waveform Writer boot scene: 1=Full, 2=Canvas Only (minimal)
  -- Music Mouse: persisted performance settings (tempo + loudness survive close/reopen + reload)
  pakettiMusicMouseTempoBasic = 100,
  pakettiMusicMouseTempoAlt = 200,
  pakettiMusicMouseSyncBPM = true,
  pakettiMusicMouseLoudness = 102,
  pakettiMusicMouseSeeds = "",
  pakettiMusicMouseFav1 = "Triangle",
  pakettiMusicMouseFav2 = "Square",
  pakettiMusicMouseFav3 = "Saw",
  pakettiMusicMouseHidePianos = false,
  pakettiMusicMouseHideDetails = false,
  pakettiMusicMouseHidePattern = false,
  pakettiMusicMouseHideRecRow = false,
  pakettiMusicMousePreviewWave = false,
  pakettiMusicMouseDispLo = 24,
  pakettiMusicMouseDispHi = 96,
  pakettiMusicMouseStrumMs = 28,
  pakettiMusicMouseStrum = false,
  pakettiMusicMouseArpRateDen = 16,
  -- Struck-sound shape. Length in milliseconds, decay in tenths (45 = 4.5), so
  -- both survive as plain integers. Defaults are the original bell.
  pakettiMusicMouseBellMs = 1300,
  pakettiMusicMouseBellDecay = 45,
  pakettiCanvasFontStyle="8bit",  -- "8bit" (Asteroids-style) or "monospace"; mirrors to every canvas dialog
  paketti_auto_disk_browser_mode = 0,  -- 0=Do Nothing, 1=Hide, 2=Show
  pakettiRePitchEnhanced = false,
  pakettiStepMuteWindowSize = 8,  -- Step Mute sliding-window size / live MIDI-button count: 8, 16, 32, or 64
  PakettiSteppersGlobalStepCount="16",
  UserSetTunings="",
  AutoInputTuning="false",
  MinimizedPitchControlSmall=false,
  PolyendRoot="",
  PolyendLocalPath="",
  PolyendLocalBackupPath="",
  PolyendUseLocalBackup=false,
  pakettiMarkerLine = 1,
  pakettiMarkerSequence = 1,
  pakettiMarkerExists = false,
  PolyendPTISavePath="",
  PolyendWAVSavePath="",
  PolyendUseSavePaths=true,
  pakettifyReplaceInstrument=false,
  pakettiInstrumentProperties=0,  -- 0=Do Nothing, 1=Hide, 2=Show
  pakettiPitchSliderRange=2,
  pakettiREXBundlePath = "." .. separator .. "rx2",
  pakettiShowSampleDetails=false,
  pakettiShowSampleDetailsFrequencyAnalysis=true,
  pakettiSampleDetailsCycles=1,
  pakettiAlwaysOpenDSPsOnTrack=false,
  pakettiAlwaysOpenSampleFXChainDevices=false,
  pakettiSampleRangeDeviceLoaderEnabled=false,
  pakettiNetDriveWatcherEnabled=false,
  pakettiNetDriveWatcherFolder="/private/tmp/netdrive/2logic",
  pakettiNetDriveWatcherStableSeconds=1,
  pakettiNetDriveWatcherPollSeconds=1,
  pakettiNetDriveWatcherLastLoadedSignature="",
  -- Durable "load-after" cutoff (epoch seconds). Files modified strictly BEFORE
  -- this instant are never loaded, and it is advanced to each loaded file's mtime
  -- and saved, so the watcher resumes across restarts instead of starting fresh.
  pakettiNetDriveWatcherLoadAfter=0,
  pakettiLoaderDontCreateAutomationDevice=false,
  pakettiWipeExplodedTrack=false,
  pakettiAutomationFormat=2,
  pakettiAutomationWipeAfterSwitch=true,
  SelectedSampleBeatsyncLines = false,
  pakettiLoadOrder = false,
  pakettiDeviceLoadBehaviour = 3, -- 1=Open External Editor, 2=Open Selected Parameter Dialog, 3=Do Nothing
  pakettiOctaMEDNoteEchoDistance=2,
  pakettiOctaMEDNoteEchoMin=1,
  pakettiOctaMEDNoteEchoMode=1, -- 1=Same Column, 2=Next Note Column, 3=Next Track
  pakettiOctaMEDNoteEchoInstrument=0, -- 0=Same Instrument, 1+=Use that instrument index
  pakettiRotateSampleBufferCoarse=1000,
  pakettiRotateSampleBufferFine=10,
  pakettiBlendValue = 40,
  pakettiNoteGateMidiDeviceName = "",
  pakettiNoteGateChannel = 0, -- 0 = any, 1-16 = specific
  pakettiNoteGateLatchMode = false,
  pakettiNoteGateWriteAutomation = true,
  pakettiNoteGatePatternScanner = true,
  pakettiNoteGateAutoStart = false,
  pakettiNoteGateTargets = "", -- legacy v1 format (auto-migrated)
  pakettiNoteGateTargetsBySong = "", -- v2: per-song bucketed targets
  pakettiNoteGateSustainPedalEnabled = false,
  -- Paketti Chords: the whole progression plus the dialog's global settings,
  -- serialized on one line so closing the dialog does not lose the chords.
  pakettiChordsState = "",
  pakettiDialogClose="esc",
  pakettiShowShortcutHints = true,
  pakettiObliqueStrategiesOnStartup = true,
  pakettiPlayerProEffectDialogDarkMode = false,
  pakettiPlayerProEffectCanvasWrite = false,
  pakettiPlayerProEffectCanvasSubColumn = false,
  pakettiPlayerProNoteCanvasWrite = false,
  pakettiPlayerProNoteCanvasPianoKeys = false,
  pakettiPlayerProNoteCanvasSpray = false,
  pakettiPlayerProNoteCanvasClearSelection = true,
  pakettiPlayerProAlwaysOpen = false,
  pakettiPlayerProSmartSubColumn = true,
  pakettiPlayerProAutoHideOnFrameSwitch = true,
  pakettiInstrumentInfoDialogHeight=750,
  pakettiEnableGlobalGrooveOnStartup=false,
  pakettiKeepSequenceSorted=0,  -- 0=Do Nothing, 1=False, 2=True
  pakettiRandomizeBPMOnNewSong=false,
  pakettiPatternStatusMonitor=false,
  pakettiAuditionOnLineChangeEnabled=false,
  pakettiTriggerOnInputEnabled=false,
  pakettiFrameCalculatorLiveUpdate=1, -- 1=Off, 2=Song to Line, 3=Pattern to Line, 4=Both
  PakettiSBxFollowEnabled=false,
  PakettiPhraseFollowPatternPlayback=false,
  pakettiFollowPagePattern=false,
  
  -- PhraseVoice Orchestration Preferences
  PakettiPhraseVoiceOutputMode="track",      -- "track" or "column"
  PakettiPhraseVoiceMaxVoices=8,             -- Max concurrent voices (track mode)
  PakettiPhraseVoiceMaxColumns=12,           -- Max concurrent voices (column mode)
  PakettiPhraseVoicePhaseLockEnabled=true,   -- Global phase lock setting
  PakettiPhraseVoiceOperationMode="switcher", -- "editor" or "switcher"
  PakettiPhraseVoicePreserveExistingNotes=true,  -- Don't overwrite existing pattern data
  PakettiPhraseVoiceFadeOutEnabled=false,    -- Fade out voices on stop
  PakettiPhraseVoiceAdditiveMode=false,      -- Additive layering mode
  PakettiPhraseVoiceDebugEnabled=false,      -- Debug logging mode
  
  pakettiCaptureLastTakeSmartNoteOff=true,
  pakettiPageJumpMode=1, -- 1=LPB x2, 2=LPB, 3=LPB x4, 4=Custom Lines
  pakettiPageJumpLines=16, -- used when pakettiPageJumpMode=4
  pakettiEditStepNoteOffMode=1, -- 1=Off, 2=Above EditStep, 3=Below Input Note, 4=Halfway
  pakettiEditStepNoteOffLastActiveMode=4, -- 2=Above EditStep, 3=Below Input Note, 4=Halfway
  pakettiSwitcharooAutoGrab=true,
  PakettiImpulseTrackerF8=1,
  PakettiImpulseTrackerBlockLoopOff=3, -- 1=Always turn off, 2=Only when Block Loop Follow disabled, 3=Never turn off
  PakettiBlockLoopFollowEnabled=false, -- Block Loop Follows Edit Cursor feature
  PakettiCaptureTrackFromInstrumentMode=0, -- 0=Disabled, 1=Pattern Editor, 2=Not Pattern Editor, 3=All Frames
  PakettiSelectTrackSelectInstrument=false,  -- When switching tracks, automatically select the instrument used in that track
  PakettiDeviceChainPath = "." .. separator .. "DeviceChains" .. separator,
  PakettiIRPath = "." .. separator .. "IR" .. separator,
  PakettiLFOWriteDelete=true,
  -- EQ30 visual options
  PakettiEQ30ColumnGradient=false,
  -- EQ30 automation playmode (1=Points, 2=Lines, 3=Curves)
  PakettiEQ30AutomationPlaymode=2,
  -- EQ30 behavior preferences
  PakettiEQ30Autofocus=true,
  PakettiEQ30MinimizeDevices=false,
  -- Canvas Experiments automation playmode (1=Points, 2=Lines, 3=Curves)
  PakettiCanvasAutomationPlaymode=2,
  upperFramePreference=0,
  _0G01_Loader=false,
  RandomBPM=false,
  RandomBPMMin=60,
  RandomBPMMax=180,
  loadPaleGreenTheme=false,
  PakettiStripSilenceThreshold=0.0121,
  PakettiMoveSilenceThreshold=0.0121,
  renderSampleRate=88200,
  renderBitDepth=32,
  renderBypass=false,
  RenderDCOffset=false,
  renderInterpolation="precise",  -- "default" or "precise"
  experimentalRenderPriority="high",  -- "high" or "realtime"
  experimentalRenderSilenceMultiplier=1,  -- 0, 1, 3, or 7 silences
  experimentalRenderRemoveSilence=false,  -- Remove silence from end after rendering
  pakettiEditMode=1,
  pakettiLoaderInterpolation=1,
  pakettiLoaderFilterType="LP Clean",
  pakettiLoaderOverSampling=true,
  pakettiLoaderOneshot=false,
  pakettiLoaderAutofade=true,
  pakettiLoaderAutoseek=false,
  pakettiLoaderLoopMode=1,
  pakettiLoaderNNA=2,
  pakettiLoaderLoopExit=false,
  pakettiLoaderMoveSilenceToEnd=false,
  pakettiLoaderNormalizeSamples=false,
  pakettiLoaderNormalizeLargeSamples=false,
  pakettiMODToWAVSourceFolder="",
  pakettiMODToWAVOutputFolder="",
  pakettiMODToWAVSeparateOutput=false,
  pakettiMODToWAVRecurse=true,
  pakettiMODToWAVRateMode=1,  -- 1=Amiga 8363Hz (finetuned), 2=8363Hz fixed, 3=16726Hz, 4=22050Hz, 5=44100Hz
  pakettiMODToWAVSkipExisting=false,
  pakettiXRNIToWAVSourceFolder="",
  pakettiXRNIToWAVOutputFolder="",
  pakettiXRNIToWAVSeparateOutput=false,
  pakettiXRNIToWAVRecurse=true,
  pakettiXRNIToWAVSkipExisting=false,
  pakettiMODToXRNISourceFolder="",
  pakettiMODToXRNIOutputFolder="",
  pakettiMODToXRNISeparateOutput=false,
  pakettiMODToXRNIRecurse=true,
  pakettiMODToXRNIPerModule=false,  -- false = one .xrni per sample, true = one .xrni per module
  pakettiMODToXRNISkipExisting=false,
  pakettiStemLoaderDestructive=false,  -- When enabled, clears all tracks and patterns before loading stems
  pakettiStemLoaderAutoSliceOnMixedRates=true,  -- Auto-switch to slice mode when mixed sample rates detected
  pakettiLoadToAllTracksPosition=true,  -- false = First (position 2), true = Last (end of chain)
  pakettiRealtimeSliceShowNewestSlice=false,  -- false = Show Original Sample, true = Show Newest Slice
  pakettiRealtimeSliceSnapGrid=1,  -- 1=Off, 2=1/4, 3=1/8, 4=1/16, 5=1/32, 6=1/64
  pakettiPolyendOpenDialog=true,
  pakettiExplodeTrackNaming=true,  -- Enable note+instrument naming for exploded tracks (e.g. "C-4 MyInstrument")
  selectionNewInstrumentSelect=false,
  selectionNewInstrumentLoop=2,
  selectionNewInstrumentInterpolation=4,
  selectionNewInstrumentAutofade=true,
  selectionNewInstrumentAutoseek=false,
  pakettiPitchbendLoaderEnvelope=false,
  pakettiSlideContentAutomationToo=true,
  pakettiUnisonDetune=25,
  pakettiUnisonDetuneFluctuation=true,
  pakettiUnisonDetuneHardSync=false,
  pakettiUnisonDuplicateInstrument=true,
  pakettiMaxFrameSize=10000000,  -- Default 10MB worth of frames
  pakettiAutomaticRenameTrack=false,  -- Automatic track renaming based on played samples
  PakettiHyperEditCaptureTrackColor=false,
  PakettiHyperEditAutoFit=true,
  PakettiHyperEditManualRows=8,
  PakettiHyperEditMidiWrite=false,  -- live MIDI-knob writing into the playing/edit step
  PakettiHyperEditMode="effect",  -- "effect" = track device params -> automation; "stepper" = instrument Stepper modulation devices
  PakettiHyperEditSculptMode=1,  -- Cirklon-style sculpt: 1=Regular(off) 2=Sculpt ABS 3=Sculpt REL 4=Random ABS 5=Random REL
  PakettiHyperEditSculptKnobA=0,  -- sculpt knob A (-127..127, 127 thought of as 1.0); ABS target/range-low, REL signed offset
  PakettiHyperEditSculptKnobB=0,  -- sculpt knob B (-127..127); range-high for Random modes
  PakettiHyperEditSculptRampMs=120,  -- repeating interval (ms) for the SCULPT hold ramp while stopped
  PakettiHyperEditGangEnabled=false,  -- Cirklon-style Gang: shape every Nth step at once instead of just the playing/edit step
  PakettiHyperEditGangEvery=1,  -- gang interval N (1 = every step, 3 = every 3rd step)
  PakettiHyperEditGangOffset=0,  -- gang offset (shifts which steps are ganged)
  PakettiEightOneTwentyMidiMixAutoStart=false,  -- auto-open the Akai MidiMix bridge at startup so its step LEDs/buttons work headlessly
  PakettiEightOneTwentyAPCAutoStart=false,  -- auto-arm the Akai APC Key 25 step sequencer at startup so it works headlessly
  PakettiEightOneTwentyLPD8AutoStart=false,  -- auto-arm the Akai LPD8 step sequencer at startup (pages over the current step mode)
  pakettiGroovebox8120FollowAPC=false,      -- APC Key 25 "follow with controller": page its step view to track the playhead (per-controller, independent)
  pakettiGroovebox8120FollowMidiMix=false,  -- MidiMix "follow with controller": window its 16 LEDs to track the playhead (per-controller, independent)
  pakettiGroovebox8120FollowLPD8=false,     -- LPD8 "follow with controller": page its 8 pads to track the playhead (per-controller, independent)
  PakettiMCPAutoStart=false,  -- keep the PakettiMCP HTTP server (localhost:19714) running: re-start it on tool reload / song load / if it goes down, so external MCP clients (and the MLX bridge) stay connected
  pakettiDefaultXRNI = pakettiGetVersionedPresetPath("12st_Pitchbend.xrni"),
  pakettiDefaultDrumkitXRNI = pakettiGetVersionedPresetPath("12st_Pitchbend_Drumkit_C0.xrni"),
  pakettiDefaultMidiMappingPath = "",
  pakettiPresetPlusPlusDeviceChain = (PAKETTI_API >= 6.1)
    and ("DeviceChains" .. separator .. "hipass_lopass_dcoffset.xrnt")
    or "",  -- v2-only chain; use <None> on older API
  -- AutoSamplify Settings
  pakettiAutoSamplifyMonitoring = false,
  pakettiAutoSamplifyPakettify = false,
  pakettiAmigoRX2Import = false,
  pakettiSliceFadeOutMs = 2,
  pakettiSliceFadeInMs = 0,
  -- Groovebox 8120: when opening 8120 on an empty song (no real instruments),
  -- create the 8 instrument slots and load the Paketti Default Instrument into
  -- each (rows 01-08). Fires only on 8120 open, never on New Song.
  pakettiEightOneTwentyAutoFillDefaultSlots = true,
  -- FEATURE-CARD >> features/8120-live-sample-names.feature
  pakettiEightOneTwentyLivePerStepNames = true,
  -- Import Hooks Settings (Master toggle + individual format toggles)
  pakettiImportHooksEnabled = true,  -- Master toggle for all import hooks
  pakettiImportREX = true,           -- REX (.rex) import
  pakettiImportRX2 = true,           -- RX2 (.rx2) import
  -- REPORT-CARD >> features/rx2-24bit-import.feature
  pakettiRX2DebugDialog = false,     -- opt in to the Windows RX2 import diagnostic dialog
  pakettiRX2NativeDecoder = true,   -- decode .rx2 in Lua instead of running the external decoder binary
  pakettiWavImportHook = false,      -- additive WAV/AIFF/AIF/FLAC/MP3 drops, one pakettified instrument per file
  pakettiImportIFF = true,           -- IFF (.iff, .8svx, .16sv) import
  pakettiImportSF2 = true,           -- SF2 (.sf2) import
  pakettiImportITI = true,           -- ITI (.iti) import
  pakettiImportEXS24 = true,         -- EXS24 (.exs) import (Logic sampler)
  pakettiImportEXS24SplitGroups = true,  -- EXS24: one Renoise instrument per group (articulation)
  pakettiSampleLibraryRoots = "",    -- newline-separated absolute paths used by importers to relocate missing samples
  pakettiLoadSampleBrowserLastDir = "", -- last folder used by the Load Sample (Keyjazz Preview) browser
  pakettiLoadSampleBrowserLastFile = "", -- last highlighted filename, restored on reopen
  pakettiLoadSampleBrowserPresets = "", -- up to 12 newline-separated folder presets (F1-F12)
  pakettiImportOT = true,            -- OT (.ot) import
  pakettiImportWT = true,            -- WT (.wt) import
  pakettiImportSTRD = true,          -- STRD (.strd, .work) import
  pakettiImportPTI = true,           -- PTI/MTI (.pti, .mti) import
  pakettiImportMTP = true,           -- MTP/MT (.mtp, .mt) import
  pakettiImportAbleton = true,       -- Ableton Live (.adv, .adg, .als, .alc) import
  pakettiImportMID = true,           -- MIDI (.mid) import
  pakettiImportTXT = true,           -- TXT (.txt) import - eSpeak
  pakettiImportImage = true,         -- Image (.png, .bmp, .jpg, .jpeg, .gif) import
  pakettiImportCSV = true,           -- CSV (.csv) import - PCMWriter
  pakettiImportEXE = true,           -- Raw binary (.exe, .dll, .bin, .sys, .dylib) import
  pakettiImportDWVW = true,          -- DWVW (.c01-.c12, .dwvw) import - Yamaha TX16W / Typhoon
  pakettiImportKSF = true,           -- Korg Trinity/Triton (.ksf) sample import
  pakettiImportKMP = true,           -- Korg Trinity/Triton (.kmp) multisample import
  pakettiImportKSC = true,           -- Korg Trinity/Triton (.ksc) performance script import
  pakettiImportSXT = true,           -- Reason NN-XT (.sxt) patch import
  pakettiImportMV0 = true,           -- Roland MV-8000/8800 (.mv0) patch import
  pakettiImportAkai = true,          -- Akai (.s/.snd/.akp/.p/.pgm) sample+program import
  pakettiInterpolateBeyondOscillations = 1, -- Interpolate Beyond wave-shape oscillation count (decoupled from Edit Step)
  -- DWVW export defaults (Yamaha TX16W / Typhoon .C01)
  pakettiDWVWSampleRate = 33333,     -- TX16W standard sample rate
  pakettiDWVWWordSize = 12,          -- TX16W native bit depth
  pakettiDWVWForceMono = true,       -- TX16W is a mono sampler
  -- Installed TX16W sample memory, in 12-bit sample points. The machine ships
  -- with 1.5 MB and takes up to 6 MB; the Typhoon manual defines the unit as
  -- "one sample point is a 12-bit value, bytes = points * 1.5". Stock is the
  -- safe default, so the export warns rather than surprising anyone.
  pakettiTX16WSamplePoints = 1048576,
  -- The TX16W modulation table: 8 entries of source:destination:freeze:a:b,
  -- written into every exported voice. The default is the factory routing
  -- (pitch bend to pitch, wheel to LFO1 depth, and so on).
  pakettiTX16WModMatrix = "5:0:0:2:0,4:7:0:0:100,13:7:0:0:0,11:0:0:2:0,11:1:0:0:0,2:5:1:0:0,0:4:1:0:0,12:3:0:0:0",
  -- Quick Sample to New Track Settings
  pakettiQuickSampleTrackVolume = true,  -- Set new track volume to -30dB for safe recording levels
  -- (Overdub Pattern Sync is deliberately NOT a preference — every Paketti
  --  Overdub start turns the Sample Recorder's Pattern Sync on unconditionally.
  --  See recordtocurrenttrack() in PakettiRecorder.lua.)
  -- MPC Cycler Settings
  pakettiMPCCyclerLastSampleFolder = "",
  pakettiMPCCyclerLastInstrumentFolder = "",
  pakettiMPCCyclerSampleIndex = 1,
  pakettiMPCCyclerInstrumentIndex = 1,
  pakettiMPCCyclerGlobalLock = false,
  pakettiMPCCyclerPreviewEnabled = false,
  -- Glider (Quantized Legato Engine) Preferences
  pakettiGliderEnabled = false,
  pakettiGliderDuration = 4,
  pakettiGliderMode = "live",        -- "live" or "noteoff"
  pakettiGliderMinInterval = 1,
  pakettiGliderLegatoOnly = true,
  pakettiGliderMultiLine = true,
  pakettiGliderMidiDevice = "",
  pakettiGliderScaleFactor = 16,     -- Base scale factor for Gxx calculation
  pakettiGliderDebug = false,        -- Debug logging toggle
  -- Slice Tools Dialog section visibility
  pakettiSliceToolsShowWipeSlicePhrase = true,
  pakettiSliceToolsShowWipeSlicePattern = true,
  pakettiSliceToolsShowEqualSlicing = true,
  pakettiSliceToolsShowZeroCrossing = true,
  pakettiSliceToolsShowAdvanced = true,
  pakettiSliceToolsShowLoopMode = true,
  pakettiSliceToolsShowToPattern = true,
  pakettiSliceToolsShowToPhrase = true,
  pakettiSliceToolsShowMarkerMgmt = true,
  pakettiSliceToolsShowDrumChain = true,
  pakettiSliceToolsShowBeatsync = true,
  pakettiSliceToolsShowSpecialized = true,
  pakettiSliceToolsShowGapFill = true,
  -- Dynamic Macro Toolbar slot assignments
  PakettiDMTSlot01 = "",
  PakettiDMTSlot02 = "",
  PakettiDMTSlot03 = "",
  PakettiDMTSlot04 = "",
  PakettiDMTSlot05 = "",
  PakettiDMTSlot06 = "",
  PakettiDMTSlot07 = "",
  PakettiDMTSlot08 = "",
  PakettiDMTSlot09 = "",
  PakettiDMTSlot10 = "",
  -- Optional additional folder scanned for Dynamic Macro Toolbar .txt presets (in addition to the bundle's DynamicMacro folder)
  PakettiDMTCustomPresetPath = "",
  ActionSelector = {
 Index01="",
 Index02="",
 Index03="",
 Index04="",
 Index05="",
 Index06="",
 Index07="",
 Index08="",
 Index09="",
 Index10="",
 Index11="",
 Index12="",
 Index13="",
 Index14="",
 Index15="",
 Index16="",
 Index17="",
 Index18="",
 Index19="",
 Index20="",
 Index21="",
 Index22="",
 Index23="",
 Index24="",
 Index25="",
 Index26="",
 Index27="",
 Index28="",
 Index29="",
 Index30="",
 Index31="",
 Index32="",
 Index33="",
 Index34="",
 Index35="",
 Index36="",
 Index37="",
 Index38="",
 Index39="",
 Index40="",
 Index41="",
 Index42="",
 Index43="",
 Index44="",
 Index45="",
 Index46="",
 Index47="",
 Index48="",
 Index49="",
 Index50="",
  },
  UserPreferences = {
    userPreferredDevice01 = "<None>",
    userPreferredDevice02 = "<None>",
    userPreferredDevice03 = "<None>",
    userPreferredDevice04 = "<None>",
    userPreferredDevice05 = "<None>",
    userPreferredDevice06 = "<None>",
    userPreferredDevice07 = "<None>",
    userPreferredDevice08 = "<None>",
    userPreferredDevice09 = "<None>",
    userPreferredDevice10 = "<None>",
    userPreferredDeviceLoad = true
  },
  WipeSlices = {
    WipeSlicesLoopMode=2,
    WipeSlicesLoopRelease=false,
    WipeSlicesBeatsyncMode=1,
    WipeSlicesOneShot=false,
    WipeSlicesAutoseek=false,
    WipeSlicesAutofade=true,
    WipeSlicesMuteGroup=1,
    WipeSlicesNNA=1,
    WipeSlicesBeatsyncGlobal=false,
    sliceCounter=1,
    SliceLoopMode=true, 
    slicePreviousDirection=1
  },
  SlicePro = {
    SliceProBeatsyncEnabled=false,  -- Enable/disable beat sync on slices (default off)
    SliceProExtendedSync=false, -- Inject >512 beat_sync_lines via BeatSyncHack XRNI roundtrip (macOS/Linux; runtime only, XRNS stays safe)
    SliceProBeatsyncMode=1,     -- 1=Repitch, 2=Percussion, 3=Texture
    SliceProMuteGroup=0,        -- 0-15 (0 = none)
    SliceProNNA=1,              -- 1=Cut, 2=Note Off, 3=Sustain
    SliceProLoopMode=1,         -- 1=Off, 2=Forward, 3=Reverse, 4=PingPong
    SliceProAutofade=true,
    SliceProLoopRelease=false,
    SliceProOneShot=true,       -- Set one-shot mode on slices
    SliceProRequireSampleEditor=false,  -- When true, only works in Sample Editor
    SliceProOverrides="",       -- Persistent overrides storage (serialized string)
    SliceProFallbackOnLowConfidence=true,  -- Use intelligent detection as fallback
    SliceProConfidenceThreshold=0.3  -- Below this confidence, use fallback
  },
  AppSelection = {
    AppSelection1="",
    AppSelection2="",
    AppSelection3="",
    AppSelection4="",
    AppSelection5="",
    AppSelection6="",
    FilterMode1=false,
    FilterMode2=false,
    FilterMode3=false,
    FilterMode4=false,
    FilterMode5=false,
    FilterMode6=false,
    FilterArgs1="",
    FilterArgs2="",
    FilterArgs3="",
    FilterArgs4="",
    FilterArgs5="",
    FilterArgs6="",
    FilterUseStdin1=false,
    FilterUseStdin2=false,
    FilterUseStdin3=false,
    FilterUseStdin4=false,
    FilterUseStdin5=false,
    FilterUseStdin6=false,
    FilterUseStdout1=false,
    FilterUseStdout2=false,
    FilterUseStdout3=false,
    FilterUseStdout4=false,
    FilterUseStdout5=false,
    FilterUseStdout6=false,
    FilterOutputMode="New Instrument",
    SmartFoldersApp1="",
    SmartFoldersApp2="",
    SmartFoldersApp3=""
  },
  pakettiThemeSelector = {
    PreviousSelectedTheme = "",
    FavoritedList = { "<No Theme Selected>" }, 
    RenoiseLaunchFavoritesLoad = false,
    RenoiseLaunchRandomLoad = false
  },
  PakettiJumpRowCommands = false,
  PakettiJumpForwardBackwardCommands = false,
  PakettiTriggerPatternLineCommands = false,
  PakettiInstrumentTransposeCommands = false,
  PakettiPlayAndLoopPatternCommands = true,
  UserDefinedSampleFolders01="",
  UserDefinedSampleFolders02="",
  UserDefinedSampleFolders03="",
  UserDefinedSampleFolders04="",
  UserDefinedSampleFolders05="",
  UserDefinedSampleFolders06="",
  UserDefinedSampleFolders07="",
  UserDefinedSampleFolders08="",
  UserDefinedSampleFolders09="",
  UserDefinedSampleFolders10="",
  PakettiFuzzySampleSearchPath="",

  pakettieSpeak = {
    word_gap=3,
    capitals=5,
    pitch=35,
    amplitude=05,
    speed=150,
    language=40,
    voice=2,
    text="Good afternoon, this is eSpeak, a Text-to-Speech engine, speaking. Shall we play a game?",
    executable=default_executable,
    clear_all_samples=true,
    add_render_to_current_instrument=false,
    render_on_change=false,
    dont_pakettify = false
  },
  OctaMEDPickPutSlots = {
    SetSelectedInstrument=false,
    UseEditStep=false,
    Slot01="",
    Slot02="",
    Slot03="",
    Slot04="",
    Slot05="",
    Slot06="",
    Slot07="",
    Slot08="",
    Slot09="",
    Slot10="",
    RandomizeEnabled=false,
    RandomizePercentage=10,
  },
  PakettiPatternPreset = {
    PutAtCursor=false,
    UseEditStep=false,
    AdvanceToEnd=false,
    Slot01="", Slot02="", Slot03="", Slot04="",
    Slot05="", Slot06="", Slot07="", Slot08="",
    Slot09="", Slot10="", Slot11="", Slot12="",
    Slot13="", Slot14="", Slot15="", Slot16="",
    Slot17="", Slot18="", Slot19="", Slot20="",
    Slot21="", Slot22="", Slot23="", Slot24="",
    Slot25="", Slot26="", Slot27="", Slot28="",
    Slot29="", Slot30="", Slot31="", Slot32="",
    Slot01Name="", Slot02Name="", Slot03Name="", Slot04Name="",
    Slot05Name="", Slot06Name="", Slot07Name="", Slot08Name="",
    Slot09Name="", Slot10Name="", Slot11Name="", Slot12Name="",
    Slot13Name="", Slot14Name="", Slot15Name="", Slot16Name="",
    Slot17Name="", Slot18Name="", Slot19Name="", Slot20Name="",
    Slot21Name="", Slot22Name="", Slot23Name="", Slot24Name="",
    Slot25Name="", Slot26Name="", Slot27Name="", Slot28Name="",
    Slot29Name="", Slot30Name="", Slot31Name="", Slot32Name="",
  },
  PakettiClipboard = {
    Slot01="", Slot01Name="",
    Slot02="", Slot02Name="",
    Slot03="", Slot03Name="",
    Slot04="", Slot04Name="",
    Slot05="", Slot05Name="",
    Slot06="", Slot06Name="",
    Slot07="", Slot07Name="",
    Slot08="", Slot08Name="",
    Slot09="", Slot09Name="",
    Slot10="", Slot10Name="",
  },
  RandomizeSettings = {
    pakettiRandomizeSelectedDevicePercentage=50,
    pakettiRandomizeSelectedDevicePercentageUserPreference1=10,
    pakettiRandomizeSelectedDevicePercentageUserPreference2=25,
    pakettiRandomizeSelectedDevicePercentageUserPreference3=50,
    pakettiRandomizeSelectedDevicePercentageUserPreference4=75,
    pakettiRandomizeSelectedDevicePercentageUserPreference5=90,
    pakettiRandomizeAllDevicesPercentage=50,
    pakettiRandomizeAllDevicesPercentageUserPreference1=10,
    pakettiRandomizeAllDevicesPercentageUserPreference2=25,
    pakettiRandomizeAllDevicesPercentageUserPreference3=50,
    pakettiRandomizeAllDevicesPercentageUserPreference4=75,
    pakettiRandomizeAllDevicesPercentageUserPreference5=90,
    pakettiRandomizeSelectedPluginPercentage=50,
    pakettiRandomizeSelectedPluginPercentageUserPreference1=10,
    pakettiRandomizeSelectedPluginPercentageUserPreference2=20,
    pakettiRandomizeSelectedPluginPercentageUserPreference3=30,
    pakettiRandomizeSelectedPluginPercentageUserPreference4=40,
    pakettiRandomizeSelectedPluginPercentageUserPreference5=50,
    pakettiRandomizeAllPluginsPercentage=50,
    pakettiRandomizeAllPluginsPercentageUserPreference1=10,
    pakettiRandomizeAllPluginsPercentageUserPreference2=20,
    pakettiRandomizeAllPluginsPercentageUserPreference3=30,
    pakettiRandomizeAllPluginsPercentageUserPreference4=40,
    pakettiRandomizeAllPluginsPercentageUserPreference5=50,
    pakettiRandomizeSampleFXDevicePercentage=50,
    pakettiRandomizeSampleFXDevicePercentageUserPreference1=10,
    pakettiRandomizeSampleFXDevicePercentageUserPreference2=25,
    pakettiRandomizeSampleFXDevicePercentageUserPreference3=50,
    pakettiRandomizeSampleFXDevicePercentageUserPreference4=75,
    pakettiRandomizeSampleFXDevicePercentageUserPreference5=100
  },
  PakettiYTDLP = {
    PakettiYTDLPLoopMode=2,
    PakettiYTDLPClipLength=10,
    PakettiYTDLPAmountOfVideos=1,
    PakettiYTDLPLoadWholeVideo=true,
    PakettiYTDLPOutputDirectory="Set this yourself, please.",
    PakettiYTDLPFormatToSave=1,
    PakettiYTDLPPathToSave="<No path set>",
    PakettiYTDLPNewInstrumentOrSameInstrument=true,
    PakettiYTDLPYT_DLPLocation="/opt/homebrew/bin/yt-dlp"  
  },  
  pakettiCheatSheet = {
    pakettiCheatSheetRandomize=false,
    pakettiCheatSheetRandomizeMin=0,
    pakettiCheatSheetRandomizeMax=255,
    pakettiCheatSheetFillAll=100,
    pakettiCheatSheetRandomizeWholeTrack=false,
    pakettiCheatSheetRandomizeSwitch=false,
    pakettiCheatSheetRandomizeDontOverwrite=false,
    pakettiCheatSheetOnlyModifyEffects=false,
    pakettiCheatSheetOnlyModifyNotes=false,
  }, 
  pakettiPhraseInitDialog = {
    Autoseek = false,
    PhraseLooping = true,
    VolumeColumnVisible = false,
    PanningColumnVisible = false,
    InstrumentColumnVisible = false,
    DelayColumnVisible = false,
    SampleFXColumnVisible = false,
    NoteColumns = 1,
    EffectColumns = 0,
    Shuffle = 0,
    LPB = 4,
    Length = 64,
    SetName = false,
    Name=""
    },
  pakettiTrackInitDialog = {
    VolumeColumnVisible = false,
    PanningColumnVisible = false,
    DelayColumnVisible = false,
    SampleFXColumnVisible = false,
    NoteColumns = 1,
    EffectColumns = 1,
    SendEffectColumns = 1,
    SetName = false,
    Name="Track #"
    },
    pakettiTitler = {
    textfile_path = "External/wordlist.txt",
    notes_file_path = "External/notes.txt",
    trackTitlerDateFormat = "YYYY_MM_DD",
    },
    pakettiMidiPopulator = {
    volumeColumn = false,
    panningColumn = false,
    delayColumn = false,
    sampleEffectsColumn = false,
    noteColumns = 1.0,
    effectColumns = 1.0,
    collapsed = false,
    incomingAudio = false,
    populateSends = true,
    sendDeviceType = 1  -- 1 = Send, 2 = Multiband Send
    },    
  PakettiPluginLoaders = renoise.Document.DocumentList(),
  PakettiDeviceLoaders = renoise.Document.DocumentList(), 
    PakettiDynamicViews = renoise.Document.DocumentList(),
  PakettiParameterEditorConfigs = renoise.Document.DocumentList(),
  UserDevices = {
      Path = renoise.Document.ObservableString(""),
    Slot01 = renoise.Document.ObservableString(""),
    Slot02 = renoise.Document.ObservableString(""),
    Slot03 = renoise.Document.ObservableString(""),
    Slot04 = renoise.Document.ObservableString(""),
    Slot05 = renoise.Document.ObservableString(""),
    Slot06 = renoise.Document.ObservableString(""),
    Slot07 = renoise.Document.ObservableString(""),
    Slot08 = renoise.Document.ObservableString(""),
    Slot09 = renoise.Document.ObservableString(""),
    Slot10 = renoise.Document.ObservableString("")  
    },
  UserInstruments = {
    Path = renoise.Document.ObservableString(""),
    Slot01 = renoise.Document.ObservableString(""),
    Slot02 = renoise.Document.ObservableString(""),
    Slot03 = renoise.Document.ObservableString(""),
    Slot04 = renoise.Document.ObservableString(""),
    Slot05 = renoise.Document.ObservableString(""),
    Slot06 = renoise.Document.ObservableString(""),
    Slot07 = renoise.Document.ObservableString(""),
    Slot08 = renoise.Document.ObservableString(""),
    Slot09 = renoise.Document.ObservableString(""),
    Slot10 = renoise.Document.ObservableString("")    
  },
  -- PakettiXMLizer Custom LFO Envelope Storage (16 slots)
  PakettiXMLizer = {
    pakettiCustomLFOXMLInject1 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject2 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject3 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject4 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject5 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject6 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject7 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject8 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject9 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject10 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject11 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject12 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject13 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject14 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject15 = renoise.Document.ObservableString(""),
    pakettiCustomLFOXMLInject16 = renoise.Document.ObservableString("")
  },
  -- Add pattern sequencer preferences section
  pakettiPatternSequencer = {
    clone_prefix = renoise.Document.ObservableString(""),
    clone_suffix = renoise.Document.ObservableString(" (Clone)"),
    use_numbering = renoise.Document.ObservableBoolean(true),
    numbering_format = renoise.Document.ObservableString("%d"),
    numbering_start = renoise.Document.ObservableNumber(2),
    select_after_clone = renoise.Document.ObservableBoolean(true),
    naming_behavior = renoise.Document.ObservableNumber(1)  -- 1=Use Settings, 2=Clear Name, 3=Keep Original
  },
  -- Wonkify preferences section
  pakettiWonkify = {
    -- Random Seed
    RandomSeedEnabled = true,
    RandomSeed = 12345,
    -- Multi-pattern generation
    PatternCount = 1,
    -- Global Intensity (0-100, scales all enabled effects)
    GlobalIntensity = 100,
    -- Operation Mode: 1 = Entire Pattern, 2 = Selection Only, 3 = From Cursor Down
    OperationMode = 1,
    -- Track Mode: 1 = All Tracks, 2 = Selected Track Only, 3 = All Except Selected
    TrackMode = 1,
    -- Output Mode: 1 = Pattern, 2 = Phrase, 3 = Both
    OutputMode = 1,
    PhraseStartIndex = 1,
    -- Swing/Groove Templates
    SwingEnabled = false,
    SwingTemplate = 1,  -- 1=MPC, 2=Drunken, 3=Push, 4=Pull, 5=Shuffle, 6=Human Drummer, 7=Custom
    SwingAmount = 50,
    -- Rhythm Drift - Delay Ticks (micro-timing within row)
    DelayDriftEnabled = false,
    DelayDriftPercentage = 30,
    DelayDriftMax = 32,
    -- Rhythm Drift - Row Position (move to different lines)
    RowDriftEnabled = false,
    RowDriftPercentage = 20,
    RowDriftMax = 2,
    -- Pitch Drift (semitone shift)
    PitchDriftEnabled = false,
    PitchDriftPercentage = 15,
    PitchDriftMax = 2,
    PitchDriftTracks = "",
    -- Scale-Aware Pitch Drift
    PitchDriftScaleAware = false,
    PitchDriftKey = "C",
    PitchDriftMode = "ionian",
    PitchDriftDetectFromPattern = false,
    -- Velocity Variation (percentage change from original)
    VelocityEnabled = false,
    VelocityPercentage = 40,
    VelocityVariation = 20,
    -- Note Density Variation
    DensityEnabled = false,
    DensityAddPercentage = 10,
    DensityRemovePercentage = 10,
    -- Ghost Notes (Rolls)
    GhostEnabled = false,
    GhostPercentage = 15,
    GhostCount = 2,
    GhostDirection = 1,
    GhostVolumeStart = 20,
    GhostVolumeEnd = 60,
    -- Retrig
    RetrigEnabled = false,
    RetrigPercentage = 10,
    RetrigMin = 1,
    RetrigMax = 8,
    RetrigColumn = 1,
    -- Random Effect Commands
    EffectsEnabled = false,
    EffectsPercentage = 15,
    EffectsColumn = 1,  -- 1 = Effect Column, 2 = Sample FX Column
    Effect_0Y_Enabled = true,
    Effect_0Y_Min = 20,
    Effect_0Y_Max = 80,
    Effect_0V_Enabled = false,
    Effect_0V_SpeedMin = 2,
    Effect_0V_SpeedMax = 8,
    Effect_0V_DepthMin = 2,
    Effect_0V_DepthMax = 6,
    Effect_0T_Enabled = false,
    Effect_0T_SpeedMin = 2,
    Effect_0T_SpeedMax = 8,
    Effect_0T_DepthMin = 2,
    Effect_0T_DepthMax = 6,
    Effect_0A_Enabled = false,
    Effect_0A_Semitones1Min = 3,
    Effect_0A_Semitones1Max = 5,
    Effect_0A_Semitones2Min = 7,
    Effect_0A_Semitones2Max = 12,
    Effect_0G_Enabled = false,
    Effect_0G_Min = 1,
    Effect_0G_Max = 16,
    Effect_0Q_Enabled = false,
    Effect_0Q_Min = 1,
    Effect_0Q_Max = 8,
    Effect_0S_Enabled = false,
    Effect_0S_Min = 0,
    Effect_0S_Max = 255,
    -- Automation Wonkification
    AutomationEnabled = false,
    AutomationPercentage = 30,
    AutomationValueVariation = 15,
    AutomationTimeVariation = 2,
    -- Current Preset (0 = custom)
    CurrentPreset = 0
  },
  -- Menu Configuration Settings
  pakettiMenuConfig = {
    InstrumentBox = true,
    SampleEditor = true,
    SampleNavigator = true,
    SampleKeyzone = true,
    Mixer = true,
    PatternEditor = true,
    MainMenuTools = true,
    MainMenuEdit = true,
    MainMenuOptions = true,
    MainMenuSong = true,
    MainMenuHelp = true,
    MainMenuView = true,
    MainMenuFile = true,
    PatternMatrix = true,
    PatternSequencer = true,
    PhraseEditor = true,
    PakettiGadgets = true,
    eSpeak = true,
    TrackDSPChain = true,
    TrackDSPDevice = true,
    DSPDeviceAutomation = true,
    Automation = true,
    TrackAutomationList = true,
    DiskBrowserFiles = true,
    SampleEditorRuler = true,
    SampleFXMixer = true,
    SampleModulationMatrix = true,
    PhraseMappings = true,
    PhraseGrid = true,
    -- Master toggles (require Renoise restart to take effect)
    MasterMenusEnabled = true,
    MasterKeybindingsEnabled = true,
    MasterMidiMappingsEnabled = true
  },
  -- Groovebox 8120: show/hide additional options foldout by default
  PakettiGroovebox8120AdditionalOptions = false,
  -- Groovebox 8120 playhead highlight color (1=None, 2=Bright Orange, 3=Deeper Purple, 4=Black, 5=White, 6=Dark Grey)
  PakettiGrooveboxPlayheadColor = 3,
  -- Paketti Gater panning intensity (0-100%, controls how extreme left/right panning is)
  PakettiGaterPanningIntensity = 100,
  -- Groovebox 8120 main preferences
  PakettiGroovebox8120 = {
    Collapse = false,
    AppendTracksAndInstruments = true,
  },
  -- Groovebox 8120 per-instrument Beatsync mode defaults (1=Repitch, 2=Percussion, 3=Texture)
  PakettiGroovebox8120Beatsync = {
    Mode01 = 1,
    Mode02 = 1,
    Mode03 = 1,
    Mode04 = 1,
    Mode05 = 1,
    Mode06 = 1,
    Mode07 = 1,
    Mode08 = 1,
    Nna01 = 1,
    Nna02 = 1,
    Nna03 = 1,
    Nna04 = 1,
    Nna05 = 1,
    Nna06 = 1,
    Nna07 = 1,
    Nna08 = 1,
  },
  -- 1 = File, 2 = Paketti (File:Paketti), 3 = Both
  pakettiFileMenuLocationMode = 3,
  SononymphAutostart = false,
  SononymphAutotransfercreatenew = false,
  SononymphAutotransfercreateslot = false,
  -- Persisted "headless" auto-arm: when true, live transfer is armed automatically
  -- as the Sononymph app starts (song load / tool reload), so selecting in Sononym
  -- pulls into Renoise without opening the dialog. Guarded to NON-OVERWRITE modes only:
  -- it only auto-arms when New Instrument or New Sample Slot is on, so it can never
  -- silently overwrite the selected sample. See Sononymph/App.lua constructor.
  SononymphLiveTransferAutostart = false,
  SononymphPollingInterval = 1,
  SononymphPathToExe = "",
  SononymphPathToConfig = "",
  SononymphShowTransferWarning = true,
  SononymphShowSearchWarning = true,
  SononymphShowPrefs = true,
  -- Dialog of Dialogs Settings
  pakettiDialogOfDialogsColumnsPerRow = 6,
  -- Slice Step Sequencer Settings
  pakettiSliceStepSeqShowVelocity = false,
  -- Paketti Execute Settings
  pakettiExecute = PakettiCreateExecutePreferences(),
  -- Parameter Editor Settings
  pakettiParameterEditor = {
    PreviousNext = true,
    AB = true,
    AutomationPlaymode = true,
    RandomizeStrength = true,
    HalfSize = false,
    HalfSizeFont = false,
    AutoOpen = false,
    CustomOrderingMode = false
  },
  -- Create New Send Settings
  pakettiCreateNewSends = {
    Collapsed = false,
    SendNamingPerTrack = true  -- true = per-track naming (S01-S04 per track), false = global naming (S01, S02, S03...)
  },
  -- PlayerPro Waveform Viewer Settings
  pakettiPlayerProWaveformViewer = {
    OnlySelectedTrack = false,
    SampleName = false,
    InstrumentName = false,
    NoteName = false,
    Zoom = 1,  -- 1x, 2x, 3x
    Direction = 1,  -- 1=horizontal, 2=vertical
    HorizontalPlayhead = true,  -- Show/hide horizontal playhead (yellow line)
    VerticalPlayhead = true     -- Show/hide vertical playhead (yellow line)
  },
  -- Mixer Parameter Exposer Settings
  pakettiMixerParameterExposer = {
    MaxRowsPerColumn = 25  -- Max parameters per column before splitting (10-50)
  },
  -- MIDI Import Settings
  pakettiMidiImportLPB = 8,
  pakettiMidiImportUseDelay = true,
  -- Transient Navigation: unified Next/Previous behaviour. false = place a point cursor, true = select the chunk up to the next transient.
  pakettiTransientNavSelectMode = false,
  -- FEATURE-CARD >> features/transient-integration.feature
  pakettiTransientNavDetector = 1, -- 1 adaptive Schmitt, 2 level rise / treble
  pakettiTransientNavSensitivity = 60,
  pakettiTransientNavThreshold = 40,
  pakettiTransientNavGapMs = 50,
  pakettiTransientNavSnapMode = 1, -- 1 onset, 2 peak (level-rise detector)
  pakettiTransientNavZeroCross = true,
  -- Automate Last Touched Parameter Settings
  pakettiAutomateLastTouched = {
    AutoOpenExternalEditor = true, -- Auto-open VST/AU external editor when watching starts
    ContinuousRecording = false,  -- Real-time automation writing (stay watching after first touch)
    WatchingMode = 1,             -- 1=Shortcut First (lowest perf), 2=Track Watching (medium), 3=Always Watching (highest), 4=Timer Mode
    DeviceScope = 1,              -- 1=Selected Device (lowest perf), 2=All Track Devices (medium), 3=All Song Devices (highest)
    TimerDuration = 3             -- Timer duration in seconds for Timer Mode (1-10 seconds)
  },
  -- Plugin Slots: 5 configurable instrument-plugin show/hide slots (like XO but user-defined)
  PluginSlots = {
    Slot01     = renoise.Document.ObservableString(""),  -- plugin path for loading
    Slot01Name = renoise.Document.ObservableString(""),  -- display name for matching (e.g. "AU: XLN Audio: XO")
    Slot02     = renoise.Document.ObservableString(""),
    Slot02Name = renoise.Document.ObservableString(""),
    Slot03     = renoise.Document.ObservableString(""),
    Slot03Name = renoise.Document.ObservableString(""),
    Slot04     = renoise.Document.ObservableString(""),
    Slot04Name = renoise.Document.ObservableString(""),
    Slot05     = renoise.Document.ObservableString(""),
    Slot05Name = renoise.Document.ObservableString(""),
  },
}

renoise.tool().preferences = preferences

-- Accessing Segments
eSpeak = renoise.tool().preferences.pakettieSpeak
pakettiThemeSelector = renoise.tool().preferences.pakettiThemeSelector
WipeSlices = renoise.tool().preferences.WipeSlices
AppSelection = renoise.tool().preferences.AppSelection
RandomizeSettings = renoise.tool().preferences.RandomizeSettings
PakettiYTDLP = renoise.tool().preferences.PakettiYTDLP
DynamicViewPrefs = renoise.tool().preferences.PakettiDynamicViews

-- Safety check: ensure AppSelection is properly initialized
if not AppSelection then
  print("WARNING: AppSelection preferences not loaded properly, initializing defaults")
  AppSelection = {
    AppSelection1 = { value = "" },
    AppSelection2 = { value = "" },
    AppSelection3 = { value = "" },
    AppSelection4 = { value = "" },
    AppSelection5 = { value = "" },
    AppSelection6 = { value = "" },
    FilterMode1 = { value = false },
    FilterMode2 = { value = false },
    FilterMode3 = { value = false },
    FilterMode4 = { value = false },
    FilterMode5 = { value = false },
    FilterMode6 = { value = false },
    FilterArgs1 = { value = "" },
    FilterArgs2 = { value = "" },
    FilterArgs3 = { value = "" },
    FilterArgs4 = { value = "" },
    FilterArgs5 = { value = "" },
    FilterArgs6 = { value = "" },
    FilterUseStdin1 = { value = false },
    FilterUseStdin2 = { value = false },
    FilterUseStdin3 = { value = false },
    FilterUseStdin4 = { value = false },
    FilterUseStdin5 = { value = false },
    FilterUseStdin6 = { value = false },
    FilterUseStdout1 = { value = false },
    FilterUseStdout2 = { value = false },
    FilterUseStdout3 = { value = false },
    FilterUseStdout4 = { value = false },
    FilterUseStdout5 = { value = false },
    FilterUseStdout6 = { value = false },
    FilterOutputMode = { value = "New Instrument" },
    SmartFoldersApp1 = { value = "" },
    SmartFoldersApp2 = { value = "" },
    SmartFoldersApp3 = { value = "" }
  }
end

-- Add pattern sequencer preferences accessor
PatternSequencer = renoise.tool().preferences.pakettiPatternSequencer
-- Add execute preferences accessor
PakettiExecute = renoise.tool().preferences.pakettiExecute
-- Add parameter editor preferences accessor
PakettiParameterEditor = renoise.tool().preferences.pakettiParameterEditor
-- Add Create New Sends preferences accessor
PakettiCreateNewSends = renoise.tool().preferences.pakettiCreateNewSends
-- Add PlayerPro Waveform Viewer preferences accessor
PakettiPlayerProWaveformViewer = renoise.tool().preferences.pakettiPlayerProWaveformViewer
-- Add Mixer Parameter Exposer preferences accessor
PakettiMixerParameterExposer = renoise.tool().preferences.pakettiMixerParameterExposer
-- Add Automate Last Touched preferences accessor
PakettiAutomateLastTouched = renoise.tool().preferences.pakettiAutomateLastTouched
-- Add Plugin Slots preferences accessor
PakettiPluginSlots = renoise.tool().preferences.PluginSlots

      -- Define available keys for dialog closing
      local dialog_close_keys = {"tab", "esc", "space", "return", "q", "donteverclose"}



-- Function to initialize the filter index
local function initialize_filter_index()
  if preferences.pakettiLoaderFilterType.value ~= nil then
    cached_filter_index = get_filter_type_index(preferences.pakettiLoaderFilterType.value)
  else
    preferences.pakettiLoaderFilterType.value = "LP Moog"
    cached_filter_index = get_filter_type_index("LP Moog")
  end
end

initialize_filter_index()

local function pakettiGetXRNIDefaultPresetFiles()
    local presetsFolder = renoise.tool().bundle_path .. "Presets" .. separator
    local files = {}
    
    -- Try to get files from the presets folder
    local success, result = pcall(os.filenames, presetsFolder, "*.xrni")
    if success and result then
        files = result
    end
    
    if #files == 0 then
        renoise.app():show_status("No .xrni preset files found in: " .. presetsFolder)
        return { "<No Preset Selected>" }
    end
    
    -- Process filenames to remove path and use correct separator
    for i, file in ipairs(files) do
        -- Extract just the filename from the full path
        files[i] = file:match("[^"..separator.."]+$")
    end
    
    -- Sort the files alphabetically for better user experience
    table.sort(files, function(a, b) return a:lower() < b:lower() end)
    
    -- Insert a default option at the beginning
    table.insert(files, 1, "<No Preset Selected>")
    
    return files
end

-- Function to get available .xrnt device chain files
function pakettiGetXRNTDeviceChainFiles()
    local deviceChainsFolder = renoise.tool().bundle_path .. "DeviceChains" .. separator
    local raw_files = {}

    -- Try to get files from the DeviceChains folder
    local success, result = pcall(os.filenames, deviceChainsFolder, "*.xrnt")
    if success and result then
        raw_files = result
    end

    -- Process filenames: extract basename and filter out v2-only chains on old API
    local files = {}
    for _, file in ipairs(raw_files) do
        local basename = file:match("[^"..separator.."]+$")
        if PAKETTI_API >= 6.1 or not PAKETTI_V2_ONLY_DEVICE_CHAINS[basename] then
            table.insert(files, basename)
        end
    end

    -- Sort the files alphabetically for better user experience
    table.sort(files, function(a, b) return a:lower() < b:lower() end)

    -- Always add <None> as the first option
    table.insert(files, 1, "<None>")

    return files
end

-- Function to create horizontal rule

-- Function to create vertical space
function vertical_space(height) return vb:row{height = height} end

-- Functions to update preferences
function update_interpolation_mode(value) preferences.pakettiLoaderInterpolation.value = value end
function update_autofade_mode(value) preferences.pakettiLoaderAutofade.value = value end
function update_oversampling_mode(value) preferences.pakettiLoaderOverSampling.value=value end

function update_loop_mode(loop_mode_pref, value)
  loop_mode_pref.value = value
  preferences.pakettiLoaderLoopMode.value = value
end

function create_loop_mode_switch(preference)
  return vb:popup{
    items = {"Off", "Forward", "Backward", "PingPong"},
    value = preference.value,
    width=100,
    notifier=function(value)
      update_loop_mode(preference, value)
    end
  }
end

local function update_strip_silence_preview(threshold)
  local song=renoise.song()
  if not song.selected_sample then return end
  
  local sample_buffer = song.selected_sample.sample_buffer
  if not sample_buffer or not sample_buffer.has_sample_data then return end
  
  renoise.app().window.active_middle_frame=renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_EDITOR  
  
  -- If threshold is 0, clear selection and return
  if threshold == 0 then
    sample_buffer.selection_start = 1
    sample_buffer.selection_end = 1
    return
  end
  
  -- Calculate silence regions
  local channels = sample_buffer.number_of_channels
  local frames = sample_buffer.number_of_frames
  local selection_ranges = {}
  local in_silence = false
  local silence_start = 0
  
  for frame = 1, frames do
      local is_silent = true
      for channel = 1, channels do
          if math.abs(sample_buffer:sample_data(channel, frame)) > threshold then
              is_silent = false
              break
          end
      end
      
      if is_silent and not in_silence then
          in_silence = true
          silence_start = frame
      elseif not is_silent and in_silence then
          in_silence = false
          table.insert(selection_ranges, {silence_start, frame - 1})
      end
  end
  
  -- If we ended in silence, add final range
  if in_silence then
      table.insert(selection_ranges, {silence_start, frames})
  end
  
  -- Update sample editor selection to show silence regions
  if #selection_ranges > 0 then
      sample_buffer.selection_start = selection_ranges[1][1]
      sample_buffer.selection_end = selection_ranges[1][2]
  end
end

local function update_move_silence_preview(threshold)
  local song=renoise.song()
  if not song.selected_sample then return end
  
  local sample_buffer = song.selected_sample.sample_buffer
  if not sample_buffer or not sample_buffer.has_sample_data then return end
  
  renoise.app().window.active_middle_frame=renoise.ApplicationWindow.MIDDLE_FRAME_INSTRUMENT_SAMPLE_EDITOR  

  -- If threshold is 0, clear selection and return
  if threshold == 0 then
    sample_buffer.selection_start = 1
    sample_buffer.selection_end = 1
    return
  end
  
  -- Find first non-silent frame
  local channels = sample_buffer.number_of_channels
  local frames = sample_buffer.number_of_frames
  local first_sound = 1
  
  for frame = 1, frames do
      local is_silent = true
      for channel = 1, channels do
          if math.abs(sample_buffer:sample_data(channel, frame)) > threshold then
              is_silent = false
              break
          end
      end
      
      if not is_silent then
          first_sound = frame
          break
      end
  end
  
  -- Update sample editor selection to show beginning silence
  if first_sound > 1 then
      sample_buffer.selection_start = 1
      sample_buffer.selection_end = first_sound - 1
  else
      -- No silence at beginning, clear selection
      sample_buffer.selection_start = 1
      sample_buffer.selection_end = 1
  end
end

-- Initialize filter index
if preferences.pakettiLoaderFilterType.value ~= nil then
  initial_value = get_filter_type_index(preferences.pakettiLoaderFilterType.value)
else
  preferences.pakettiLoaderFilterType.value ="LP Moog"
  initial_value = get_filter_type_index("LP Moog")
end

local dialog_content = nil

function pakettiPreferences()
  print("[Paketti Preferences] Opening Paketti Preferences dialog")
  print("[Paketti Preferences] Current pakettiDefaultXRNI.value: " .. tostring(preferences.pakettiDefaultXRNI.value))
  print("[Paketti Preferences] Current pakettiDefaultDrumkitXRNI.value: " .. tostring(preferences.pakettiDefaultDrumkitXRNI.value))
  -- Initialize MIDI mapping path preference if it doesn't exist

  -- Initialize unison detune preferences if nil
  if preferences.pakettiUnisonDetune.value == nil then
    preferences.pakettiUnisonDetune.value = 25
  end
  -- Clamp unison detune to new maximum of 96
  if preferences.pakettiUnisonDetune.value > 96 then
    preferences.pakettiUnisonDetune.value = 96
  end
  if preferences.pakettiUnisonDetuneFluctuation.value == nil then
    preferences.pakettiUnisonDetuneFluctuation.value = true
  end
  if preferences.pakettiUnisonDetuneHardSync.value == nil then
    preferences.pakettiUnisonDetuneHardSync.value = false
  end
  if preferences.pakettiUnisonDuplicateInstrument.value == nil then
    preferences.pakettiUnisonDuplicateInstrument.value = true
  end
  if preferences.pakettiEditStepNoteOffMode == nil or preferences.pakettiEditStepNoteOffMode.value == nil then
    preferences.pakettiEditStepNoteOffMode.value = 1
  end
  if preferences.pakettiEditStepNoteOffLastActiveMode == nil or preferences.pakettiEditStepNoteOffLastActiveMode.value == nil then
    preferences.pakettiEditStepNoteOffLastActiveMode.value = 4
  end

  local pakettiDeviceChainPathDisplayId = "pakettiDeviceChainPathDisplay_" .. tostring(math.random(2, 30000))
  local pakettiIRPathDisplayId = "pakettiIRPathDisplay_" .. tostring(math.random(2, 30000))
  local pakettiMidiMappingPathDisplayId = "pakettiMidiMappingPathDisplay_" .. tostring(math.random(2, 30000))

   local coarse_value_label = vb:text{width=60,
     text = string.format("%05d", preferences.pakettiRotateSampleBufferCoarse.value)
   }
   
   local fine_value_label = vb:text{width=60,
     text = string.format("%05d", preferences.pakettiRotateSampleBufferFine.value)
   }

  local unison_detune_value_label = vb:text{
    width=50,
    text = tostring(preferences.pakettiUnisonDetune.value)
  }

  local max_frame_size_value_label = vb:text{
    width=150,
    text = string.format("%.0f MB (%d frames)", preferences.pakettiMaxFrameSize.value / 1000000, preferences.pakettiMaxFrameSize.value)
  }

  local netdrive_poll_values = {0.5, 1, 5, 10}
  local netdrive_poll_items = {"0.5 sec", "1 sec", "5 sec", "10 sec"}
  local function netdrive_poll_index()
    local current = tonumber(preferences.pakettiNetDriveWatcherPollSeconds.value) or 1
    local best_index = 2
    local best_delta = math.abs(current - netdrive_poll_values[best_index])
    for index, value in ipairs(netdrive_poll_values) do
      local delta = math.abs(current - value)
      if delta < best_delta then
        best_index = index
        best_delta = delta
      end
    end
    return best_index
  end


    local blend_value_label = vb:text{width=30,
      text = tostring(math.floor(preferences.pakettiBlendValue.value))
    }

    local threshold_label = vb:text{width=60,
      text = string.format("%07.3f%%", preferences.PakettiStripSilenceThreshold.value * 100)}

    local begthreshold_label = vb:text{width=60,
        text = string.format("%07.3f%%", preferences.PakettiMoveSilenceThreshold.value * 100)}

    if dialog and dialog.visible then
        dialog_content=nil
        dialog:close()
        return
    end

        local presetFiles = pakettiGetXRNIDefaultPresetFiles()
    
    -- Get the initial value (index) for the popup
    local pakettiDefaultXRNIDisplayId = "pakettiDefaultXRNIDisplay_" .. tostring(math.random(2,30000))
    local pakettiDefaultDrumkitXRNIDisplayId = "pakettiDefaultDrumkitXRNIDisplay_" .. tostring(math.random(2,30000))

  -- Get device chain files and find current selection
  local deviceChainFiles = pakettiGetXRNTDeviceChainFiles()
  local currentDeviceChainIndex = 1
  
  -- Find the index of currently selected device chain
  if preferences.pakettiPresetPlusPlusDeviceChain.value == "" then
    -- Empty preference means <None> was selected, which is always index 1
    currentDeviceChainIndex = 1
  else
    local currentFileName = preferences.pakettiPresetPlusPlusDeviceChain.value:match("[^/\\]+$")
    if currentFileName then
      for i, file in ipairs(deviceChainFiles) do
        if file == currentFileName then
          currentDeviceChainIndex = i
          break
        end
      end
    end
  end

  local dialog_content = vb:column{
      horizontal_rule(vb),
      vb:row{ -- this is where the row structure starts.
        vb:column{ -- first column.
          width=column1_width,style="group",margin=5,
          vb:column{
            style="group",width="100%",--margin=10,
            vb:text{style="strong",font="bold",text="Miscellaneous Settings"},
            --[[vb:row{
              vb:text{text="Upper Frame",width=150,tooltip="Whether F2,F3,F4,F11 change the Upper Frame Scope state or not"},
              vb:switch{items={"Off","Scopes","Spectrum"},value=preferences.upperFramePreference.value+1,width=200,
                tooltip="Whether F2,F3,F4,F11 change the Upper Frame Scope state or not",
                notifier=function(value) preferences.upperFramePreference.value=value-1 end}
            },
            ]]--
            
            vb:row{
              vb:text{text="Global Groove on Startup",width=150,tooltip="This enables Global Groove at the start of a new song or opening of Renoise"},
              vb:checkbox{
                value=preferences.pakettiEnableGlobalGrooveOnStartup.value,
                tooltip="This enables Global Groove at the start of a new song or opening of Renoise",
                notifier=function(value) preferences.pakettiEnableGlobalGrooveOnStartup.value=value end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="New Song BPM Randomizer",width=200,tooltip="Randomly set BPM (bell curve, using Random BPM Min/Max range) for new songs (not loaded from file)"},
              vb:checkbox{
                value=preferences.pakettiRandomizeBPMOnNewSong.value,
                tooltip="Randomly set BPM (bell curve, using Random BPM Min/Max range) for new songs (not loaded from file)",
                notifier=function(value) preferences.pakettiRandomizeBPMOnNewSong.value=value end
              }
            },
            vb:row{
              vb:text{text="Keep Sequence Sorted",width=150,tooltip="Control sequencer.keep_sequence_sorted on startup. True = patterns stay sorted, False = patterns can be reordered freely"},
              vb:popup{items={"Do Nothing","False","True"},tooltip="Control sequencer.keep_sequence_sorted on startup. True = patterns stay sorted, False = patterns can be reordered freely",value=preferences.pakettiKeepSequenceSorted.value+1,width=100,
                notifier=function(value)
                  preferences.pakettiKeepSequenceSorted.value=(value-1)
                  -- Apply the setting immediately
                  if renoise.song() then
                    if preferences.pakettiKeepSequenceSorted.value == 1 then
                      renoise.song().sequencer.keep_sequence_sorted = false
                    elseif preferences.pakettiKeepSequenceSorted.value == 2 then
                      renoise.song().sequencer.keep_sequence_sorted = true
                    end
                    -- Mode 0 (Do Nothing) - no immediate action taken
                  end
                  local mode_names = {"Do Nothing", "False", "True"}
                  renoise.app():show_status("Keep Sequence Sorted: " .. mode_names[value])
                end}
            },
            vb:row{
              vb:text{text="Follow Page Pattern",width=150,tooltip="When playing, switch selected sequence to the currently playing pattern without following rows"},
              vb:switch{
                items={"Off","On"},
                value=preferences.pakettiFollowPagePattern.value and 2 or 1,
                width=100,
                tooltip="When playing, switch selected sequence to the currently playing pattern without following rows",
                notifier=function(value)
                  local enabled = (value == 2)
                  preferences.pakettiFollowPagePattern.value = enabled
                  preferences:save_as("preferences.xml")
                  if type(PakettiFollowPagePatternSetEnabled) == "function" then
                    PakettiFollowPagePatternSetEnabled(enabled)
                  end
                end
              }
            },
            vb:row{
              vb:text{text="0G01 Loader",width=150,tooltip="Upon loading a Sample, inserts a C-4 and -G01 to New Track, Sample plays until end of length and triggers again."},
              vb:checkbox{
                value=preferences._0G01_Loader.value,
                tooltip="Upon loading a Sample, inserts a C-4 and -G01 to New Track, Sample plays until end of length and triggers again.",
                notifier=function(value)
                  preferences._0G01_Loader.value=value
                  manage_sample_count_observer(value)
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Random BPM",width=200,tooltip="Write BPM/LPB to Master when using random BPM functions (range set by Min/Max below)"},
              vb:checkbox{
                value=preferences.RandomBPM.value,
                tooltip="Write BPM/LPB to Master when using random BPM functions (range set by Min/Max below)",
                notifier=function(value) preferences.RandomBPM.value=value end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Min",tooltip="Minimum BPM for random BPM functions (32-999)"},
              vb:valuebox{
                min=32,max=999,
                value=preferences.RandomBPMMin.value,
                tooltip="Minimum BPM for random BPM functions",
                notifier=function(value)
                  if value > preferences.RandomBPMMax.value then
                    value = preferences.RandomBPMMax.value
                  end
                  preferences.RandomBPMMin.value=value
                end
              },
              vb:text{text="Max",tooltip="Maximum BPM for random BPM functions (32-999)"},
              vb:valuebox{
                min=32,max=999,
                value=preferences.RandomBPMMax.value,
                tooltip="Maximum BPM for random BPM functions",
                notifier=function(value)
                  if value < preferences.RandomBPMMin.value then
                    value = preferences.RandomBPMMin.value
                  end
                  preferences.RandomBPMMax.value=value
                end
              },
            },
            vb:row{
              vb:text{text="Sync Folder Poll",width=150,tooltip="How often Automatically Sync Folder to Samples checks the watched folder."},
              vb:popup{
                items=netdrive_poll_items,
                value=netdrive_poll_index(),
                width=100,
                tooltip="How often Automatically Sync Folder to Samples checks the watched folder.",
                notifier=function(value)
                  preferences.pakettiNetDriveWatcherPollSeconds.value = netdrive_poll_values[value]
                  preferences:save_as("preferences.xml")
                  if type(PakettiNetDriveWatcherRefreshTimer) == "function" then
                    PakettiNetDriveWatcherRefreshTimer()
                  end
                  renoise.app():show_status("Sync Folder poll interval: " .. netdrive_poll_items[value])
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Newest files are checked first",width=250,tooltip="The watcher prioritizes the newest-looking filenames before its slow background sweep of old files."}
            },
            
              vb:row{
                vb:text{text="Always Open Track DSPs",width=150,tooltip="Automatically open external editors for all Track DSP devices when switching tracks"},
                vb:checkbox{
                  value=preferences.pakettiAlwaysOpenDSPsOnTrack.value,
                  tooltip="Automatically open external editors for all Track DSP devices when switching tracks",
                  notifier=function(value) 
                    -- The setter writes and saves the preference itself, so
                    -- don't pre-write it here (that made the save a no-op).
                    -- Guarded because ViewBuilder fires notifiers during build.
                    if PakettiAutomaticallyOpenTrackDeviceEditorsEnabled ~= value then
                      PakettiSetAutomaticallyOpenTrackDeviceEditors(value)
                    end
                  end
                },
                vb:space{width=checkbox_spacing},
                vb:text{text="Always Open Sample FX Chain Devices",width=200,tooltip="Automatically open external editors for all Sample FX Chain devices when switching samples"},
                vb:checkbox{
                  value=preferences.pakettiAlwaysOpenSampleFXChainDevices.value,
                  tooltip="Automatically open external editors for all Sample FX Chain devices when switching samples",
                  notifier=function(value) 
                    preferences.pakettiAlwaysOpenSampleFXChainDevices.value = value
                    preferences:save_as("preferences.xml")
                    -- The preference IS the state here, so apply it directly instead of toggling
                    PakettiInitializeSampleFXChainAutoOpen()
                  end
                }
              },
              vb:row{
                vb:text{text="Selected Sample Beatsync",width=150},

                vb:checkbox{
                  value=preferences.SelectedSampleBeatsyncLines.value,
                  notifier=function(value) preferences.SelectedSampleBeatsyncLines.value=value end
                },
                vb:space{width=checkbox_spacing},  

                vb:text{text="Replace Current Instrument",width=200,tooltip="Pakettification replaces current instrument instead of creating new one"},
                vb:checkbox{
                  value=preferences.pakettifyReplaceInstrument.value,
                  tooltip="Pakettification replaces current instrument instead of creating new one",
                  notifier=function(value) preferences.pakettifyReplaceInstrument.value=value end
                }
              },
              vb:row{
                vb:text{text="Instrument Properties",width=150,tooltip="Control Instrument Properties panel visibility on startup and when changed",},
                vb:popup{items={"Do Nothing","Hide","Show"},tooltip="Control Instrument Properties panel visibility on startup and when changed",value=preferences.pakettiInstrumentProperties.value+1,width=100,
                  notifier=function(value) 
                    preferences.pakettiInstrumentProperties.value=(value-1)
                    -- Update the instrument properties visibility immediately
                    if PAKETTI_API >= 6.2 then
                      if preferences.pakettiInstrumentProperties.value == 1 then
                        renoise.app().window.instrument_properties_is_visible = false
                      elseif preferences.pakettiInstrumentProperties.value == 2 then
                        renoise.app().window.instrument_properties_is_visible = true
                      end
                      -- Mode 0 (Do Nothing) - no immediate action taken
                    end
                    local mode_names = {"Do Nothing", "Hide", "Show"}
                    renoise.app():show_status("Instrument Properties Control: " .. mode_names[value])
                  end}},

            -- Only show Disk Browser control for API version 6.2 and above
            PAKETTI_API >= 6.2 and
              vb:row{
                vb:text{text="Disk Browser Control",width=150,tooltip="Automatically control Disk Browser visibility when songs are loaded"},
                vb:popup{items={"Do Nothing","Hide on Song Load","Show on Song Load"},value=preferences.paketti_auto_disk_browser_mode.value+1,width=100,tooltip="Automatically control Disk Browser visibility when songs are loaded",
                  notifier=function(value) 
                    preferences.paketti_auto_disk_browser_mode.value=(value-1)
                    local mode_names = {"Do Nothing", "Hide on Song Load", "Show on Song Load"}
                    renoise.app():show_status("Disk Browser Control: " .. mode_names[value])
                  end}}

             or vb:space{height=1},
              vb:row{
              vb:text{text="Switcharoo Auto-Grab",width=150,tooltip="Automatically grab chords from pattern when opening Paketti Switcharoo dialog"},
              vb:checkbox{
                value=preferences.pakettiSwitcharooAutoGrab.value,
                tooltip="Automatically grab chords from pattern when opening Paketti Switcharoo dialog",
                notifier=function(value) preferences.pakettiSwitcharooAutoGrab.value=value end
              }
            },
              vb:row{
              vb:text{text="Slice StepSeq Velocity",width=150,font="bold",style="strong",tooltip="Opens the Slice Step Sequencer dialog with Velocity add-on dialog opened by default"},
              vb:checkbox{value=preferences.pakettiSliceStepSeqShowVelocity.value,tooltip="Opens the Slice Step Sequencer dialog with Velocity add-on dialog opened by default",
                notifier=function(value) preferences.pakettiSliceStepSeqShowVelocity.value=value end}},
              vb:row{
              vb:text{text="Paketti Advanced WAV Loading",width=150,font="bold",style="strong",tooltip="Intercept WAV/AIFF/AIF/FLAC/MP3 drags and Disk Browser loads: one pakettified instrument per file, with .wav cue headers imported as slices. Off = normal Renoise loading."},
              vb:checkbox{value=preferences.pakettiWavImportHook.value,tooltip="Intercept WAV/AIFF/AIF/FLAC/MP3 drags and Disk Browser loads: one pakettified instrument per file, with .wav cue headers imported as slices. Off = normal Renoise loading.",
                notifier=function(value)
                  preferences.pakettiWavImportHook.value=value
                  preferences:save_as("preferences.xml")
                  if value and type(rawget(_G,"PakettiWavImportHookRegister"))=="function" then
                    local ok,err=PakettiWavImportHookRegister()
                    if not ok then
                      preferences.pakettiWavImportHook.value=false
                      preferences:save_as("preferences.xml")
                      renoise.app():show_status("Paketti Advanced WAV Loading: Renoise refused the import hook ("..tostring(err)..")")
                    else
                      renoise.app():show_status("Paketti Advanced WAV Loading: ON")
                    end
                  else
                    renoise.app():show_status("Paketti Advanced WAV Loading: OFF")
                  end
                end}},
                vb:row{vb:text{text="Create New Instrument & Loop from Selection", font="bold",style = "strong"}},
              vb:row{
                    vb:text{text="Select Newly Created",width=150},
                    vb:checkbox{
                        value = preferences.selectionNewInstrumentSelect.value,
                  notifier=function(value) 
                            preferences.selectionNewInstrumentSelect.value = value
                        end
                    },
                    vb:space{width=checkbox_spacing},
                    vb:text{text="Autoseek",width=75},
                    vb:checkbox{
                        value=preferences.selectionNewInstrumentAutoseek.value,
                        notifier=function(value) preferences.selectionNewInstrumentAutoseek.value=value end
                    },
                    vb:space{width=checkbox_spacing},
                    vb:text{text="Autofade",width=75},
                    vb:checkbox{
                        value=preferences.selectionNewInstrumentAutofade.value,
                notifier=function(value) 
                        preferences.selectionNewInstrumentAutofade.value=value 
                        end
                    }
                },
          vb:row{vb:text{text="Sample Interpolation",width=150},vb:popup{items={"None","Linear","Cubic","Sinc"},value=preferences.selectionNewInstrumentInterpolation.value,width=100,
              notifier=function(value) 
                  preferences.selectionNewInstrumentInterpolation.value = value end}
            },
                    vb:row{vb:text{text="Loop on Newly Created",width=150},
                    create_loop_mode_switch(preferences.selectionNewInstrumentLoop)},
          -- Render Settings wrapped in group
              vb:text{style="strong",font="bold",text="Render Settings"},
              vb:row{vb:text{text="Sample Rate",width=150},vb:popup{items={"22050","44100","48000","88200","96000","192000"},value=find_sample_rate_index(preferences.renderSampleRate.value),width=100,
                notifier=function(value) preferences.renderSampleRate.value=sample_rates[value] end}},
            
              vb:row{vb:text{text="Bit Depth",width=150},vb:popup{items={"16","24","32"},value=preferences.renderBitDepth.value==16 and 1 or preferences.renderBitDepth.value==24 and 2 or 3,width=100,
                notifier=function(value) preferences.renderBitDepth.value=(value==1 and 16 or value==2 and 24 or 32) end}},
            
              vb:row{vb:text{text="Interpolation",width=150},vb:popup{items={"Default","Precise"},value=preferences.renderInterpolation.value=="default" and 1 or 2,width=100,
                notifier=function(value) preferences.renderInterpolation.value=(value==1 and "default" or "precise") end}},
            
              vb:row{
                vb:text{text="Bypass Devices",width=150},
                vb:checkbox{
                  value=preferences.renderBypass.value,
                  notifier=function(value) preferences.renderBypass.value=value end
                },
                vb:space{width=checkbox_spacing},
                vb:text{text="DC Offset",width=75},
                vb:checkbox{
                  value=preferences.RenderDCOffset.value,
                  notifier=function(value) preferences.RenderDCOffset.value=value end
                }
              },
            vb:text{style="strong",font="bold",text="Experimental Render Settings"},
            vb:row{vb:text{text="Render Priority",width=150},vb:popup{items={"High","Realtime"},value=preferences.experimentalRenderPriority.value=="high" and 1 or 2,width=100,
              tooltip="High: switches to Realtime if Line Input device detected. Realtime: always uses realtime priority.",
              notifier=function(value) preferences.experimentalRenderPriority.value=(value==1 and "high" or "realtime") end}},
            vb:row{vb:text{text="Silence Multiplier",width=150},vb:popup{items={"0","1","3","7"},value=(preferences.experimentalRenderSilenceMultiplier.value==0 and 1 or preferences.experimentalRenderSilenceMultiplier.value==1 and 2 or preferences.experimentalRenderSilenceMultiplier.value==3 and 3 or 4),width=100,
              tooltip="Number of sample-length silences after playback for FX trails (0=no trails, 7=max trails).",
              notifier=function(value) preferences.experimentalRenderSilenceMultiplier.value=(value==1 and 0 or value==2 and 1 or value==3 and 3 or 7) end}},
            vb:row{
              vb:text{text="Remove Silence from End",width=150,tooltip="Automatically remove silence from the end of rendered samples using Strip Silence functionality."},
              vb:checkbox{
                value=preferences.experimentalRenderRemoveSilence.value,
              tooltip="Automatically remove silence from the end of rendered samples using Strip Silence functionality.",
                notifier=function(value) preferences.experimentalRenderRemoveSilence.value=value end
              }
            },
              vb:text{style = "strong", font = "bold", text="Rotate Sample Buffer Settings"},
            vb:row{
                vb:text{text="Fine",width=50},
                vb:slider{
                    min = 0,
                    max = 10000,
                    value = preferences.pakettiRotateSampleBufferFine.value,
                    width=90,
                    notifier=function(value)
                        value = math.floor(value)  -- Ensure integer value
                        preferences.pakettiRotateSampleBufferFine.value = value
                        fine_value_label.text = string.format("%05d", value)
                    end
                },
                fine_value_label,
                vb:space{width=20},
                vb:text{text="Coarse",width=50},
                vb:slider{
                    min = 0,
                    max = 10000,
                    value = preferences.pakettiRotateSampleBufferCoarse.value,
                    width=90,
                    notifier=function(value)
                        value = math.floor(value)  -- Ensure integer value
                        preferences.pakettiRotateSampleBufferCoarse.value = value
                        coarse_value_label.text = string.format("%05d", value)
                    end
                },
                coarse_value_label
            },
            vb:text{style="strong",font="bold",text="Strip Silence Thresholds"},
vb:row{
              vb:text{text="Strip",width=50},
              vb:slider{
      min = 0,
      max = 1,
      value = preferences.PakettiStripSilenceThreshold.value,
                  width=90,
      notifier=function(value)
                      threshold_label.text = string.format("%07.3f%%", value * 100)
          preferences.PakettiStripSilenceThreshold.value = value
          update_strip_silence_preview(value)
                  end
              },
              threshold_label,
              vb:space{width=20},
              vb:text{text="Move",width=50},
              vb:slider{
      min = 0,
      max = 1,
      value = preferences.PakettiMoveSilenceThreshold.value,
                  width=90,
      notifier=function(value)
                      begthreshold_label.text = string.format("%07.3f%%", value * 100)
          preferences.PakettiMoveSilenceThreshold.value = value
          update_move_silence_preview(value)
                  end
              },
              begthreshold_label
            },
            vb:text{style="strong",font="bold",text="Pattern Editor"},
            vb:row{
              vb:text{text="Exploded Track Naming",width=150,tooltip="Use 'C-4 InstrumentName' format for exploded tracks instead of 'C-4 Notes'"},
              vb:checkbox{
                value=preferences.pakettiExplodeTrackNaming.value,
                tooltip="Use 'C-4 InstrumentName' format for exploded tracks instead of 'C-4 Notes'",
                notifier=function(value) preferences.pakettiExplodeTrackNaming.value=value end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Wipe Exploded Track",width=150,tooltip="Delete the original track after exploding it into separate tracks by note"},
              vb:checkbox{
                value=preferences.pakettiWipeExplodedTrack.value,
                tooltip="Delete the original track after exploding it into separate tracks by note",
                notifier=function(value) preferences.pakettiWipeExplodedTrack.value=value end
              }
            },
            -- Two settings per row: column 1 (width=column1_width) only fits two
            -- text(150)+checkbox columns. A third column overflows the fixed width
            -- and gets clipped (the old 3-per-row layout hid "Trigger on Input" and
            -- "SBx Pattern Loop Follow" entirely).
            vb:row{
              vb:text{text="Pattern Status Monitor",width=150,tooltip="Show real-time effect/note column information in status bar"},
              vb:checkbox{
                value=preferences.pakettiPatternStatusMonitor.value,
                tooltip="Show real-time effect/note column information in status bar",
                -- Apply live, not just persist: toggle only when the state actually
                -- changes, so the monitor timer starts/stops to match the checkbox.
                notifier=function(value)
                  if type(toggle_pattern_status_monitor) == "function" and value ~= PakettiPatternStatusMonitorEnabled then
                    toggle_pattern_status_monitor()
                  else
                    preferences.pakettiPatternStatusMonitor.value=value
                  end
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Audition on Line Change",width=150,tooltip="Automatically audition the current line when moving cursor (API 6.2+ only)"},
              vb:checkbox{
                value=preferences.pakettiAuditionOnLineChangeEnabled.value,
                tooltip="Automatically audition the current line when moving cursor (API 6.2+ only)",
                -- Apply live via the setter so the row-change audition actually arms/disarms.
                notifier=function(value)
                  if type(PakettiSetAuditionCurrentLineOnRowChange) == "function" then
                    PakettiSetAuditionCurrentLineOnRowChange(value)
                  else
                    preferences.pakettiAuditionOnLineChangeEnabled.value=value
                  end
                end
              }
            },
            vb:row{
              vb:text{text="Trigger on Input",width=150,tooltip="Trigger/audition note when typing into pattern during record mode (API 6.2+ only)"},
              vb:checkbox{
                value=preferences.pakettiTriggerOnInputEnabled.value,
                tooltip="Trigger/audition note when typing into pattern during record mode (API 6.2+ only)",
                notifier=function(value)
                  -- Only toggle if state actually changed
                  if value ~= PakettiTriggerOnInputEnabled then
                    if type(PakettiTriggerOnInputToggle) == "function" then
                      PakettiTriggerOnInputToggle()
                    end
                  end
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Automatic Rename Track",width=150,tooltip="Automatically rename tracks based on played samples every 200ms"},
              vb:checkbox{
                value=preferences.pakettiAutomaticRenameTrack.value,
                tooltip="Automatically rename tracks based on played samples every 200ms",
                notifier=function(value)
                  preferences.pakettiAutomaticRenameTrack.value=value
                  -- Update the automatic rename system immediately
                  if preferences.pakettiAutomaticRenameTrack.value then
                    pakettiStartAutomaticRenameTrack()
                  else
                    pakettiStopAutomaticRenameTrack()
                  end
                end
              }
            },
            vb:row{
              vb:text{text="Select Used Instrument",width=150,tooltip="When switching tracks, automatically select the instrument used in that track (like 'Capture Nearest Instrument')"},
              vb:checkbox{
                value=preferences.PakettiSelectTrackSelectInstrument.value,
                tooltip="When switching tracks, automatically select the instrument used in that track (like 'Capture Nearest Instrument')",
                notifier=function(value)
                  preferences.PakettiSelectTrackSelectInstrument.value=value
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="SBx Pattern Loop Follow",width=150,tooltip="0SB0/0SBx tracker-style loop commands: jump back to SB0 marker N times. Adds an idle-tick playback monitor and per-pattern line-edit notifier — leave OFF unless you actually use SB-commands."},
              vb:checkbox{
                value=preferences.PakettiSBxFollowEnabled.value,
                tooltip="0SB0/0SBx tracker-style loop commands: jump back to SB0 marker N times. Adds an idle-tick playback monitor and per-pattern line-edit notifier — leave OFF unless you actually use SB-commands.",
                notifier=function(value)
                  if value ~= preferences.PakettiSBxFollowEnabled.value then
                    if type(PakettiToggleSBxFollow) == "function" then
                      PakettiToggleSBxFollow()
                    else
                      preferences.PakettiSBxFollowEnabled.value=value
                    end
                  end
                end
              }
            },
            vb:row{
              vb:text{text="Frame Calculator Update",width=150,tooltip="Continuously show frame information in status bar when line changes",},
              vb:popup{items={"Off","Song to Line","Pattern to Line","Both"},tooltip="Continuously show frame information in status bar when line changes",value=preferences.pakettiFrameCalculatorLiveUpdate.value,width=100,
                notifier=function(value) 
                  preferences.pakettiFrameCalculatorLiveUpdate.value=value
                  if value == 1 then
                    pakettiFrameCalculatorStopLiveUpdate()
                  else
                    pakettiFrameCalculatorStartLiveUpdate()
                  end
                end}
            },
            vb:row{
              vb:text{text="Paketti Page Up/Down",width=150,tooltip="How many lines Paketti Page Up / Paketti Page Down jump"},
              vb:popup{items={"LPB x2","LPB","LPB x4","Custom Lines"},value=preferences.pakettiPageJumpMode.value,width=100,
                tooltip="LPB x2 = Impulse Tracker style. Custom Lines uses the number to the right.",
                notifier=function(value)
                  preferences.pakettiPageJumpMode.value=value
                  preferences:save_as("preferences.xml")
                end},
              vb:valuebox{min=1,max=512,value=preferences.pakettiPageJumpLines.value,width=60,
                tooltip="Lines to jump when mode is Custom Lines",
                notifier=function(value)
                  preferences.pakettiPageJumpLines.value=value
                  preferences:save_as("preferences.xml")
                end}
            },
            vb:row{
              vb:text{text="EditStep Note Off",width=150,tooltip="Automatically place a Note Off when entering notes with EditStep (>= 2)."},
              vb:popup{
                items={"Off","Above EditStep","Below Input Note","Halfway"},
                value=preferences.pakettiEditStepNoteOffMode.value,
                width=140,
                tooltip="Automatically place a Note Off when entering notes with EditStep (>= 2).\nHalfway auto-enables delay column and calculates sub-line delay for odd editsteps (e.g. editstep 3 = 1.5 lines).",
                notifier=function(value)
                  preferences.pakettiEditStepNoteOffMode.value = value
                  preferences:save_as("preferences.xml")
                  if type(PakettiUpdateEditStepNoteOffNotifier) == "function" then
                    PakettiUpdateEditStepNoteOffNotifier()
                  end
                  local mode_names = {"Off", "Above EditStep", "Below Input Note", "Halfway"}
                  renoise.app():show_status("EditStep Note Off: " .. mode_names[value])
                end
              }
            },
            vb:row{
              vb:text{text="Impulse Tracker F8",width=150,tooltip="F8 (Stop Playback) behavior"},
              vb:popup{
                items={"Do Nothing","Enable Follow","Stop Follow"},
                value=preferences.PakettiImpulseTrackerF8.value,
                width=100,
                tooltip="F8 (Stop Playback) behavior",
                notifier=function(value)
                  preferences.PakettiImpulseTrackerF8.value = value
                end
              }
            },
            vb:row{
              vb:text{text="IT Block Loop Off",width=150,tooltip="Controls whether Impulse Tracker keys (F5-F8, Home*2, End*2) turn off Block Loop"},
              vb:popup{
                items={"Always Turn Off","Only When Follow Disabled","Never Turn Off"},
                value=preferences.PakettiImpulseTrackerBlockLoopOff.value,
                width=180,
                tooltip="Controls whether Impulse Tracker keys (F5-F8, Home*2, End*2) turn off Block Loop.\nNever Turn Off is recommended when using Block Loop Follow feature.",
                notifier=function(value)
                  preferences.PakettiImpulseTrackerBlockLoopOff.value = value
                  preferences:save_as("preferences.xml")
                  local mode_names = {"Always Turn Off", "Only When Follow Disabled", "Never Turn Off"}
                  renoise.app():show_status("IT Block Loop Off: " .. mode_names[value])
                end
              }
            },
  

            vb:row{
              vb:text{text="Edit Mode Colouring",width=150,style="strong",font="bold"},
              vb:popup{items={"None","Selected Track","All Tracks"},value=preferences.pakettiEditMode.value,width=100,
                notifier=function(value) preferences.pakettiEditMode.value=value end}
            },
            vb:row{vb:text{width=400,style="strong",text="Enable Scope Highlight by going to Settings -> GUI -> Show Track Color Blends."} },
            vb:row{
              vb:text{text="Blend Value",width=150,tooltip="Enable Scope Highlight by going to Settings -> GUI -> Show Track Color Blends."},
              vb:slider{
                min = 0,
                max = 100,
                value = math.floor(preferences.pakettiBlendValue.value),
                width=200,
                tooltip="Enable Scope Highlight by going to Settings -> GUI -> Show Track Color Blends.",
                notifier=function(value)
                  value = math.floor(value)  -- Force integer value
                  preferences.pakettiBlendValue.value = value
                  
                  -- Update track blend in real-time if edit mode is on
                  local song=renoise.song()
                  if song and renoise.song().transport.edit_mode ~= false then
                    if renoise.song().transport.edit_mode == true then
                      -- Selected track only
                      if song.selected_track then
                        song.selected_track.color_blend = value
                      end
                    end
                  end
                  
                  -- Update the display text
                  blend_value_label.text = tostring(value)
                end
              },
              blend_value_label
            },
            vb:text{style="strong",font="bold",text="Effect Column->Automation Settings"},
            vb:row{
              vb:text{text="Format",width=150},
              vb:popup{
                items={"Lines","Points","Curves"},
                value=preferences.pakettiAutomationFormat.value,
                width=100,
                notifier=function(value) 
                  preferences.pakettiAutomationFormat.value = value
                  print("Automation format set to: " .. value)
                end
              } 
            },
            vb:row{
              vb:text{text="Retain Effect Column?",width=150},
              vb:popup{
                items={"Keep","Wipe"},
                value=preferences.pakettiAutomationWipeAfterSwitch.value and 2 or 1,
                width=100,
                notifier=function(value)
                  preferences.pakettiAutomationWipeAfterSwitch.value = (value == 2)
                end
              }
            }
          },
        },
        -- Column 2
        vb:column{
          style="group",margin=5,width=column2_width,
          -- Paketti Loader Settings wrapped in group
          vb:column{
            style="group",width="100%",--margin=10,
            
            vb:text{style="strong",font="bold",text="AutoSamplify Settings"},
            vb:row{
              vb:text{text="Enable Monitoring",width=150,tooltip="Master switch: When On, every new take recorded with the Sample Recorder gets the Paketti loader settings. Only runs while the Sample Recorder is open; loaded files are handled by the import hooks."},
              vb:checkbox{
                value=preferences.pakettiAutoSamplifyMonitoring.value,
                tooltip="Master switch: When On, every new take recorded with the Sample Recorder gets the Paketti loader settings. Only runs while the Sample Recorder is open; loaded files are handled by the import hooks.",
                notifier=function(value) 
                  preferences.pakettiAutoSamplifyMonitoring.value=value
                  preferences:save_as("preferences.xml")
                  if preferences.pakettiAutoSamplifyMonitoring.value then
                    if PakettiStartNewSampleMonitoring then
                      PakettiStartNewSampleMonitoring()
                    end
                    renoise.app():show_status("AutoSamplify Monitoring: Enabled")
                  else
                    if PakettiStopNewSampleMonitoring then
                      PakettiStopNewSampleMonitoring()
                    end
                    renoise.app():show_status("AutoSamplify Monitoring: Disabled")
                  end
                end
            },
              vb:space{width=checkbox_spacing},
              vb:text{text="Pakettify",width=150,tooltip="When On: Creates new instrument with XRNI + loader settings. When Off: Only applies sample settings and normalizes in current instrument."},
              vb:checkbox{
                value=preferences.pakettiAutoSamplifyPakettify.value,
                tooltip="When On: Creates new instrument with XRNI + loader settings. When Off: Only applies sample settings and normalizes in current instrument.",
                notifier=function(value) 
                  preferences.pakettiAutoSamplifyPakettify.value=value 
                  preferences:save_as("preferences.xml")
                  if value then
                    renoise.app():show_status("AutoSamplify Pakettify: Enabled (creates new instrument with XRNI)")
                  else
                    renoise.app():show_status("AutoSamplify Pakettify: Disabled (applies settings in current instrument)")
                  end
                end
              }
            },
            vb:text{style="strong",font="bold",text="Paketti Loader Settings"},
            vb:row{
              vb:text{text="Skip Automation Device",width=150},
              vb:checkbox{
                value=preferences.pakettiLoaderDontCreateAutomationDevice.value,
                notifier=function(value) 
                  preferences.pakettiLoaderDontCreateAutomationDevice.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Enable AHDSR Envelope",width=150},
              vb:checkbox{
                value=preferences.pakettiPitchbendLoaderEnvelope.value,
                notifier=function(value) 
                  preferences.pakettiPitchbendLoaderEnvelope.value=value 
                  preferences:save_as("preferences.xml")
                end
              }
            },
            vb:row{
              vb:text{text="One-Shot",width=150},
              vb:checkbox{
                value=preferences.pakettiLoaderOneshot.value,
                notifier=function(value) 
                  preferences.pakettiLoaderOneshot.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Autoseek",width=150},
              vb:checkbox{
                value=preferences.pakettiLoaderAutoseek.value,
                notifier=function(value) 
                  preferences.pakettiLoaderAutoseek.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Autofade",width=100},
              vb:checkbox{
                value=preferences.pakettiLoaderAutofade.value,
                notifier=function(value) 
                  preferences.pakettiLoaderAutofade.value=value 
                  preferences:save_as("preferences.xml")
                end
              }
            },
            vb:row{
              vb:text{text="Loop Release/Exit Mode",width=150},
              vb:checkbox{
                value=preferences.pakettiLoaderLoopExit.value,
                notifier=function(value) 
                  preferences.pakettiLoaderLoopExit.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Oversampling",width=150},
              vb:checkbox{
                value=preferences.pakettiLoaderOverSampling.value,
                notifier=function(value) 
                  preferences.pakettiLoaderOverSampling.value=value 
                  preferences:save_as("preferences.xml")
                end
              }
            },
            vb:row{
              vb:text{text="Sample Interpolation",width=150},
              vb:popup{items={"None","Linear","Cubic","Sinc"},value=preferences.pakettiLoaderInterpolation.value,width=100,
                notifier=function(value) update_interpolation_mode(value) end},
              vb:space{width=checkbox_spacing},
              vb:text{text="New Note Action(NNA) Mode",width=150},
              vb:popup{items={"Cut","Note-Off","Continue"},value=preferences.pakettiLoaderNNA.value,width=100,
                notifier=function(value) 
                  preferences.pakettiLoaderNNA.value=value 
                  preferences:save_as("preferences.xml")
                end}
            },
            vb:row{
              vb:text{text="Loop Mode",width=150},
              create_loop_mode_switch(preferences.pakettiLoaderLoopMode),
              vb:space{width=checkbox_spacing},
              vb:text{text="FilterType",width=150},
              vb:popup{
                items = filter_types,
                value = cached_filter_index,
                width=100,
                notifier=function(value)
                  preferences.pakettiLoaderFilterType.value = filter_types[value]
                  cached_filter_index = value -- Update the cached index
                  -- Removed print statements for performance
                  preferences:save_as("preferences.xml")
                end
              }
            },
            vb:text{style="strong",font="bold",text="Real-Time Slice"},
            vb:row{
              vb:text{text="Sample View",width=150,tooltip="Show Original: keeps viewing the original sample while slicing. Show Newest Slice: automatically switches to newest created slice."},
              vb:popup{items={"Show Original","Show Newest Slice"},value=preferences.pakettiRealtimeSliceShowNewestSlice.value and 2 or 1,width=100,
                tooltip="Show Original: keeps viewing the original sample while slicing. Show Newest Slice: automatically switches to newest created slice.",
                notifier=function(value)
                  preferences.pakettiRealtimeSliceShowNewestSlice.value=(value==2)
                  preferences:save_as("preferences.xml")
                end},
              vb:space{width=10},
              vb:text{text="Snap Grid",width=70,tooltip="Snap slice markers to the nearest musical grid position based on song BPM."},
              vb:popup{items={"Off","1/4","1/8","1/16","1/32","1/64"},value=preferences.pakettiRealtimeSliceSnapGrid.value,width=60,
                tooltip="Off: place markers at exact playback position. 1/4 to 1/64: snap markers to nearest musical grid based on BPM.",
                notifier=function(value)
                  preferences.pakettiRealtimeSliceSnapGrid.value=value
                  preferences:save_as("preferences.xml")
                end}
            },
            vb:row{vb:text{text="Paketti Loader Settings (Drumkit Loader)", font="bold", style="strong"}},
            vb:row{
              vb:text{text="Move Beginning Silence",width=150},
              vb:checkbox{
                value=preferences.pakettiLoaderMoveSilenceToEnd.value,
                notifier=function(value) 
                  preferences.pakettiLoaderMoveSilenceToEnd.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Normalize Samples",width=125,tooltip="Automatically normalize all samples after loading (works with drag & drop too)"},
              vb:checkbox{
                value=preferences.pakettiLoaderNormalizeSamples.value,
                tooltip="Automatically normalize all samples after loading (works with drag & drop too)",
                notifier=function(value) 
                  preferences.pakettiLoaderNormalizeSamples.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Normalize Large Samples (>10MB)",width=175,tooltip="Automatically normalize samples larger than 10MB after loading"},
              vb:checkbox{
                value=preferences.pakettiLoaderNormalizeLargeSamples.value,
                tooltip="Automatically normalize samples larger than 10MB after loading",
                notifier=function(value) 
                  preferences.pakettiLoaderNormalizeLargeSamples.value=value 
                  preferences:save_as("preferences.xml")
                end
              }
            },
            vb:row{vb:text{text="Paketti Stem Loader Settings", font="bold", style="strong"}},
            vb:row{
              vb:text{text="Destructive Mode",width=150,tooltip="When enabled, clears all tracks and patterns before loading stems (clean slate)"},
              vb:checkbox{
                value=preferences.pakettiStemLoaderDestructive.value,
                tooltip="When enabled, clears all tracks and patterns before loading stems (clean slate)",
                notifier=function(value) 
                  preferences.pakettiStemLoaderDestructive.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Auto-Slice on Mixed Rates",width=150,tooltip="Automatically use slice-to-patterns mode when mixed sample rates are detected"},
              vb:checkbox{
                value=preferences.pakettiStemLoaderAutoSliceOnMixedRates.value,
                tooltip="Automatically use slice-to-patterns mode when mixed sample rates are detected",
                notifier=function(value) 
                  preferences.pakettiStemLoaderAutoSliceOnMixedRates.value=value 
                  preferences:save_as("preferences.xml")
                end
              }
            },
            vb:text{style="strong",font="bold",text="Maximum Sample Frame Size Settings (for Auto-normalization)"},
            vb:row{
                vb:text{text="Max Frame Size",width=150,tooltip="Maximum frame size for sample processing (5MB to 100MB)"},
                vb:slider{
                    min = 5000000,    -- 5MB worth of frames
                    max = 100000000,  -- 100MB worth of frames
                    value = preferences.pakettiMaxFrameSize.value,
                    width=200,
                    tooltip="Maximum frame size for sample processing (5MB to 100MB)",
                    notifier=function(value)
                        value = math.floor(value)  -- Ensure integer value
                        preferences.pakettiMaxFrameSize.value = value
                        max_frame_size_value_label.text = string.format("%.0f MB (%d frames)", value / 1000000, value)
                    end
                },
                vb:column{max_frame_size_value_label}
            },
            vb:row{vb:text{text="Default XRNI to use:",width=150},vb:textfield{text=preferences.pakettiDefaultXRNI.value:match("[^/\\]+$"),width=300,id=pakettiDefaultXRNIDisplayId,active=false},vb:button{text="Browse",width=100,notifier=function()
              print("[Paketti Preferences] Browse XRNI clicked, current value: " .. tostring(preferences.pakettiDefaultXRNI.value))
              local filePath=renoise.app():prompt_for_filename_to_read({"*.XRNI"},"Paketti Default XRNI Selector Dialog")
              if filePath and filePath~="" then
                print("[Paketti Preferences] Selected XRNI path: " .. filePath)
                preferences.pakettiDefaultXRNI.value=filePath
                print("[Paketti Preferences] Set pakettiDefaultXRNI.value to: " .. preferences.pakettiDefaultXRNI.value)
                vb.views[pakettiDefaultXRNIDisplayId].text=filePath:match("[^/\\]+$")
                print("[Paketti Preferences] Updated display to filename: " .. vb.views[pakettiDefaultXRNIDisplayId].text)
                -- Save preferences immediately
                preferences:save_as("preferences.xml")
                print("[Paketti Preferences] Saved preferences.xml")
              else
                renoise.app():show_status("No XRNI Instrument was selected")
              end
            end} },
            vb:row{vb:text{text="Preset Files:",width=150},vb:popup{items=presetFiles,width=300,notifier=function(value)
              local selectedFile = presetFiles[value] 
              local bundle_path = renoise.tool().bundle_path  -- Already has correct separators
              local newPath
              
              if selectedFile:match("^<") then
                newPath = pakettiGetVersionedPresetPath("12st_Pitchbend.xrni")
              else
                newPath = pakettiGetVersionedPresetPath(selectedFile)
              end

              -- Update both the preference value and the display
              preferences.pakettiDefaultXRNI.value = newPath
              vb.views[pakettiDefaultXRNIDisplayId].text = selectedFile

              -- Save preferences immediately
              preferences:save_as("preferences.xml")
            end}},
            vb:row{vb:text{text="Default Drumkit XRNI to use:",width=150},vb:textfield{text=preferences.pakettiDefaultDrumkitXRNI.value:match("[^/\\]+$"),width=300,id=pakettiDefaultDrumkitXRNIDisplayId,active=false},vb:button{text="Browse",width=100,notifier=function()
              print("[Paketti Preferences] Browse Drumkit XRNI clicked, current value: " .. tostring(preferences.pakettiDefaultDrumkitXRNI.value))
              local filePath=renoise.app():prompt_for_filename_to_read({"*.XRNI"},"Paketti Default Drumkit XRNI Selector Dialog")
              if filePath and filePath~="" then
                print("[Paketti Preferences] Selected Drumkit XRNI path: " .. filePath)
                preferences.pakettiDefaultDrumkitXRNI.value=filePath
                print("[Paketti Preferences] Set pakettiDefaultDrumkitXRNI.value to: " .. preferences.pakettiDefaultDrumkitXRNI.value)
                vb.views[pakettiDefaultDrumkitXRNIDisplayId].text=filePath:match("[^/\\]+$")
                print("[Paketti Preferences] Updated display to filename: " .. vb.views[pakettiDefaultDrumkitXRNIDisplayId].text)
                -- Save preferences immediately
                preferences:save_as("preferences.xml")
                print("[Paketti Preferences] Saved preferences.xml")
              else
                renoise.app():show_status("No XRNI Drumkit Instrument was selected")
              end
            end} },
            vb:row{vb:text{text="Preset Files:",width=150},vb:popup{items=presetFiles,width=300,notifier=function(value)
              local selectedFile = presetFiles[value] 
              local bundle_path = renoise.tool().bundle_path  -- Already has correct separators
              local newPath
              
              if selectedFile:match("^<") then
                newPath = pakettiGetVersionedPresetPath("12st_Pitchbend_Drumkit_C0.xrni")
              else
                newPath = pakettiGetVersionedPresetPath(selectedFile)
              end

              -- Update both the preference value and the display
              preferences.pakettiDefaultDrumkitXRNI.value = newPath
              vb.views[pakettiDefaultDrumkitXRNIDisplayId].text = selectedFile

              -- Save preferences immediately
              preferences:save_as("preferences.xml")
            end}},
            vb:text{style="strong",font="bold",text="Wipe & Slices Settings"},
            vb:row{
              vb:text{text="Slice Loop Mode",width=150},
              create_loop_mode_switch(preferences.WipeSlices.WipeSlicesLoopMode),
              vb:space{width=checkbox_spacing},
              vb:text{text="Slice Beatsync Mode",width=150},
              vb:popup{items={"Repitch","Time-Stretch (Percussion)","Time-Stretch (Texture)","Off"},value=preferences.WipeSlices.WipeSlicesBeatsyncMode.value,width=100,
                notifier=function(value) 
                  preferences.WipeSlices.WipeSlicesBeatsyncMode.value=value 
                  preferences:save_as("preferences.xml")
                end}
            },
            vb:row{
              vb:text{text="New Note Action(NNA) Mode",width=150},
              vb:popup{items={"Cut","Note-Off","Continue"},value=preferences.WipeSlices.WipeSlicesNNA.value,width=100,
                notifier=function(value) 
                  preferences.WipeSlices.WipeSlicesNNA.value=value 
                  preferences:save_as("preferences.xml")
                end},
              vb:space{width=checkbox_spacing},
              vb:text{text="Mute Group",width=150},
              vb:popup{items={"Off","1","2","3","4","5","6","7","8","9","A","B","C","D","E","F"},value=preferences.WipeSlices.WipeSlicesMuteGroup.value+1,width=100,
                notifier=function(value) 
                  preferences.WipeSlices.WipeSlicesMuteGroup.value=value-1 
                  preferences:save_as("preferences.xml")
                end}
            },
            vb:row{
              vb:text{text="Slice Loop Release/Exit Mode",width=150},
              vb:checkbox{
                value=preferences.WipeSlices.WipeSlicesLoopRelease.value,
                notifier=function(value) 
                  preferences.WipeSlices.WipeSlicesLoopRelease.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Slice Loop EndHalf",width=150},
              vb:checkbox{
                value=preferences.WipeSlices.SliceLoopMode.value,
                notifier=function(value) 
                  preferences.WipeSlices.SliceLoopMode.value=value 
                  preferences:save_as("preferences.xml")
                end
              }
            },
            vb:row{
              vb:text{text="Slice One-Shot",width=150},
              vb:checkbox{
                value=preferences.WipeSlices.WipeSlicesOneShot.value,
                notifier=function(value) 
                  preferences.WipeSlices.WipeSlicesOneShot.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Slice Autoseek",width=150},
              vb:checkbox{
                value=preferences.WipeSlices.WipeSlicesAutoseek.value,
                notifier=function(value) 
                  preferences.WipeSlices.WipeSlicesAutoseek.value=value 
                  preferences:save_as("preferences.xml")
                end
              },
              vb:space{width=checkbox_spacing},
              vb:text{text="Slice Autofade",width=100},
              vb:checkbox{
                value=preferences.WipeSlices.WipeSlicesAutofade.value,
                notifier=function(value) 
                  preferences.WipeSlices.WipeSlicesAutofade.value=value 
                  preferences:save_as("preferences.xml")
                end
              }
            },
      vb:row{
        vb:text{text="Dialog Close Key",width=150, style="strong",font="bold"},
        vb:popup{
          items = dialog_close_keys,
          value = table.find(dialog_close_keys, preferences.pakettiDialogClose.value) or 1,
          width=200,
          notifier=function(value)
            preferences.pakettiDialogClose.value = dialog_close_keys[value]
            preferences:save_as("preferences.xml")
          end},},
    vb:text{style="strong", font="bold", text="Preset++"},
    vb:row{
        vb:text{text="Create Track w/ Channelstrip",width=150,tooltip="Device chain file (.xrnt) to load when creating new track with channelstrip"},
        vb:popup{
            items = deviceChainFiles,
            value = currentDeviceChainIndex,
            width=200,
            id = "pakettiPresetPlusPlusDeviceChainPopup_" .. tostring(math.random(2, 30000)),
            tooltip="Device chain file (.xrnt) to load when creating new track with channelstrip",
            notifier=function(value)
                if value > 0 and value <= #deviceChainFiles then
                    local selected_file = deviceChainFiles[value]
                    if selected_file == "<None>" then
                        preferences.pakettiPresetPlusPlusDeviceChain.value = ""
                        preferences:save_as("preferences.xml")
                        renoise.app():show_status("Device chain disabled (none will be loaded)")
                        return
                    end
                    if selected_file == "<No Device Chain Files Found>" then
                        return
                    end
                    preferences.pakettiPresetPlusPlusDeviceChain.value = "DeviceChains" .. separator .. selected_file
                    preferences:save_as("preferences.xml")
                    renoise.app():show_status("Device chain updated: " .. selected_file)
                end
            end
        },
        vb:button{
            text="Browse",
            width=60,
            notifier=function()
                local filePath = renoise.app():prompt_for_filename_to_read({"*.xrnt"}, "Select Device Chain for Preset++ Channelstrip")
                if filePath and filePath ~= "" then
                    -- Store relative path from tool root
                    local tool_path = renoise.tool().bundle_path
                    if filePath:find(tool_path, 1, true) == 1 then
                        -- File is inside tool bundle, use relative path
                        local relative_path = filePath:sub(#tool_path + 1)
                        if relative_path:sub(1, 1) == separator then
                            relative_path = relative_path:sub(2)  -- Remove leading separator
                        end
                        preferences.pakettiPresetPlusPlusDeviceChain.value = relative_path
                    else
                        -- File is outside tool bundle, use absolute path
                        preferences.pakettiPresetPlusPlusDeviceChain.value = filePath
                    end
                    
                    -- Update the popup selection (refresh the dropdown)
                    local refreshedFiles = pakettiGetXRNTDeviceChainFiles()
                    vb.views["pakettiPresetPlusPlusDeviceChainPopup"].items = refreshedFiles
                    local filename = filePath:match("[^/\\]+$")
                    for i, file in ipairs(refreshedFiles) do
                        if file == filename then
                            vb.views["pakettiPresetPlusPlusDeviceChainPopup"].value = i
                            break
                        end
                    end
                    
                    preferences:save_as("preferences.xml")
                    renoise.app():show_status("Device chain updated: " .. filename)
                else
                    renoise.app():show_status("No device chain file selected")
                end
            end
        }
    },
    vb:text{style="strong", font="bold", text="Random Device Chain Loader Path"},
    vb:row{
        vb:textfield{
            text = preferences.PakettiDeviceChainPath.value,
            width=300,
            id = pakettiDeviceChainPathDisplayId,
            notifier=function(value)
                preferences.PakettiDeviceChainPath.value = value
            end
        },
        vb:button{
            text="Browse",
            width=60,
            notifier=function()
                local path = renoise.app():prompt_for_path("Select Device Chain Path")
                if path and path ~= "" then
                    preferences.PakettiDeviceChainPath.value = path
                    vb.views[pakettiDeviceChainPathDisplayId].text = path
                else
                    renoise.app():show_status("No path was selected, returning to default.")
                    preferences.PakettiDeviceChainPath.value = "." .. separator .. "DeviceChains" .. separator
                    vb.views[pakettiDeviceChainPathDisplayId].text="." .. separator .. "DeviceChains" .. separator
                end
            end
        },
        vb:button{
            text="Reset",
            width=50,
            notifier=function()
                preferences.PakettiDeviceChainPath.value = "." .. separator .. "DeviceChains" .. separator
                vb.views[pakettiDeviceChainPathDisplayId].text="." .. separator .. "DeviceChains" .. separator
            end
        },
        vb:button{text="Load Random Chain",width=100,notifier=function()
            PakettiRandomDeviceChain(preferences.PakettiDeviceChainPath.value)
        end}
    },
    vb:text{style="strong", font="bold", text="Random IR Loader Path"},
    vb:row{
        vb:textfield{
            text = preferences.PakettiIRPath.value,
            width=300,
            id = pakettiIRPathDisplayId,
            notifier=function(value)
                preferences.PakettiIRPath.value = value
            end
        },
        vb:button{
            text="Browse",
            width=60,
            notifier=function()
                local path = renoise.app():prompt_for_path("Select IR Path")
                if path and path ~= "" then
                    preferences.PakettiIRPath.value = path
                    vb.views[pakettiIRPathDisplayId].text = path
                else
                    renoise.app():show_status("No path was selected, returning to default.")
                    preferences.PakettiIRPath.value = "." .. separator .. "IR" .. separator
                    vb.views[pakettiIRPathDisplayId].text="." .. separator .. "IR" .. separator
                end
            end
        },
        vb:button{
            text="Reset",
            width=50,
            notifier=function()
                preferences.PakettiIRPath.value = "." .. separator .. "IR" .. separator
                vb.views[pakettiIRPathDisplayId].text="." .. separator .. "IR" .. separator
            end
        },
        vb:button{text="Load Random IR",width=100,notifier=function()
            PakettiRandomIR(preferences.PakettiIRPath.value)
        end}
    },
    vb:text{style="strong", font="bold", text="Default MIDI Mapping File (.xrnm)"},
    vb:row{
        vb:textfield{
            text = preferences.pakettiDefaultMidiMappingPath.value or "",
            width=300,
            id = pakettiMidiMappingPathDisplayId,
            notifier=function(value)
                preferences.pakettiDefaultMidiMappingPath.value = value
                preferences:save_as("preferences.xml")
            end
        },
        vb:button{
            text="Browse",
            width=60,
            notifier=function()
                local path = renoise.app():prompt_for_filename_to_read({"xrnm"}, "Select Default MIDI Mapping File")
                if path and path ~= "" then
                    preferences.pakettiDefaultMidiMappingPath.value = path
                    vb.views[pakettiMidiMappingPathDisplayId].text = path
                    preferences:save_as("preferences.xml")
                    renoise.app():show_status("Default MIDI Mapping set to: " .. path)
                end
            end
        },
        vb:button{
            text="Reset",
            width=50,
            notifier=function()
                preferences.pakettiDefaultMidiMappingPath.value = ""
                vb.views[pakettiMidiMappingPathDisplayId].text = ""
                preferences:save_as("preferences.xml")
                renoise.app():show_status("Default MIDI Mapping path cleared.")
            end
        },
        vb:button{text="Load Now",width=70,notifier=function()
            PakettiLoadDefaultMidiMappings()
        end}
    },
  vb:row{
    vb:text{text="Device Load Order", style="strong",font="bold",width=150},
    vb:popup{
      items={"First", "Last"},
      value=preferences.pakettiLoadOrder.value and 2 or 1,
      width=100,
      notifier=function(value) 
        preferences.pakettiLoadOrder.value = (value == 2)
        print (preferences.pakettiLoadOrder.value)
      end
    }
  },
  
            vb:row{
              vb:text{text="Device Load Behavior", style="strong",font="bold",width=150,tooltip="Controls behavior when loading VST/AU plugins and native devices"},
              vb:popup{
                items={"<nothing>", "External Editor", "Parameter Editor"},
                value=(preferences.pakettiDeviceLoadBehaviour.value == 3 and 1 or preferences.pakettiDeviceLoadBehaviour.value == 1 and 2 or 3),
                tooltip="Controls behavior when loading VST/AU plugins and native devices",
                width=100,
                notifier=function(value) 
                  -- Map UI order (1:DoNothing,2:External,3:Parameter) back to stored 1/2/3
                  if value == 1 then
                    preferences.pakettiDeviceLoadBehaviour.value = 3
                  elseif value == 2 then
                    preferences.pakettiDeviceLoadBehaviour.value = 1
                  else
                    preferences.pakettiDeviceLoadBehaviour.value = 2
                  end
                  local behavior_text = ""
                  if preferences.pakettiDeviceLoadBehaviour.value == 1 then
                    behavior_text = "Open External Editor"
                  elseif preferences.pakettiDeviceLoadBehaviour.value == 2 then
                    behavior_text = "Open Selected Parameter Dialog"
                  else
                    behavior_text = "<do nothing>"
                  end
                  print("Device Load Behavior set to: " .. behavior_text)
                end
              }
            },
            vb:row{
              vb:text{text="Load to Track Position", style="strong",font="bold",width=150,tooltip="Controls whether devices are loaded at the first (position 2) or last position when using 'Load to All Tracks'"},
              vb:popup{
                items={"First", "Last"},
                value=preferences.pakettiLoadToAllTracksPosition.value and 2 or 1,
                tooltip="Controls whether devices are loaded at the first (position 2) or last position when using 'Load to All Tracks'",
                width=100,
                notifier=function(value) 
                  preferences.pakettiLoadToAllTracksPosition.value = (value == 2)
                  local position_text = value == 2 and "last" or "first"
                  print("Load to All Tracks Position set to: " .. position_text)
                end
              }
            },
    vb:row{
      vb:text{text="LFO Write Device Delete",style="strong",font="bold",width=150},
      vb:checkbox{
        value=preferences.PakettiLFOWriteDelete.value,
        notifier=function(value)
          preferences.PakettiLFOWriteDelete.value = value
        end
      }
    },
    vb:text{text="Sample Selection Info",width=150, style="strong",font="bold"},
    vb:text{text="Shows detected note, frequency, and tuning offset in sample selection info"},
    vb:row{
      vb:text{text="Show Sample Selection",width=150},
      vb:checkbox{
        value=preferences.pakettiShowSampleDetails.value,
        notifier=function(value) 
          preferences.pakettiShowSampleDetails.value=value
          print(string.format("Show Sample Selection changed to: %s", tostring(preferences.pakettiShowSampleDetails.value)))
        end
      },
      vb:space{width=checkbox_spacing},
      vb:text{text="Include Frequency Analysis",width=175},
      vb:checkbox{
        value=preferences.pakettiShowSampleDetailsFrequencyAnalysis.value,
        notifier=function(value) 
          preferences.pakettiShowSampleDetailsFrequencyAnalysis.value=value
        end
      }
    },
    vb:row{
      vb:text{text="Frequency Analysis Cycles",width=150},
      vb:textfield{
        text=tostring(preferences.pakettiSampleDetailsCycles.value),
        width=200,
        notifier=function(value)
          local cycles = tonumber(value)
          if cycles and cycles > 0 then
            preferences.pakettiSampleDetailsCycles.value = cycles
          end
        end
      } -- frequency analysis cycles textfield
    }, -- frequency analysis cycles row
  }, --
},
      
        --},
        -- Column 3
        vb:column{
          style="group",margin=5,width=column3_width,
          vb:column{
            style="group",width="100%",--margin=10,
          vb:row{
            vb:text{style="strong",font="bold",text="Player Pro Settings",width=150},
            vb:popup{items={"Light Mode","Dark Mode"},
              value=preferences.pakettiPlayerProEffectDialogDarkMode.value and 2 or 1,
              width=100,
              notifier=function(value) 
                preferences.pakettiPlayerProEffectDialogDarkMode.value=(value==2)
                print(string.format("PlayerPro Effect Dialog mode changed to: %s", value == 2 and "Dark Mode" or "Light Mode"))
              end
            }
          },
          vb:row{
            vb:text{text="Effect Canvas Write",width=150},
            vb:checkbox{
              value=preferences.pakettiPlayerProEffectCanvasWrite.value,
              notifier=function(value)
                preferences.pakettiPlayerProEffectCanvasWrite.value = value
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Effect Canvas SubColumn",width=150},
            vb:checkbox{
              value=preferences.pakettiPlayerProEffectCanvasSubColumn.value,
              notifier=function(value)
                preferences.pakettiPlayerProEffectCanvasSubColumn.value = value
              end
            }
          },
          vb:row{
            vb:text{text="Note Canvas Write",width=150},
            vb:checkbox{
              value=preferences.pakettiPlayerProNoteCanvasWrite.value,
              notifier=function(value)
                preferences.pakettiPlayerProNoteCanvasWrite.value = value
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Note Canvas Piano Keys",width=150},
            vb:checkbox{
              value=preferences.pakettiPlayerProNoteCanvasPianoKeys.value,
              notifier=function(value)
                preferences.pakettiPlayerProNoteCanvasPianoKeys.value = value
              end
            }
          },
          vb:row{
            vb:text{text="Always Open Dialog",width=150,tooltip="Automatically opens appropriate dialog based on cursor position"},
            vb:checkbox{
              value=preferences.pakettiPlayerProAlwaysOpen.value,
              tooltip="Automatically opens appropriate dialog based on cursor position",
              notifier=function(value) 
                preferences.pakettiPlayerProAlwaysOpen.value=value
                -- Update the always open system immediately
                if preferences.pakettiPlayerProAlwaysOpen.value then
                  pakettiPlayerProStartAlwaysOpen()
                else
                  pakettiPlayerProStopAlwaysOpen()
                end
                print(string.format("PlayerPro Always Open changed to: %s", value and "On" or "Off"))
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Smart SubColumn",width=150,tooltip="Effect dialog opens when in volume/panning/delay/sample FX subcolumns"},
            vb:checkbox{
              value=preferences.pakettiPlayerProSmartSubColumn.value,
              tooltip="Effect dialog opens when in volume/panning/delay/sample FX subcolumns",
              notifier=function(value) 
                preferences.pakettiPlayerProSmartSubColumn.value=value
                print(string.format("PlayerPro Smart SubColumn changed to: %s", value and "On" or "Off"))
              end
            }
          },
          vb:row{
            vb:text{text="Auto-Hide on Frame Switch",width=150,tooltip="Automatically hide PlayerPro dialogs when switching away from Pattern Editor"},
            vb:checkbox{
              value=preferences.pakettiPlayerProAutoHideOnFrameSwitch.value,
              tooltip="Automatically hide PlayerPro dialogs when switching away from Pattern Editor",
              notifier=function(value) 
                preferences.pakettiPlayerProAutoHideOnFrameSwitch.value=value
                -- Update the middle frame observer based on the new setting
                if value then
                  pakettiPlayerProStartMiddleFrameObserver()
                else
                  pakettiPlayerProStopMiddleFrameObserver()
                end
                print(string.format("PlayerPro Auto-Hide on Frame Switch changed to: %s", value and "On" or "Off"))
              end
            }
          },
      





          vb:text{style="strong",font="bold",text="Parameter Editor"},
          vb:row{
            vb:text{text="Previous/Next",width=150,tooltip="Show Previous Track, Previous Device, Next Device, Next Track buttons"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.PreviousNext.value,
              tooltip="Show Previous Track, Previous Device, Next Device, Next Track buttons",
              notifier=function(value) 
                preferences.pakettiParameterEditor.PreviousNext.value=value
              end
            },
            vb:space{width=checkbox_spacing},
            vb:text{text="A/B",width=75,tooltip="Show Edit A/B, Edit A, Edit B and Crossfade sliders"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.AB.value,
              tooltip="Show Edit A/B, Edit A, Edit B and Crossfade sliders",
              notifier=function(value) 
                preferences.pakettiParameterEditor.AB.value=value
              end
            },
            vb:space{width=checkbox_spacing},
            vb:text{text="Automation Playmode",width=120,tooltip="Show Automation Playmode Points, Lines, Curves controls"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.AutomationPlaymode.value,
              tooltip="Show Automation Playmode Points, Lines, Curves controls",
              notifier=function(value) 
                preferences.pakettiParameterEditor.AutomationPlaymode.value=value
              end
            }
          },
          vb:row{
            vb:text{text="Randomize Strength",width=150,tooltip="Show Randomize Strength text and slider"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.RandomizeStrength.value,
              tooltip="Show Randomize Strength text and slider",
              notifier=function(value) 
                preferences.pakettiParameterEditor.RandomizeStrength.value=value
              end
            },
            vb:space{width=checkbox_spacing},
            vb:text{text="Half Size",width=75,tooltip="Make canvas 75% of original height (390px becomes ~293px)"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.HalfSize.value,
              tooltip="Make canvas 75% of original height (390px becomes ~293px)",
              notifier=function(value) 
                preferences.pakettiParameterEditor.HalfSize.value=value
              end
            },
            vb:space{width=checkbox_spacing},
            vb:text{text="Half Size Font",width=120,tooltip="On: Always use smaller text. Off: Use small text only with Half Size canvas"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.HalfSizeFont.value,
              tooltip="On: Always use smaller text. Off: Use small text only with Half Size canvas",
              notifier=function(value) 
                preferences.pakettiParameterEditor.HalfSizeFont.value=value
              end
            }
          },
          vb:row{
            vb:text{text="Auto-Open upon Selection",width=150,tooltip="Automatically open Parameter Editor when selecting ANY device (excludes ProQ-3)"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.AutoOpen.value,
              tooltip="Automatically open Parameter Editor when selecting ANY device (excludes ProQ-3)",
              notifier=function(value) 
                preferences.pakettiParameterEditor.AutoOpen.value=value
                if type(PakettiCanvasExperimentsToggleAutoOpen) == "function" then
                  if preferences.pakettiParameterEditor.AutoOpen.value then
                    if type(PakettiCanvasExperimentsSetupGlobalDeviceObserver) == "function" then
                      PakettiCanvasExperimentsSetupGlobalDeviceObserver()
                    end
                  else
                    if type(PakettiCanvasExperimentsRemoveGlobalDeviceObserver) == "function" then
                      PakettiCanvasExperimentsRemoveGlobalDeviceObserver()
                    end
                  end
                end
                local status_text = value and "enabled" or "disabled"
                renoise.app():show_status("Parameter Editor Auto-Open " .. status_text)
              end
            }
          },
          vb:row{
            vb:text{text="Customized Ordering Mode",width=150,tooltip="Enable future per-plugin Parameter Editor display customization (default off; no behavior change until configuration tools are added)"},
            vb:checkbox{
              value=preferences.pakettiParameterEditor.CustomOrderingMode.value,
              tooltip="Enable future per-plugin Parameter Editor display customization (default off; no behavior change until configuration tools are added)",
              notifier=function(value)
                preferences.pakettiParameterEditor.CustomOrderingMode.value=value
                preferences:save_as("preferences.xml")
                renoise.app():show_status("Parameter Editor Customized Ordering Mode " .. (value and "enabled" or "disabled"))
              end
            }
          },

          -- Create New Send Settings
          vb:text{style="strong",font="bold",text="Create New Sends"},
          vb:row{
            vb:text{text="Collapsed",width=150,tooltip="When enabled, newly created Send Tracks will be collapsed by default"},
            vb:checkbox{
              value=preferences.pakettiCreateNewSends.Collapsed.value,
              tooltip="When enabled, newly created Send Tracks will be collapsed by default",
              notifier=function(value) 
                preferences.pakettiCreateNewSends.Collapsed.value=value
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Send Naming Per Track",width=150,tooltip="When enabled, each track gets its own S01-S04 send numbering. When disabled, sends are numbered globally (S01, S02, S03...)"},
            vb:checkbox{
              value=preferences.pakettiCreateNewSends.SendNamingPerTrack.value,
              tooltip="When enabled, each track gets its own S01-S04 send numbering. When disabled, sends are numbered globally (S01, S02, S03...)",
              notifier=function(value) 
                preferences.pakettiCreateNewSends.SendNamingPerTrack.value=value
              end
            }
          },

          -- Unison Generator Settings wrapped in group

            vb:text{style="strong",font="bold",text="Unison Generator Settings"},
            vb:row{
                vb:text{text="Unison Detune",width=150,tooltip="Controls the detune range (±) used by the Unison Generator. Hard Sync: alternating ±max values. Live-updates currently selected unison instrument."},
                vb:slider{
                    min = 0,
                    max = 96,
                    value = preferences.pakettiUnisonDetune.value,
                    width=200,
                    tooltip="Controls the detune range (±) used by the Unison Generator. Hard Sync: alternating ±max values. Live-updates currently selected unison instrument.",
                    notifier=function(value)
                        value = math.floor(value)  -- Ensure integer value
                        preferences.pakettiUnisonDetune.value = value
                        unison_detune_value_label.text = tostring(value)
                        
                        -- Smart update: if current instrument is a unison instrument, update live
                        local song = renoise.song()
                        if song and song.selected_instrument and song.selected_instrument.name:find("Unison") then
                            local instrument = song.selected_instrument
                            if #instrument.samples >= 8 then
                                -- Get the original fine tune value from the first sample
                                local original_fine_tune = instrument.samples[1].fine_tune
                                
                                -- Update samples 2-8 with new detune values
                                for i = 2, 8 do
                                    local sample = instrument.samples[i]
                                    if sample then
                                        local detune_offset = 0
                                        -- Calculate detune offset based on hard sync and fluctuation settings
                                        if preferences.pakettiUnisonDetuneHardSync.value then
                                            -- Hard sync: alternating -value, +value, -value, +value...
                                            detune_offset = (i % 2 == 0) and -value or value
                                        elseif preferences.pakettiUnisonDetuneFluctuation.value then
                                            -- Random fluctuation between -value and +value
                                            detune_offset = math.random(-value, value)
                                        else
                                            -- Fixed detune values distributed evenly
                                            local detune_step = value / 4  -- Spread across 7 samples (2-8)
                                            local sample_offset = i - 5  -- Center around sample 5, so: -3,-2,-1,0,1,2,3
                                            detune_offset = math.floor(sample_offset * detune_step)
                                        end
                                        -- Apply offset to original fine tune, clamping to valid range
                                        sample.fine_tune = math.max(-127, math.min(127, original_fine_tune + detune_offset))
                                        -- Update sample name to reflect new detune value
                                        local original_name = sample.name:gsub("%s*%(Unison.*$", "")
                                        local panning_label = sample.panning == 0 and "50L" or "50R"
                                        sample.name = string.format("%s (Unison %d [%d] (%s))", original_name:gsub("%(Unison.*%)%s*", ""), i - 1, sample.fine_tune, panning_label)
                                    end
                                end
                                local mode = preferences.pakettiUnisonDetuneHardSync.value and "hard sync" or (preferences.pakettiUnisonDetuneFluctuation.value and "random" or "fixed")
                                renoise.app():show_status(string.format("Updated unison detune to ±%d (%s) for current instrument", value, mode))
                            end
                        end
                    end
                },
                unison_detune_value_label
            },
            vb:row{
                vb:text{text="Random Fluctuation",width=150},
                vb:checkbox{
                    value=preferences.pakettiUnisonDetuneFluctuation.value,
                    notifier=function(value)
                        preferences.pakettiUnisonDetuneFluctuation.value = value
                        
                        -- Smart update: if current instrument is a unison instrument, update live
                        local song = renoise.song()
                        if song and song.selected_instrument and song.selected_instrument.name:find("Unison") then
                            local instrument = song.selected_instrument
                            if #instrument.samples >= 8 then
                                local detune_value = preferences.pakettiUnisonDetune.value
                                -- Get the original fine tune value from the first sample
                                local original_fine_tune = instrument.samples[1].fine_tune
                                
                                -- Update samples 2-8 with new detune method
                                for i = 2, 8 do
                                    local sample = instrument.samples[i]
                                    if sample then
                                        local detune_offset = 0
                                        -- Calculate detune offset based on hard sync and fluctuation settings
                                        if preferences.pakettiUnisonDetuneHardSync.value then
                                            -- Hard sync: alternating -value, +value, -value, +value...
                                            detune_offset = (i % 2 == 0) and -detune_value or detune_value
                                        elseif value then
                                            -- Random fluctuation between -value and +value
                                            detune_offset = math.random(-detune_value, detune_value)
                                        else
                                            -- Fixed detune values distributed evenly
                                            local detune_step = detune_value / 4  -- Spread across 7 samples (2-8)
                                            local sample_offset = i - 5  -- Center around sample 5, so: -3,-2,-1,0,1,2,3
                                            detune_offset = math.floor(sample_offset * detune_step)
                                        end
                                        -- Apply offset to original fine tune, clamping to valid range
                                        sample.fine_tune = math.max(-127, math.min(127, original_fine_tune + detune_offset))
                                        -- Update sample name to reflect new detune value
                                        local original_name = sample.name:gsub("%s*%(Unison.*$", "")
                                        local panning_label = sample.panning == 0 and "50L" or "50R"
                                        sample.name = string.format("%s (Unison %d [%d] (%s))", original_name:gsub("%(Unison.*%)%s*", ""), i - 1, sample.fine_tune, panning_label)
                                    end
                                end
                                local mode = value and "random" or "fixed"
                                renoise.app():show_status(string.format("Switched to %s detune mode for current unison instrument", mode))
                            end
                        end
                    end
            },
                vb:space{width=checkbox_spacing},
                vb:text{text="Hard Sync",width=75},
                vb:checkbox{
                    value=preferences.pakettiUnisonDetuneHardSync.value,
                    notifier=function(value)
                        preferences.pakettiUnisonDetuneHardSync.value = value
                        
                        -- Smart update: if current instrument is a unison instrument, update live
                        local song = renoise.song()
                        if song and song.selected_instrument and song.selected_instrument.name:find("Unison") then
                            local instrument = song.selected_instrument
                            if #instrument.samples >= 8 then
                                local detune_value = preferences.pakettiUnisonDetune.value
                                -- Get the original fine tune value from the first sample
                                local original_fine_tune = instrument.samples[1].fine_tune
                                
                                -- Update samples 2-8 with new detune method
                                for i = 2, 8 do
                                    local sample = instrument.samples[i]
                                    if sample then
                                        local detune_offset = 0
                                        -- Calculate detune offset based on hard sync and fluctuation settings
                                        if value then
                                            -- Hard sync: alternating -value, +value, -value, +value...
                                            detune_offset = (i % 2 == 0) and -detune_value or detune_value
                                        elseif preferences.pakettiUnisonDetuneFluctuation.value then
                                            -- Random fluctuation between -value and +value
                                            detune_offset = math.random(-detune_value, detune_value)
                                        else
                                            -- Fixed detune values distributed evenly
                                            local detune_step = detune_value / 4  -- Spread across 7 samples (2-8)
                                            local sample_offset = i - 5  -- Center around sample 5, so: -3,-2,-1,0,1,2,3
                                            detune_offset = math.floor(sample_offset * detune_step)
                                        end
                                        -- Apply offset to original fine tune, clamping to valid range
                                        sample.fine_tune = math.max(-127, math.min(127, original_fine_tune + detune_offset))
                                        -- Update sample name to reflect new detune value
                                        local original_name = sample.name:gsub("%s*%(Unison.*$", "")
                                        local panning_label = sample.panning == 0 and "50L" or "50R"
                                        sample.name = string.format("%s (Unison %d [%d] (%s))", original_name:gsub("%(Unison.*%)%s*", ""), i - 1, sample.fine_tune, panning_label)
                                    end
                                end
                                local mode = value and "hard sync" or (preferences.pakettiUnisonDetuneFluctuation.value and "random" or "fixed")
                                renoise.app():show_status(string.format("Switched to %s detune mode for current unison instrument", mode))
                            end
                        end
                    end
            },
              vb:space{width=checkbox_spacing},
              vb:text{text="Duplicate Instrument",width=120,tooltip="Copies entire instrument (plugins, AHDSR, macros) before unison-ing."},
                vb:checkbox{
                    value=preferences.pakettiUnisonDuplicateInstrument.value,
                    tooltip="Copies entire instrument (plugins, AHDSR, macros) before unison-ing.",
                    notifier=function(value)
                        preferences.pakettiUnisonDuplicateInstrument.value = value
                    end
                },
            },
          
          vb:row{
            vb:text{text="File Menu Location",width=150,style="strong",font="bold",tooltip="Choose where File-related Paketti menu entries appear. Controls whether entries are under File directly, File:Paketti submenu, or both."},
            vb:popup{items={"File","Paketti","Both"},value=preferences.pakettiFileMenuLocationMode.value,width=100,
              tooltip="Choose where File-related Paketti menu entries appear. Controls whether entries are under File directly, File:Paketti submenu, or both.",
              notifier=function(value)
                preferences.pakettiFileMenuLocationMode.value = value
                 if type(PakettiMenuApplyFileMenuLocation) == "function" then
                   PakettiMenuApplyFileMenuLocation(value)
                 end
                local labels = {"File","Paketti","Both"}
                renoise.app():show_status("Paketti File Menu Location: " .. (labels[value] or tostring(value)))
              end}
          },

          vb:text{style="strong",font="bold",text="EQ30 Behavior"},
          vb:row{
            vb:text{text="Autofocus selected EQ10",width=150},
            vb:checkbox{
              value=preferences.PakettiEQ30Autofocus.value,
              notifier=function(value)
                preferences.PakettiEQ30Autofocus.value = value
                preferences:save_as("preferences.xml")
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Minimize EQ10 devices",width=150},
            vb:checkbox{
              value=preferences.PakettiEQ30MinimizeDevices.value,
              notifier=function(value)
                preferences.PakettiEQ30MinimizeDevices.value = value
                preferences:save_as("preferences.xml")
              end
            }
          },
          
          vb:text{style="strong",font="bold",text="HyperEdit"},
          vb:row{
            vb:text{text="Auto-Fit Rows",width=150,tooltip="Automatically expand rows to show all existing automation"},
            vb:checkbox{
              value=preferences.PakettiHyperEditAutoFit.value,
              tooltip="Automatically expand rows to show all existing automation",
              notifier=function(value)
                preferences.PakettiHyperEditAutoFit.value = value
                preferences:save_as("preferences.xml")
                local mode = value and "enabled" or "disabled"
                renoise.app():show_status("HyperEdit Auto-Fit " .. mode)
              end
            }
          },
          vb:row{
            vb:text{text="Manual Row Count",width=150,tooltip="Fixed number of rows when Auto-Fit is disabled"},
            vb:popup{items={"1","2","3","4","5","6","7","8","9","10","11","12","13","14","15","16","17","18","19","20","21","22","23","24","25","26","27","28","29","30","31","32"},
              value=preferences.PakettiHyperEditManualRows.value,
              width=100,
              tooltip="Fixed number of rows when Auto-Fit is disabled",
              notifier=function(value)
                preferences.PakettiHyperEditManualRows.value = value
                preferences:save_as("preferences.xml")
                renoise.app():show_status("HyperEdit Manual Row Count set to " .. value)
              end}
          },
          
          (function()
            local panning_intensity_label = vb:text{text=tostring(preferences.PakettiGaterPanningIntensity.value) .. "%",width=50}
            return vb:row{
              vb:text{text="Paketti Gater Panning",width=150,style="strong",font="bold",tooltip="Controls panning range: 100% = full hard left/right (P00/PFF), 30% = moderate panning, 0% = center only. Live-updates current track panning."},
              vb:slider{
                min = 0,
                max = 100,
                value = preferences.PakettiGaterPanningIntensity.value,
                width=200,
                tooltip="Controls panning range: 100% = full hard left/right (P00/PFF), 30% = moderate panning, 0% = center only. Live-updates current track panning.",
                notifier=function(value)
                  value = math.floor(value)
                  local old_value = preferences.PakettiGaterPanningIntensity.value
                  preferences.PakettiGaterPanningIntensity.value = value
                  panning_intensity_label.text = tostring(value) .. "%"
                  
                  -- Live update: if current track has panning gater values, update them
                  if type(PakettiGaterUpdatePanningIntensityInPattern) == "function" then
                    PakettiGaterUpdatePanningIntensityInPattern(old_value, value)
                  end
                end
              },
              panning_intensity_label
            }
          end)(),
          
          vb:text{style="strong",font="bold",text="Groovebox 8120"},
          vb:row{
            vb:text{text="Collapse",width=150,tooltip="Default collapse state for first 8 tracks when opening Groovebox 8120"},
            vb:checkbox{
              value=preferences.PakettiGroovebox8120.Collapse.value,
              tooltip="Default collapse state for first 8 tracks when opening Groovebox 8120",
              notifier=function(value)
                preferences.PakettiGroovebox8120.Collapse.value = value
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Append Tracks & Instruments",width=150,tooltip="Safely create 8 tracks and 8 instruments when opening Groovebox 8120 for the first time"},
            vb:checkbox{
              value=preferences.PakettiGroovebox8120.AppendTracksAndInstruments.value,
              tooltip="Safely create 8 tracks and 8 instruments when opening Groovebox 8120 for the first time",
              notifier=function(value)
                preferences.PakettiGroovebox8120.AppendTracksAndInstruments.value = value
              end
            }
          },
          vb:row{
            vb:text{text="Playhead Color",width=150},
            vb:popup{
              items={"None","Orange","Purple","Black","White","Grey"},
              value=preferences.PakettiGrooveboxPlayheadColor.value,
              width=100,
              notifier=function(value)
                preferences.PakettiGrooveboxPlayheadColor.value = value
                if type(PakettiEightOneTwentyApplyPlayheadColor) == "function" then
                  PakettiEightOneTwentyApplyPlayheadColor()
                end
              end
            }
          },
          
          vb:text{style="strong",font="bold",text="MIDI Populator Settings"},
          vb:row{
            vb:text{text="Send Device Type",width=150,tooltip="Choose between Send or Multiband Send devices for Populate Sends"},
            vb:switch{
              items={"Send","Multiband Send"},
              value=preferences.pakettiMidiPopulator.sendDeviceType.value,
              width=200,
              tooltip="Choose between Send or Multiband Send devices for Populate Sends",
              notifier=function(value)
                preferences.pakettiMidiPopulator.sendDeviceType.value = value
              end
            }
          },
          vb:text{style="strong",font="bold",text="Polyend Suite Settings"},
          vb:row{
            vb:text{text="Open Slice Dialog",width=150,tooltip="Automatically open Polyend Slice Switcher dialog when loading PTI files with slices"},
            vb:checkbox{
              value=preferences.pakettiPolyendOpenDialog.value,
              tooltip="Automatically open Polyend Slice Switcher dialog when loading PTI files with slices",
              notifier=function(value) preferences.pakettiPolyendOpenDialog.value=value end
            }
          },
          
          vb:text{style="strong",font="bold",text="Automate Last Touched"},
          vb:row{
            vb:text{text="Watching Mode",width=150,tooltip="Shortcut First: Press shortcut, then move parameter. Track/Always Watching: Move parameter first, then press shortcut. Timer Mode: Move parameter, timer starts, press shortcut within timer window."},
            vb:popup{
              items={"Shortcut First (default)","Track Watching","Always Watching","Timer Mode"},
              value=preferences.pakettiAutomateLastTouched.WatchingMode.value,
              width=150,
              tooltip="Shortcut First: Press shortcut, then move parameter. Track/Always Watching: Move parameter first, then press shortcut. Timer Mode: Move parameter, timer starts, press shortcut within timer window.",
              notifier=function(value)
                preferences.pakettiAutomateLastTouched.WatchingMode.value = value
                preferences:save_as("preferences.xml")
                local mode_names = {"Shortcut First", "Track Watching", "Always Watching", "Timer Mode"}
                renoise.app():show_status("Automate Last Touched: " .. mode_names[value] .. " (restart Renoise to apply)")
              end
            }
          },
          vb:row{
            vb:text{text="Device Scope",width=150,tooltip="Selected Device: lowest performance impact. All Track/Song: higher performance impact."},
            vb:popup{
              items={"Selected Device (default)","All Track Devices","All Song Devices"},
              value=preferences.pakettiAutomateLastTouched.DeviceScope.value,
              width=150,
              tooltip="Selected Device: lowest performance impact. All Track/Song: higher performance impact.",
              notifier=function(value)
                preferences.pakettiAutomateLastTouched.DeviceScope.value = value
                preferences:save_as("preferences.xml")
                local scope_names = {"Selected Device", "All Track Devices", "All Song Devices"}
                renoise.app():show_status("Automate Last Touched Scope: " .. scope_names[value])
              end
            }
          },
          vb:row{
            vb:text{text="Auto-Open External Editor",width=150,tooltip="Automatically open VST/AU external editor when watching starts"},
            vb:checkbox{
              value=preferences.pakettiAutomateLastTouched.AutoOpenExternalEditor.value,
              tooltip="Automatically open VST/AU external editor when watching starts",
              notifier=function(value)
                preferences.pakettiAutomateLastTouched.AutoOpenExternalEditor.value = value
                preferences:save_as("preferences.xml")
              end
            },
            vb:space{width=checkbox_spacing},
            vb:text{text="Continuous Recording",width=120,tooltip="Real-time automation writing while moving parameters (requires Edit Mode)"},
            vb:checkbox{
              value=preferences.pakettiAutomateLastTouched.ContinuousRecording.value,
              tooltip="Real-time automation writing while moving parameters (requires Edit Mode)",
              notifier=function(value)
                preferences.pakettiAutomateLastTouched.ContinuousRecording.value = value
                preferences:save_as("preferences.xml")
              end
            }
          },
          vb:row{
            vb:text{text="Timer Duration (seconds)",width=150,tooltip="Timer duration for Timer Mode (1-10 seconds). When a parameter is touched, you have this many seconds to press the shortcut."},
            vb:valuebox{
              min=1,
              max=10,
              value=preferences.pakettiAutomateLastTouched.TimerDuration.value,
              width=60,
              tooltip="Timer duration for Timer Mode (1-10 seconds). When a parameter is touched, you have this many seconds to press the shortcut.",
              notifier=function(value)
                preferences.pakettiAutomateLastTouched.TimerDuration.value = value
                preferences:save_as("preferences.xml")
                renoise.app():show_status("Timer Duration set to " .. value .. " seconds")
              end
            }
          },
          
          vb:text{style="strong",font="bold",text="Large Chunk of Keyboard Shortcuts"},
          vb:row{
            vb:text{text="Jump Row Commands",width=150,tooltip="Enable 2,048 'Play at Row' keybindings and MIDI mappings (000-511). When enabled, creates 'Play at Row 000-511' commands. Warning: Significantly increases startup time."},
            vb:checkbox{
              value=preferences.PakettiJumpRowCommands.value,
              tooltip="Enable 2,048 'Play at Row' keybindings and MIDI mappings (000-511). When enabled, creates 'Play at Row 000-511' commands. Warning: Significantly increases startup time.",
              notifier=function(value)
                preferences.PakettiJumpRowCommands.value = value
                local status = value and "enabled" or "disabled"
                renoise.app():show_status("Jump Row Commands " .. status .. ".")
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Jump Forward/Backward",width=150,tooltip="Enable 1,024 'Jump Forward/Backward Within Pattern/Song' keybindings and MIDI mappings (001-128). When enabled, creates 'Jump Forward/Backward by 001-128' commands. Warning: Increases startup time."},
            vb:checkbox{
              value=preferences.PakettiJumpForwardBackwardCommands.value,
              tooltip="Enable 1,024 'Jump Forward/Backward Within Pattern/Song' keybindings and MIDI mappings (001-128). When enabled, creates 'Jump Forward/Backward by 001-128' commands. Warning: Increases startup time.",
              notifier=function(value)
                preferences.PakettiJumpForwardBackwardCommands.value = value
                local status = value and "enabled" or "disabled"
                renoise.app():show_status("Jump Forward/Backward Commands " .. status .. ".")
              end
            }
          },
          vb:row{
            vb:text{text="Trigger Pattern Line",width=150,tooltip="Enable 1,024 'Trigger Pattern Line' keybindings and MIDI mappings (001-512). When enabled, creates 'Trigger Pattern Line 001-512' commands. Default: OFF."},
            vb:checkbox{
              value=preferences.PakettiTriggerPatternLineCommands.value,
              tooltip="Enable 1,024 'Trigger Pattern Line' keybindings and MIDI mappings (001-512). When enabled, creates 'Trigger Pattern Line 001-512' commands. Default: OFF.",
              notifier=function(value)
                preferences.PakettiTriggerPatternLineCommands.value = value
                local status = value and "enabled" or "disabled"
                renoise.app():show_status("Trigger Pattern Line Commands " .. status .. ".")
              end
          },
            vb:space{width=checkbox_spacing},
            vb:text{text="Instrument Transpose",width=150,tooltip="Enable 4,338 instrument transpose controls (1,928 keybindings + 1,928 menu entries + 482 MIDI mappings). When enabled, creates all transpose controls (keybindings, menu entries, MIDI mappings). Warning: Significantly increases startup time. Default: OFF for faster startup."},
            vb:checkbox{
              value=preferences.PakettiInstrumentTransposeCommands.value,
              tooltip="Enable 4,338 instrument transpose controls (1,928 keybindings + 1,928 menu entries + 482 MIDI mappings). When enabled, creates all transpose controls (keybindings, menu entries, MIDI mappings). Warning: Significantly increases startup time. Default: OFF for faster startup.",
              notifier=function(value)
                preferences.PakettiInstrumentTransposeCommands.value = value
                local status = value and "enabled" or "disabled"
                renoise.app():show_status("Instrument Transpose Commands " .. status .. ".")
              end
            }
          },
          vb:row{
            vb:text{text="Play & Loop Pattern",width=150,tooltip="Enable 192 Play & Loop Pattern controls (64 MIDI mappings + 64 Pattern Editor keybindings + 64 Global keybindings). When enabled, creates 'Play & Loop Pattern 01-64' commands. Default: ON."},
            vb:checkbox{
              value=preferences.PakettiPlayAndLoopPatternCommands.value,
              tooltip="Enable 192 Play & Loop Pattern controls (64 MIDI mappings + 64 Pattern Editor keybindings + 64 Global keybindings). When enabled, creates 'Play & Loop Pattern 01-64' commands. Default: ON.",
              notifier=function(value)
                preferences.PakettiPlayAndLoopPatternCommands.value = value
                local status = value and "enabled" or "disabled"
                renoise.app():show_status("Play & Loop Pattern Commands " .. status .. ".")
              end
            }
          },

        }
        }
      },
      
      vb:row{
        vb:text{text="Goodies",width=150,style="strong",font="bold"},
        vb:button{text="Load Pale Green Theme",width=150,notifier=function() update_loadPaleGreenTheme_preferences() end},
        vb:button{text="Load Plaid Zap .XRNI",width=125,notifier=function() renoise.app():load_instrument("Gifts/plaidzap.xrni") end},
        vb:button{text="Load 200 Drum Machines (.zip)",width=150,notifier=function()
        renoise.app():open_url("http://www.hexawe.net/mess/200.Drum.Machines/") end}
        },

      vb:row{
        vb:text{text="Folders",width=150,style="strong",font="bold"},
        vb:button{text="Open folder to Paketti KeyBindings (macOS/Linux/Windows)",notifier=function()
          local keybindings_path = renoise.tool().bundle_path .. "KeyBindings/"
          if io.exists(keybindings_path) then
            renoise.app():open_path(keybindings_path)
          else
            renoise.app():show_warning("KeyBindings folder not found at:\n" .. keybindings_path)
          end
        end},
        vb:button{text="Reveal preferences.xml (for esaruoho@gmail.com)",notifier=function()
          preferences:save_as("preferences.xml")
          local prefs_path = renoise.tool().bundle_path .. "preferences.xml"
          if io.exists(prefs_path) then
            renoise.app():open_path(prefs_path)
            renoise.app():show_status("preferences.xml revealed — drag it into a new email to esaruoho@gmail.com")
          else
            renoise.app():show_warning("preferences.xml not found at:\n" .. prefs_path)
          end
        end},
        vb:button{text="Email preferences.xml to esaruoho",notifier=function()
          preferences:save_as("preferences.xml")
          local prefs_path = renoise.tool().bundle_path .. "preferences.xml"
          local platform = os.platform()
          local sep = (platform == "WINDOWS") and "\\" or "/"

          -- Derive Renoise's user prefs folder (where KeyBindings.xml lives)
          -- by stripping "Scripts<sep>Tools<sep><toolname><sep>" from bundle_path.
          local bundle = renoise.tool().bundle_path
          if bundle:sub(-1) == sep then bundle = bundle:sub(1, -2) end
          local renoise_root = bundle
          for i = 1, 3 do
            local pos = renoise_root:reverse():find(sep, 1, true)
            if pos then renoise_root = renoise_root:sub(1, #renoise_root - pos) end
          end
          local kb_path = renoise_root .. sep .. "KeyBindings.xml"
          local has_kb = io.exists(kb_path)

          local renoise_ver = renoise.RENOISE_VERSION or "unknown"
          local subject = "Paketti report (Renoise " .. renoise_ver .. ")"
          local body_lines = {
            "Hi Esa,",
            "",
            "Attached:",
            "  - Paketti preferences.xml",
          }
          if has_kb then
            table.insert(body_lines, "  - Renoise KeyBindings.xml")
          end
          table.insert(body_lines, "")
          table.insert(body_lines, "Renoise version: " .. renoise_ver)
          table.insert(body_lines, "OS: " .. platform)
          table.insert(body_lines, "")
          table.insert(body_lines, "Context / issue I'm seeing:")
          table.insert(body_lines, "")
          table.insert(body_lines, "")

          if platform == "MACINTOSH" and io.exists(prefs_path) then
            -- macOS: bypass mailto: entirely. AppleScript to Mail.app gives us
            -- real attachments AND avoids the URL-encoding mess where Mail
            -- shows literal %20/%0A in subject/body.
            local function esc(s) return (s:gsub("\\", "\\\\"):gsub('"', '\\"')) end
            local body_quoted = '"' .. esc(body_lines[1]) .. '"'
            for i = 2, #body_lines do
              body_quoted = body_quoted .. ' & return & "' .. esc(body_lines[i]) .. '"'
            end
            local attachment_block =
              '      make new attachment with properties {file name:(POSIX file "' .. esc(prefs_path) .. '")} at after last paragraph\n'
            if has_kb then
              attachment_block = attachment_block ..
                '      make new attachment with properties {file name:(POSIX file "' .. esc(kb_path) .. '")} at after last paragraph\n'
            end
            local script =
              'tell application "Mail"\n' ..
              '  set newMsg to make new outgoing message with properties {visible:true, subject:"' .. esc(subject) .. '", content:' .. body_quoted .. '}\n' ..
              '  tell newMsg\n' ..
              '    make new to recipient with properties {address:"esaruoho@gmail.com"}\n' ..
              '    tell content\n' ..
              attachment_block ..
              '    end tell\n' ..
              '  end tell\n' ..
              '  activate\n' ..
              'end tell\n'
            local tmpfile = os.tmpname()
            local f = io.open(tmpfile, "w")
            if f then
              f:write(script)
              f:close()
              os.execute('osascript "' .. tmpfile .. '"')
              os.remove(tmpfile)
              renoise.app():show_status("Mail.app: new message with " .. (has_kb and "preferences.xml + KeyBindings.xml" or "preferences.xml") .. " attached")
            else
              renoise.app():show_warning("Could not write AppleScript to tempfile")
            end
          elseif platform == "LINUX" and io.exists(prefs_path) then
            -- Linux: xdg-email from xdg-utils handles real attachments via the
            -- configured default mail handler. Multiple --attach is supported.
            local body_str = table.concat(body_lines, "\n")
            local cmd = 'xdg-email --utf8' ..
              ' --subject "' .. subject .. '"' ..
              ' --body "' .. body_str:gsub('"', '\\"') .. '"' ..
              ' --attach "' .. prefs_path .. '"'
            if has_kb then
              cmd = cmd .. ' --attach "' .. kb_path .. '"'
            end
            cmd = cmd .. ' esaruoho@gmail.com &'
            os.execute(cmd)
            renoise.app():show_status("xdg-email: new message with " .. (has_kb and "preferences.xml + KeyBindings.xml" or "preferences.xml") .. " attached")
          elseif platform == "WINDOWS" and io.exists(prefs_path) then
            -- Windows: try Thunderbird's -compose CLI first (real attachment).
            -- If Thunderbird isn't installed, fall back to reveal + bare mailto:.
            local has_tb = os.execute('where thunderbird >NUL 2>&1') == 0
            if has_tb then
              local body_str = table.concat(body_lines, "\n")
              -- Thunderbird -compose attachment field accepts comma-separated
              -- file:/// URLs. The outer compose CSV also uses comma, but
              -- Thunderbird parses 'attachment=' as a multi-value field.
              local attach_value = "file:///" .. prefs_path:gsub("\\", "/")
              if has_kb then
                attach_value = attach_value .. ",file:///" .. kb_path:gsub("\\", "/")
              end
              local compose_arg =
                'to=esaruoho@gmail.com,' ..
                'subject=' .. subject .. ',' ..
                'body=' .. body_str .. ',' ..
                'attachment=' .. attach_value
              os.execute('start "" thunderbird -compose "' .. compose_arg:gsub('"', '""') .. '"')
              renoise.app():show_status("Thunderbird: new message with " .. (has_kb and "preferences.xml + KeyBindings.xml" or "preferences.xml") .. " attached")
            else
              renoise.app():open_path(prefs_path)
              if has_kb then renoise.app():open_path(kb_path) end
              os.execute('start "" "mailto:esaruoho@gmail.com"')
              renoise.app():show_status("Files revealed — drag them into the new email (install Thunderbird for auto-attach)")
            end
          else
            -- File missing (shouldn't happen — just saved it above) — degrade
            -- gracefully to a bare mailto: so the user can still write.
            local url = "mailto:esaruoho@gmail.com"
            local cmd
            if platform == "MACINTOSH" then
              cmd = 'open "' .. url .. '"'
            elseif platform == "WINDOWS" then
              cmd = 'start "" "' .. url .. '"'
            else
              cmd = 'xdg-open "' .. url .. '" &'
            end
            os.execute(cmd)
            renoise.app():show_warning("preferences.xml not found at:\n" .. prefs_path)
          end
        end}
      },



      
      vb:row{
        vb:text{text="Canvas Dialog Font", width=180, style="strong"},
        vb:switch{
          width=220,
          items={"8bit", "Monospace"},
          value=(preferences.pakettiCanvasFontStyle.value=="monospace") and 2 or 1,
          notifier=function(idx)
            preferences.pakettiCanvasFontStyle.value=(idx==2) and "monospace" or "8bit"
            preferences:save_as("preferences.xml")
            renoise.app():show_status("Canvas font set to: "..preferences.pakettiCanvasFontStyle.value.." (reopen canvas dialogs to see it)")
          end
        },
        vb:text{text="(applies to every Paketti canvas dialog)"},
      },

      vb:horizontal_aligner{mode="distribute",
        vb:button{text="Open Dialog of Dialogs",width="33%",notifier=function()
          pakettiDialogOfDialogsToggle()
        end},
        vb:button{text="OK",width="33%",notifier=function() 
          preferences:save_as("preferences.xml")
          dialog:close() 
        end},
        vb:button{text="Cancel",width="33%",notifier=function() dialog:close() end}
      }
    }
    
    
    -- Create simple keyhandler for preferences dialog
    local keyhandler = create_keyhandler_for_dialog(
      function() return dialog end,
      function(value) dialog = value end
    )
    
    -- Preferences dialog restored to stable layout (dynamic filtering disabled due to ViewBuilder limitations)
    
    dialog = renoise.app():show_custom_dialog("Paketti Preferences", dialog_content, keyhandler)
    
    -- Set focus to Renoise after dialog opens for key capture
    renoise.app().window.active_middle_frame = renoise.app().window.active_middle_frame
end

-- Global counters for registrations (populated during startup)
PakettiRegistrationCounts = {
  menus = 0,
  menus_enabled = 0,
  menus_disabled = 0,
  keybindings = 0,
  keybindings_enabled = 0,
  keybindings_disabled = 0,
  midi_mappings = 0,
  midi_mappings_enabled = 0,
  midi_mappings_disabled = 0
}

-- Function to count registrations by scanning source files
function PakettiCountRegistrations()
  local bundle_path = renoise.tool().bundle_path
  local counts = {
    menus = 0,
    menus_commented = 0,
    keybindings = 0,
    keybindings_commented = 0,
    midi_mappings = 0,
    midi_mappings_commented = 0
  }
  
  -- Get all .lua files using the global helper function
  local lua_files = PakettiGetAllLuaFiles()
  
  for _, lua_file in ipairs(lua_files) do
    local file_path = bundle_path .. lua_file .. ".lua"
    local file = io.open(file_path, "r")
    
    if file then
      for line in file:lines() do
        -- Trim leading whitespace for checking
        local trimmed = line:match("^%s*(.-)%s*$")
        local is_commented = trimmed:match("^%-%-") ~= nil
        
        -- Count add_menu_entry
        if line:match("add_menu_entry") then
          if is_commented then
            counts.menus_commented = counts.menus_commented + 1
          else
            counts.menus = counts.menus + 1
          end
        end
        
        -- Count add_keybinding
        if line:match("add_keybinding") then
          if is_commented then
            counts.keybindings_commented = counts.keybindings_commented + 1
          else
            counts.keybindings = counts.keybindings + 1
          end
        end
        
        -- Count add_midi_mapping
        if line:match("add_midi_mapping") then
          if is_commented then
            counts.midi_mappings_commented = counts.midi_mappings_commented + 1
          else
            counts.midi_mappings = counts.midi_mappings + 1
          end
        end
      end
      file:close()
    end
  end
  
  return counts
end

-- Function to calculate enabled/disabled counts based on preferences
-- Canonical list of menu-context categories shown in the Paketti Menu Configuration
-- dialog. Each maps a user-facing label to its pakettiMenuConfig preference key.
-- PakettiMenuContextPrefKey() in this file must map every Renoise menu-context
-- prefix to one of these keys for the toggle to actually gate registration.
-- Add a new entry here AND a matching branch in PakettiMenuContextPrefKey() AND a
-- default in the pakettiMenuConfig preferences block to expose a new context toggle.
-- `apply` (optional) is the NAME of a global PakettiMenuApply* function, resolved
-- via _G[...] at dialog-build time (these functions live in PakettiMenuConfig.lua,
-- which loads AFTER this file, so they can't be referenced directly here). When
-- present it lets the checkbox apply live; when absent the toggle takes effect on
-- the next Renoise restart (which the registration gate honors regardless).
PakettiMenuConfigCategoryList = {
  {label = "Global Paketti Gadgets",              key = "PakettiGadgets"},
  {label = "eSpeak",                              key = "eSpeak"},
  {label = "Track Automation",                    key = "Automation",             apply = "PakettiMenuApplyAutomationMenus"},
  {label = "Disk Browser Files",                  key = "DiskBrowserFiles",        apply = "PakettiMenuApplyDiskBrowserFilesMenus"},
  {label = "DSP Chain",                           key = "TrackDSPChain"},
  {label = "DSP Device",                          key = "TrackDSPDevice",          apply = "PakettiMenuApplyTrackDSPDeviceMenus"},
  {label = "DSP Device Automation",               key = "DSPDeviceAutomation"},
  {label = "Instrument Box",                      key = "InstrumentBox",           apply = "PakettiMenuApplyInstrumentBoxMenus"},
  {label = "Main Menu: File",                     key = "MainMenuFile"},
  {label = "Main Menu: Edit",                     key = "MainMenuEdit"},
  {label = "Main Menu: Help",                     key = "MainMenuHelp"},
  {label = "Main Menu: Options",                  key = "MainMenuOptions"},
  {label = "Main Menu: Song",                     key = "MainMenuSong"},
  {label = "Main Menu: Tools",                    key = "MainMenuTools"},
  {label = "Main Menu: View",                     key = "MainMenuView"},
  {label = "Mixer",                               key = "Mixer",                   apply = "PakettiMenuApplyMixerMenus"},
  {label = "Pattern Editor",                      key = "PatternEditor",           apply = "PakettiMenuApplyPatternEditorMenus"},
  {label = "Pattern Matrix",                      key = "PatternMatrix",           apply = "PakettiMenuApplyPatternMatrixMenus"},
  {label = "Pattern Sequencer",                   key = "PatternSequencer",        apply = "PakettiMenuApplyPatternSequencerMenus"},
  {label = "Phrase Editor",                       key = "PhraseEditor",            apply = "PakettiMenuApplyPhraseEditorMenus"},
  {label = "Phrase Grid",                         key = "PhraseGrid"},
  {label = "Phrase Mappings",                     key = "PhraseMappings"},
  {label = "Sample Editor",                       key = "SampleEditor",            apply = "PakettiMenuApplySampleEditorMenus"},
  {label = "Sample Editor Ruler",                 key = "SampleEditorRuler"},
  {label = "Sample FX Mixer",                     key = "SampleFXMixer"},
  {label = "Sample Keyzone",                      key = "SampleKeyzone",           apply = "PakettiMenuApplySampleKeyzoneMenus"},
  {label = "Sample Modulation Matrix",            key = "SampleModulationMatrix"},
  {label = "Sample Navigator",                    key = "SampleNavigator",         apply = "PakettiMenuApplySampleNavigatorMenus"},
  {label = "Track Automation List",              key = "TrackAutomationList"},
}

PakettiKnownRenoiseMenuContexts = {
  "Window Menu", 
  "Main Menu:File", --this is in use
  "Main Menu:Edit", 
  "Main Menu:View", --this is in use
  "Main Menu:Options", --this is in use
  "Main Menu:Tools", --this is in use
  "Main Menu:Song", --this is in use 
  "Main Menu:Help", --this is in use
  "Scripting Menu:File", --can try this i guess but for what?
  "Scripting Menu:Tools",
  "Disk Browser Directories", --not sure the differentiation between this
  "Disk Browser Files", --and this
  "Instrument Box", --this is in use
  "Pattern Sequencer", --this is in use
  "Pattern Editor", --this is in use
  "Pattern Matrix", --this is in use
  "Pattern Matrix Header", -- i just discovered this? use ut it for somethin
  "Phrase Editor",
  "Phrase Mappings",
  "Phrase Grid",
  "Sample Navigator", --this is in use
  "Sample Editor", -- this is in use
  "Sample Editor Ruler", --this is in use
  "Sample Editor Slice Markers", -- just discovered
  "Sample List", 
  "Sample Mappings",
  "Sample FX Mixer",
  "Sample Modulation Matrix",
  "Mixer",
  "Track Automation",
  "Track Automation List",
  "DSP Chain",
  "DSP Chain List",
  "DSP Device",
  "DSP Device Header",
  "DSP Device Automation",
  "Modulation Set",
  "Modulation Set List",
}

-- Returns a flat array of every menu-context preference key from the canonical list.
function PakettiMenuConfigCategoryKeys()
  local keys = {}
  for _, cat in ipairs(PakettiMenuConfigCategoryList) do
    keys[#keys + 1] = cat.key
  end
  return keys
end

function PakettiCalculateEnabledCounts()
  local counts = PakettiCountRegistrations()

  -- Calculate enabled menus based on category preferences
  local menu_categories_enabled = 0
  local category_keys = PakettiMenuConfigCategoryKeys()
  local menu_categories_total = #category_keys -- Total number of menu categories

  for _, key in ipairs(category_keys) do
    if preferences.pakettiMenuConfig[key] and preferences.pakettiMenuConfig[key].value then
      menu_categories_enabled = menu_categories_enabled + 1
    end
  end
  
  -- Store counts
  PakettiRegistrationCounts.menus = counts.menus
  PakettiRegistrationCounts.keybindings = counts.keybindings
  PakettiRegistrationCounts.midi_mappings = counts.midi_mappings
  
  -- For master toggles
  if preferences.pakettiMenuConfig.MasterMenusEnabled and preferences.pakettiMenuConfig.MasterMenusEnabled.value then
    PakettiRegistrationCounts.menus_enabled = counts.menus
    PakettiRegistrationCounts.menus_disabled = 0
  else
    PakettiRegistrationCounts.menus_enabled = 0
    PakettiRegistrationCounts.menus_disabled = counts.menus
  end
  
  if preferences.pakettiMenuConfig.MasterKeybindingsEnabled and preferences.pakettiMenuConfig.MasterKeybindingsEnabled.value then
    PakettiRegistrationCounts.keybindings_enabled = counts.keybindings
    PakettiRegistrationCounts.keybindings_disabled = 0
  else
    PakettiRegistrationCounts.keybindings_enabled = 0
    PakettiRegistrationCounts.keybindings_disabled = counts.keybindings
  end
  
  if preferences.pakettiMenuConfig.MasterMidiMappingsEnabled and preferences.pakettiMenuConfig.MasterMidiMappingsEnabled.value then
    PakettiRegistrationCounts.midi_mappings_enabled = counts.midi_mappings
    PakettiRegistrationCounts.midi_mappings_disabled = 0
  else
    PakettiRegistrationCounts.midi_mappings_enabled = 0
    PakettiRegistrationCounts.midi_mappings_disabled = counts.midi_mappings
  end
  
  return PakettiRegistrationCounts
end

local menu_config_dialog = nil
local menu_config_dialog_content = nil

function pakettiMenuConfigDialog()
  if menu_config_dialog and menu_config_dialog.visible then
    menu_config_dialog_content = nil
    menu_config_dialog:close()
    return
  end

  -- Per-context entry counts tallied at startup as entries passed the registration
  -- gate (PakettiShouldRegisterMenuEntry), so concatenated/loop-generated names are
  -- counted with their real resolved context, not missed like a text scan would.
  local cat_counts = PakettiMenuEntryContextTally or { __total = 0, __uncategorized = 0 }

  -- label carries the count; status uses the bare label so messages stay clean.
  local function create_menu_checkbox(label, preference_key, width, count)
    local shown = string.format("%s (%d)", label, count or 0)
    return vb:row{
      vb:checkbox{
        value = preferences.pakettiMenuConfig[preference_key].value,
        notifier = function(value)
          preferences.pakettiMenuConfig[preference_key].value = value
          preferences:save_as("preferences.xml")
          renoise.app():show_status(label .. (value and " enabled" or " disabled") ..
            " - restart Renoise for the change to take effect.")
        end
      },
      vb:text{text = shown, width = width or 280}
    }
  end

  -- Close + reopen so checkbox states and the header total reflect a bulk change.
  local function refresh_menu_config_dialog()
    if menu_config_dialog and menu_config_dialog.visible then
      menu_config_dialog_content = nil
      menu_config_dialog:close()
      menu_config_dialog = nil
    end
    pakettiMenuConfigDialog()
  end

  local function enable_all_menus()
    for _, key in ipairs(PakettiMenuConfigCategoryKeys()) do
      if preferences.pakettiMenuConfig[key] then preferences.pakettiMenuConfig[key].value = true end
    end
    preferences.pakettiMenuConfig.MasterMenusEnabled.value = true
    preferences:save_as("preferences.xml")
    renoise.app():show_status(string.format("All %d menu entries enabled. Restart Renoise for changes to take effect.", cat_counts.__total))
    refresh_menu_config_dialog()
  end

  local function disable_all_menus()
    for _, key in ipairs(PakettiMenuConfigCategoryKeys()) do
      if preferences.pakettiMenuConfig[key] then preferences.pakettiMenuConfig[key].value = false end
    end
    preferences.pakettiMenuConfig.MasterMenusEnabled.value = false
    preferences:save_as("preferences.xml")
    renoise.app():show_status(string.format("All %d menu entries disabled. Restart Renoise for changes to take effect.", cat_counts.__total))
    refresh_menu_config_dialog()
  end

  -- Build the checkbox rows from the canonical category list, sorted alphabetically.
  local sorted_categories = {}
  for _, cat in ipairs(PakettiMenuConfigCategoryList) do
    sorted_categories[#sorted_categories + 1] = cat
  end
  table.sort(sorted_categories, function(a, b)
    local a_main_menu = a.label:match("^Main Menu:") ~= nil
    local b_main_menu = b.label:match("^Main Menu:") ~= nil
    if a_main_menu ~= b_main_menu then return a_main_menu end
    if a.key == "PakettiGadgets" then return true end
    if b.key == "PakettiGadgets" then return false end
    return a.label:lower() < b.label:lower()
  end)

  menu_config_dialog_content = vb:column{
    margin = 10,
    spacing = 5,
    vb:text{
      text = string.format("Menu Entries: %d total across %d categories (counted at startup).",
        cat_counts.__total, #sorted_categories),
      font = "bold"
    },
    vb:text{
      text = "Tick a category to register its entries; untick to leave them out. Takes effect after a Renoise restart.",
    },
    vb:space{height = 5}
  }

  -- Two-column layout so the (now larger) list stays a reasonable height.
  local half = math.ceil(#sorted_categories / 2)
  local col1 = vb:column{spacing = 4}
  local col2 = vb:column{spacing = 4}
  for i, cat in ipairs(sorted_categories) do
    local target = (i <= half) and col1 or col2
    target:add_child(create_menu_checkbox(cat.label, cat.key, 280, cat_counts[cat.key] or 0))
  end
  menu_config_dialog_content:add_child(vb:row{spacing = 20, col1, col2})

  local unmapped_contexts = PakettiMenuConfigUnmappedRenoiseContexts()
  if #unmapped_contexts > 0 then
    menu_config_dialog_content:add_child(vb:space{height = 5})
    menu_config_dialog_content:add_child(vb:text{
      text = "Renoise menu contexts not mapped by Paketti Menu Configuration:",
      font = "bold"
    })

    local unmapped_grid = vb:column{spacing = 2}
    for i = 1, #unmapped_contexts, 3 do
      unmapped_grid:add_child(vb:row{
        spacing = 12,
        vb:text{text = unmapped_contexts[i] or "", width = 180},
        vb:text{text = unmapped_contexts[i + 1] or "", width = 180},
        vb:text{text = unmapped_contexts[i + 2] or "", width = 180}
      })
    end
    menu_config_dialog_content:add_child(unmapped_grid)
  end

  menu_config_dialog_content:add_child(vb:space{height = 5})
  menu_config_dialog_content:add_child(vb:horizontal_aligner{
    mode = "justify",
    vb:button{
      text = string.format("Enable All Menus (%d)", cat_counts.__total),
      width = 200,
      notifier = enable_all_menus
    },
    vb:button{
      text = string.format("Disable All Menus (%d)", cat_counts.__total),
      width = 200,
      notifier = disable_all_menus
    }
  })

  menu_config_dialog_content:add_child(vb:space{height = 5})
  menu_config_dialog_content:add_child(vb:button{
    text = "Remember to Restart Renoise!",
    width = 410,
    height = 30,
    pressed = function()
      if menu_config_dialog and menu_config_dialog.visible then
        menu_config_dialog_content = nil
        menu_config_dialog:close()
        menu_config_dialog = nil
      end
      renoise.app():show_status("Remember to restart Renoise for menu changes to take effect!")
    end
  })

  menu_config_dialog = renoise.app():show_custom_dialog("Paketti Menu Configuration",menu_config_dialog_content,my_keyhandler_func)
  
  renoise.app().window.active_middle_frame = renoise.app().window.active_middle_frame
end

-- Paketti Deactivator Dialog - comprehensive registration management
local paketti_deactivator_dialog = nil
local paketti_deactivator_dialog_content = nil

function PakettiDeactivatorDialog()
  if paketti_deactivator_dialog and paketti_deactivator_dialog.visible then
    paketti_deactivator_dialog_content = nil
    paketti_deactivator_dialog:close()
    paketti_deactivator_dialog = nil
    return
  end

  -- Calculate current counts
  local counts = PakettiCalculateEnabledCounts()
  local raw_counts = PakettiCountRegistrations()
  
  local function create_master_checkbox(label, preference_key, width)
    return vb:row{
      vb:checkbox{
        value = preferences.pakettiMenuConfig[preference_key].value,
        notifier = function(value)
          preferences.pakettiMenuConfig[preference_key].value = value
          preferences:save_as("preferences.xml")
        end
      },
      vb:text{text = label, width = width or 250, font = "bold"}
    }
  end

  local function enable_all_registrations()
    preferences.pakettiMenuConfig.MasterMenusEnabled.value = true
    preferences.pakettiMenuConfig.MasterKeybindingsEnabled.value = true
    preferences.pakettiMenuConfig.MasterMidiMappingsEnabled.value = true
    local category_keys = PakettiMenuConfigCategoryKeys()
    for _, key in ipairs(category_keys) do
      if preferences.pakettiMenuConfig[key] then
        preferences.pakettiMenuConfig[key].value = true
      end
    end
    preferences:save_as("preferences.xml")
    renoise.app():show_status("All registrations enabled. Restart Renoise for changes to take effect.")
  end

  local function disable_all_registrations()
    preferences.pakettiMenuConfig.MasterMenusEnabled.value = false
    preferences.pakettiMenuConfig.MasterKeybindingsEnabled.value = false
    preferences.pakettiMenuConfig.MasterMidiMappingsEnabled.value = false
    local category_keys = PakettiMenuConfigCategoryKeys()
    for _, key in ipairs(category_keys) do
      if preferences.pakettiMenuConfig[key] then
        preferences.pakettiMenuConfig[key].value = false
      end
    end
    preferences:save_as("preferences.xml")
    renoise.app():show_status("All registrations disabled. Restart Renoise for changes to take effect.")
  end

  paketti_deactivator_dialog_content = vb:column{
    margin = 10,
    spacing = 5,
    
    -- Header
    vb:text{
      text = "Paketti Deactivator",
      font = "big",
      style = "strong"
    },
    
    vb:space{height = 5},
    
    -- Counts summary
    vb:column{
      style = "group",
      margin = 5,
      
      vb:text{text = "Registration Counts (from source files):", font = "bold"},
      vb:space{height = 3},
      vb:text{text = string.format("Menu Entries: %d total", raw_counts.menus)},
      vb:text{text = string.format("Keybindings: %d total", raw_counts.keybindings)},
      vb:text{text = string.format("MIDI Mappings: %d total", raw_counts.midi_mappings)},
      vb:space{height = 3},
      vb:text{text = string.format("(Commented out: Menus=%d, Keys=%d, MIDI=%d)", 
        raw_counts.menus_commented, raw_counts.keybindings_commented, raw_counts.midi_mappings_commented),
        font = "italic"
      }
    },
    
    vb:space{height = 10},
    
    -- Master toggles section
    vb:column{
      style = "group",
      margin = 5,
      
      vb:text{text = "Master Toggles (require Renoise restart):", font = "bold"},
      vb:space{height = 5},
      create_master_checkbox("Enable ALL Menu Entries", "MasterMenusEnabled", 250),
      create_master_checkbox("Enable ALL Keybindings", "MasterKeybindingsEnabled", 250),
      create_master_checkbox("Enable ALL MIDI Mappings", "MasterMidiMappingsEnabled", 250),
      
      vb:space{height = 5},
      
      vb:horizontal_aligner{
        mode = "justify",
        vb:button{
          text = "Enable All",
          width = 100,
          notifier = enable_all_registrations
        },
        vb:button{
          text = "Disable All",
          width = 100,
          notifier = disable_all_registrations
        }
      }
    },
    
    vb:space{height = 10},
    
    -- Per-context menu category toggles live in the dedicated "Paketti Menu
    -- Configuration" dialog (Main Menu -> Options) — they used to be duplicated
    -- here, but that one owns the per-context menu on/off now. This Deactivator keeps
    -- the cross-cutting master toggles + import hooks. Link across to it so both
    -- are reachable from one place.
    vb:column{
      style = "group",
      margin = 5,

      vb:text{text = "Menu Entry Categories:", font = "bold"},
      vb:space{height = 3},
      vb:text{text = "Per-context menu on/off lives in Paketti Menu Configuration (Main Menu -> Options)."},
      vb:space{height = 5},
      vb:button{
        text = "Open Paketti Menu Configuration...",
        width = 250,
        notifier = function() pakettiMenuConfigDialog() end
      }
    },

    vb:space{height = 10},

    -- Import Hooks section
    vb:column{
      style = "group",
      margin = 5,
      
      vb:text{text = "Import Hooks (require Renoise restart):", font = "bold"},
      vb:space{height = 5},
      
      -- Master toggle
      vb:row{
        vb:checkbox{
          value = preferences.pakettiImportHooksEnabled.value,
          notifier = function(value)
            preferences.pakettiImportHooksEnabled.value = value
            preferences:save_as("preferences.xml")
          end
        },
        vb:text{text = "Enable ALL Import Hooks (Master)", width = 250, font = "bold"}
      },
      
      vb:space{height = 5},
      
      vb:row{
        spacing = 20,
        -- Column 1
        vb:column{
          vb:row{vb:checkbox{value = preferences.pakettiImportREX.value, notifier = function(v) preferences.pakettiImportREX.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "REX (.rex)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportRX2.value, notifier = function(v) preferences.pakettiImportRX2.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "RX2 (.rx2)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiRX2NativeDecoder.value, notifier = function(v) preferences.pakettiRX2NativeDecoder.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "..RX2: decode in Lua", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiRX2DebugDialog.value, notifier = function(v) preferences.pakettiRX2DebugDialog.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "RX2 Debug Dialog", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportIFF.value, notifier = function(v) preferences.pakettiImportIFF.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "IFF (.iff, .8svx)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportSF2.value, notifier = function(v) preferences.pakettiImportSF2.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "SF2 (.sf2)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportITI.value, notifier = function(v) preferences.pakettiImportITI.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "ITI (.iti)", width = 140}}
        },
        -- Column 2
        vb:column{
          vb:row{vb:checkbox{value = preferences.pakettiImportOT.value, notifier = function(v) preferences.pakettiImportOT.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "OT (.ot)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportWT.value, notifier = function(v) preferences.pakettiImportWT.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "WT (.wt)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportSTRD.value, notifier = function(v) preferences.pakettiImportSTRD.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "STRD (.strd, .work)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportPTI.value, notifier = function(v) preferences.pakettiImportPTI.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "PTI/MTI (.pti, .mti)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportMTP.value, notifier = function(v) preferences.pakettiImportMTP.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "MTP/MT (.mtp, .mt)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportAbleton.value, notifier = function(v) preferences.pakettiImportAbleton.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Ableton (.adv/.adg/.als)", width = 140}}
        },
        -- Column 3
        vb:column{
          vb:row{vb:checkbox{value = preferences.pakettiImportMID.value, notifier = function(v) preferences.pakettiImportMID.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "MIDI (.mid)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportTXT.value, notifier = function(v) preferences.pakettiImportTXT.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "TXT (.txt)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportImage.value, notifier = function(v) preferences.pakettiImportImage.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Image (.png, .jpg...)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportCSV.value, notifier = function(v) preferences.pakettiImportCSV.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "CSV (.csv)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportEXE.value, notifier = function(v) preferences.pakettiImportEXE.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Raw (.exe, .dll...)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportDWVW.value, notifier = function(v) preferences.pakettiImportDWVW.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "DWVW (.c01, .dwvw)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportKSF.value, notifier = function(v) preferences.pakettiImportKSF.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Korg (.ksf)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportKMP.value, notifier = function(v) preferences.pakettiImportKMP.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Korg (.kmp)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportKSC.value, notifier = function(v) preferences.pakettiImportKSC.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Korg (.ksc)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportSXT.value, notifier = function(v) preferences.pakettiImportSXT.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Reason NN-XT (.sxt)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportMV0.value, notifier = function(v) preferences.pakettiImportMV0.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Roland MV (.mv0)", width = 140}},
          vb:row{vb:checkbox{value = preferences.pakettiImportAkai.value, notifier = function(v) preferences.pakettiImportAkai.value = v preferences:save_as("preferences.xml") end}, vb:text{text = "Akai (.s/.snd/.akp/.p/.pgm)", width = 140}}
        }
      },
      
      vb:space{height = 5},
      
      vb:horizontal_aligner{
        mode = "justify",
        vb:button{
          text = "Enable All Hooks",
          width = 120,
          notifier = function()
            preferences.pakettiImportHooksEnabled.value = true
            preferences.pakettiImportREX.value = true
            preferences.pakettiImportRX2.value = true
            preferences.pakettiImportIFF.value = true
            preferences.pakettiImportSF2.value = true
            preferences.pakettiImportITI.value = true
            preferences.pakettiImportOT.value = true
            preferences.pakettiImportWT.value = true
            preferences.pakettiImportSTRD.value = true
            preferences.pakettiImportPTI.value = true
            preferences.pakettiImportMTP.value = true
            preferences.pakettiImportMID.value = true
            preferences.pakettiImportTXT.value = true
            preferences.pakettiImportImage.value = true
            preferences.pakettiImportCSV.value = true
            preferences.pakettiImportEXE.value = true
            preferences.pakettiImportDWVW.value = true
            preferences:save_as("preferences.xml")
            renoise.app():show_status("All import hooks enabled. Restart Renoise for changes to take effect.")
            -- Refresh dialog
            if paketti_deactivator_dialog then
              paketti_deactivator_dialog:close()
              paketti_deactivator_dialog = nil
              paketti_deactivator_dialog_content = nil
            end
            PakettiDeactivatorDialog()
          end
        },
        vb:button{
          text = "Disable All Hooks",
          width = 120,
          notifier = function()
            preferences.pakettiImportHooksEnabled.value = false
            preferences.pakettiImportREX.value = false
            preferences.pakettiImportRX2.value = false
            preferences.pakettiImportIFF.value = false
            preferences.pakettiImportSF2.value = false
            preferences.pakettiImportITI.value = false
            preferences.pakettiImportOT.value = false
            preferences.pakettiImportWT.value = false
            preferences.pakettiImportSTRD.value = false
            preferences.pakettiImportPTI.value = false
            preferences.pakettiImportMTP.value = false
            preferences.pakettiImportMID.value = false
            preferences.pakettiImportTXT.value = false
            preferences.pakettiImportImage.value = false
            preferences.pakettiImportCSV.value = false
            preferences.pakettiImportEXE.value = false
            preferences.pakettiImportDWVW.value = false
            preferences:save_as("preferences.xml")
            renoise.app():show_status("All import hooks disabled. Restart Renoise for changes to take effect.")
            -- Refresh dialog
            if paketti_deactivator_dialog then
              paketti_deactivator_dialog:close()
              paketti_deactivator_dialog = nil
              paketti_deactivator_dialog_content = nil
            end
            PakettiDeactivatorDialog()
          end
        }
      }
    },
    
    vb:space{height = 10},
    
    -- Warning text
    vb:text{
      text = "Note: Changes will only take effect after Renoise has been restarted.",
      font = "bold"
    },
    
    vb:space{height = 10},
    
    -- Buttons
    vb:horizontal_aligner{
      mode = "center",
      spacing = 10,
      
      vb:button{
        text = "Refresh Counts",
        width = 100,
        notifier = function()
          -- Close and reopen dialog to refresh
          if paketti_deactivator_dialog then
            paketti_deactivator_dialog:close()
            paketti_deactivator_dialog = nil
            paketti_deactivator_dialog_content = nil
          end
          PakettiDeactivatorDialog()
        end
      },
      
      vb:button{
        text = "Close",
        width = 100,
        notifier = function()
          if paketti_deactivator_dialog then
            paketti_deactivator_dialog:close()
            paketti_deactivator_dialog = nil
            paketti_deactivator_dialog_content = nil
          end
        end
      }
    }
  }

  -- Create keyhandler
  local keyhandler = function(dialog, key)
    local closer = preferences.pakettiDialogClose.value
    if key.modifiers == "" and key.name == closer then
      dialog:close()
      paketti_deactivator_dialog = nil
      paketti_deactivator_dialog_content = nil
      return nil
    end
    return key
  end

  paketti_deactivator_dialog = renoise.app():show_custom_dialog("Paketti Deactivator", paketti_deactivator_dialog_content, keyhandler)
  
  renoise.app().window.active_middle_frame = renoise.app().window.active_middle_frame
end

-- Add menu entries and keybindings for Paketti Deactivator
renoise.tool():add_menu_entry{name = "Main Menu:Tools:Paketti:!Preferences:Paketti Deactivator...", invoke = PakettiDeactivatorDialog}
renoise.tool():add_keybinding{name = "Global:Paketti:Paketti Deactivator...", invoke = PakettiDeactivatorDialog}

function on_sample_count_change()
    if not preferences._0G01_Loader.value then return end
    local song=renoise.song()
    if not song or #song.tracks == 0 or song.selected_track.type ~= renoise.Track.TRACK_TYPE_SEQUENCER then return end

    local selected_track_index = song.selected_track_index
    local new_track_idx = selected_track_index + 1

    song:insert_track_at(new_track_idx)
    local line = song.patterns[song.selected_pattern_index].tracks[new_track_idx]:line(1)
    song.selected_track_index = new_track_idx
    line.note_columns[1].note_string = "C-4"
    line.note_columns[1].instrument_value = song.selected_instrument_index - 1
    line.effect_columns[1].number_string = "0G"
    line.effect_columns[1].amount_value = 01
end

function manage_sample_count_observer(attach)
    local song=renoise.song()
    local instr = song.selected_instrument
    if attach then
        if not instr.samples_observable:has_notifier(on_sample_count_change) then
            instr.samples_observable:add_notifier(on_sample_count_change)
        end
    else
        if instr.samples_observable:has_notifier(on_sample_count_change) then
            instr.samples_observable:remove_notifier(on_sample_count_change)
        end
    end
end

function Paketti0G01LoaderToggle()
    preferences._0G01_Loader.value = not preferences._0G01_Loader.value
    manage_sample_count_observer(preferences._0G01_Loader.value)
    renoise.app():show_status("0G01 Loader: " .. (preferences._0G01_Loader.value and "Enabled" or "Disabled"))
end

-- Update File vs File:Paketti menu entry visibility/location based on preference
-- moved to PakettiMenuConfig.lua as a global

-- Track if initialization has run
local initialize_tool_has_run = false

function initialize_tool()
    -- Only run once, then remove self from idle observable
    if initialize_tool_has_run then
        -- Remove self from idle observable if still attached
        if renoise.tool().app_idle_observable:has_notifier(initialize_tool) then
            renoise.tool().app_idle_observable:remove_notifier(initialize_tool)
        end
        return
    end
    
    -- Check if song is available yet
    if not pcall(renoise.song) then
        return  -- Song not ready yet, wait for next idle tick
    end
    
    -- Run initialization
    manage_sample_count_observer(preferences._0G01_Loader.value)
    pakettiFrameCalculatorInitializeLiveUpdate()
    
    -- Mark as done and remove self from idle observable
    initialize_tool_has_run = true
    if renoise.tool().app_idle_observable:has_notifier(initialize_tool) then
        renoise.tool().app_idle_observable:remove_notifier(initialize_tool)
    end
end

function safe_initialize()
    if not renoise.tool().app_idle_observable:has_notifier(initialize_tool) then
        renoise.tool().app_idle_observable:add_notifier(initialize_tool)
    end
    load_Pakettipreferences()
    initialize_filter_index() -- Ensure the filter index is initialized
end

function load_Pakettipreferences()
    print("[Paketti] load_Pakettipreferences() called")
    if io.exists("preferences.xml") then
        preferences:load_from("preferences.xml")
        print("[Paketti] Loaded preferences.xml")
        print("[Paketti] pakettiDefaultXRNI from file: " .. tostring(preferences.pakettiDefaultXRNI.value))
        print("[Paketti] pakettiDefaultDrumkitXRNI from file: " .. tostring(preferences.pakettiDefaultDrumkitXRNI.value))
        local bundle_path = renoise.tool().bundle_path

        -- Helper to check if file exists
        local function file_exists(path)
            local f = io.open(path, "r")
            if f then f:close() return true end
            return false
        end

        -- For pakettiDefaultXRNI: only fix if file doesn't exist
        -- This allows external paths (outside bundle) to be preserved
        local xrni_path = preferences.pakettiDefaultXRNI.value
        print("[Paketti] Checking if XRNI exists: " .. tostring(xrni_path))
        if not file_exists(xrni_path) then
            print("[Paketti] XRNI file does NOT exist, attempting to fix path")
            -- File doesn't exist - try version-aware resolver
            local filename = xrni_path:match("[^/\\]+$") or "12st_Pitchbend.xrni"
            local versioned_path = pakettiGetVersionedPresetPath(filename)
            print("[Paketti] Trying versioned path: " .. versioned_path)
            if file_exists(versioned_path) then
                preferences.pakettiDefaultXRNI.value = versioned_path
                print("[Paketti] Found via versioned resolver, set to: " .. versioned_path)
            else
                -- Ultimate fallback to default
                preferences.pakettiDefaultXRNI.value = pakettiGetVersionedPresetPath("12st_Pitchbend.xrni")
                print("[Paketti] Fallback to default: " .. preferences.pakettiDefaultXRNI.value)
            end
        else
            print("[Paketti] XRNI file exists, keeping path: " .. xrni_path)
        end

        -- Same logic for pakettiDefaultDrumkitXRNI
        local drumkit_path = preferences.pakettiDefaultDrumkitXRNI.value
        print("[Paketti] Checking if Drumkit XRNI exists: " .. tostring(drumkit_path))
        if not file_exists(drumkit_path) then
            print("[Paketti] Drumkit XRNI file does NOT exist, attempting to fix path")
            local filename = drumkit_path:match("[^/\\]+$") or "12st_Pitchbend_Drumkit_C0.xrni"
            local versioned_path = pakettiGetVersionedPresetPath(filename)
            print("[Paketti] Trying versioned path: " .. versioned_path)
            if file_exists(versioned_path) then
                preferences.pakettiDefaultDrumkitXRNI.value = versioned_path
                print("[Paketti] Found via versioned resolver, set to: " .. versioned_path)
            else
                preferences.pakettiDefaultDrumkitXRNI.value = pakettiGetVersionedPresetPath("12st_Pitchbend_Drumkit_C0.xrni")
                print("[Paketti] Fallback to default: " .. preferences.pakettiDefaultDrumkitXRNI.value)
            end
        else
            print("[Paketti] Drumkit XRNI file exists, keeping path: " .. drumkit_path)
        end

        -- Save the corrected paths only if changes were made
        preferences:save_as("preferences.xml")
        print("[Paketti] Saved preferences.xml")
        print("[Paketti] Final pakettiDefaultXRNI: " .. tostring(preferences.pakettiDefaultXRNI.value))
        print("[Paketti] Final pakettiDefaultDrumkitXRNI: " .. tostring(preferences.pakettiDefaultDrumkitXRNI.value))
    else
        print("[Paketti] preferences.xml does not exist")
    end
end

function update_loadPaleGreenTheme_preferences() renoise.app():load_theme("Themes/Lackluster - Pale Green Renoise Theme.xrnc") end

-- Function to check if sample editor is visible

-- ============================================================================
-- HELPER FUNCTIONS FOR CONDITIONAL REGISTRATION
-- These allow modules to check master toggles before registering
-- ============================================================================

-- Check if keybindings should be registered
function PakettiShouldRegisterKeybindings()
  if preferences and preferences.pakettiMenuConfig and preferences.pakettiMenuConfig.MasterKeybindingsEnabled then
    return preferences.pakettiMenuConfig.MasterKeybindingsEnabled.value
  end
  return true -- Default to enabled if preferences not loaded yet
end

-- Check if MIDI mappings should be registered
function PakettiShouldRegisterMidiMappings()
  if preferences and preferences.pakettiMenuConfig and preferences.pakettiMenuConfig.MasterMidiMappingsEnabled then
    return preferences.pakettiMenuConfig.MasterMidiMappingsEnabled.value
  end
  return true -- Default to enabled if preferences not loaded yet
end

-- Check if menu entries should be registered
function PakettiShouldRegisterMenus()
  if preferences and preferences.pakettiMenuConfig and preferences.pakettiMenuConfig.MasterMenusEnabled then
    return preferences.pakettiMenuConfig.MasterMenusEnabled.value
  end
  return true -- Default to enabled if preferences not loaded yet
end

-- Helper function to conditionally add keybinding
-- Usage: PakettiAddKeybinding{name="...", invoke=function() end}
function PakettiAddKeybinding(args)
  if PakettiShouldRegisterKeybindings() then
    renoise.tool():add_keybinding(args)
    return true
  end
  return false
end

-- Helper function to conditionally add MIDI mapping  
-- Usage: PakettiAddMidiMapping{name="...", invoke=function(message) end}
function PakettiAddMidiMapping(args)
  if PakettiShouldRegisterMidiMappings() then
    renoise.tool():add_midi_mapping(args)
    return true
  end
  return false
end

-- Map a menu entry name to its per-context preference key
-- Global so the proxy in main.lua can use the same mapping.
function PakettiMenuContextPrefKey(name)
  if not name then return nil end
  local clean = name:gsub("^%s*%-%-%s*", ""):gsub("^%s+", "")
  if clean:match("^Main Menu:File:") then return "MainMenuFile"
  elseif clean:match("^Main Menu:Edit:") then return "MainMenuEdit"
  elseif clean:match("^Main Menu:View:") then return "MainMenuView"
  elseif clean:match("^Main Menu:Options:") then return "MainMenuOptions"
  elseif clean:match("^Main Menu:Tools:") then return "MainMenuTools"
  elseif clean:match("^Main Menu:Song:") then return "MainMenuSong"
  elseif clean:match("^Main Menu:Help:") then return "MainMenuHelp"
  elseif clean:match("^Instrument Box:") then return "InstrumentBox"
  -- Sample Editor sub-contexts: match the specific ones BEFORE the generic "Sample Editor"
  elseif clean:match("^Sample Editor Ruler:") then return "SampleEditorRuler"
  elseif clean:match("^Sample Editor Slice Markers:") then return "SampleEditorRuler"
  elseif clean:match("^Sample Editor") then return "SampleEditor"
  elseif clean:match("^Sample Navigator:") then return "SampleNavigator"
  elseif clean:match("^Sample Keyzones:") or clean:match("^Sample Mappings:") then return "SampleKeyzone"
  elseif clean:match("^Sample FX Mixer:") then return "SampleFXMixer"
  elseif clean:match("^Sample Modulation") then return "SampleModulationMatrix"
  elseif clean:match("^Instrument Modulation:") then return "SampleEditor"
  elseif clean:match("^Mixer:") then return "Mixer"
  elseif clean:match("^Pattern Editor:") then return "PatternEditor"
  elseif clean:match("^Pattern Matrix:") then return "PatternMatrix"
  elseif clean:match("^Pattern Sequencer:") then return "PatternSequencer"
  -- Phrase sub-contexts: specific ones BEFORE the generic "Phrase"
  elseif clean:match("^Phrase Mappings:") then return "PhraseMappings"
  elseif clean:match("^Phrase Grid:") then return "PhraseGrid"
  elseif clean:match("^Phrase") then return "PhraseEditor"
  -- DSP Device sub-contexts: specific ones BEFORE the generic "DSP Device"
  elseif clean:match("^DSP Device Automation:") then return "DSPDeviceAutomation"
  elseif clean:match("^DSP Device:") then return "TrackDSPDevice"
  elseif clean:match("^DSP Chain:") then return "TrackDSPChain"
  -- Track Automation List MUST be matched before Track Automation (the " List"
  -- breaks the "^Track Automation:" colon match, so without this the List entries
  -- fall through to nil and are never gated by the Menu Configuration toggle).
  elseif clean:match("^Track Automation List:") then return "TrackAutomationList"
  elseif clean:match("^Track Automation:") then return "Automation"
  elseif clean:match("^Disk Browser") then return "DiskBrowserFiles"
  else return nil
  end
end

function PakettiMenuIsPakettiGadget(name)
  if not name then return false end
  local clean = name:gsub("^%s*%-%-%s*", ""):gsub("^%s+", "")
  return clean:match(":Paketti Gadgets:") ~= nil
end

function PakettiMenuConfigUnmappedRenoiseContexts()
  local unmapped = {}
  for _, context in ipairs(PakettiKnownRenoiseMenuContexts or {}) do
    if not PakettiMenuContextPrefKey(context .. ":") then
      unmapped[#unmapped + 1] = context
    end
  end
  return unmapped
end

-- ============================================================================
-- Deferred Menu Registration System
-- ============================================================================
-- Instead of calling add_menu_entry immediately, entries are queued into a
-- pending table and registered in sorted order when PakettiFlushMenuEntries()
-- is called at the end of main.lua. This ensures alphabetical ordering within
-- each menu context (e.g. "Mixer:Paketti Gadgets" entries appear A-Z).
-- ============================================================================

PakettiPendingMenuEntries = {}
PakettiFlushingInProgress = false  -- bypass flag for proxy during flush

-- Live per-context menu-entry tally, populated as entries pass the gate below at
-- startup. Because the gate sees each entry exactly once with a FULLY-RESOLVED name
-- (concatenation done, for-loops expanded), this counts entries a text scanner can't:
-- name=var.."..." and loop-generated ones. Frozen after the boot flush so runtime
-- re-registration (e.g. a live category re-toggle) can't inflate it. The Menu
-- Configuration dialog reads this for its per-category counts.
PakettiMenuEntryContextTally = { __total = 0, __uncategorized = 0 }
PakettiMenuTallyFrozen = false

-- Single decision point: should a menu entry with this name be registered at all?
-- Honors the master toggle AND the per-context preference. Called by both the
-- PakettiAddMenuEntry helper AND the proxy_add_menu_entry interceptor in main.lua,
-- so direct renoise.tool():add_menu_entry{...} calls also short-circuit when their
-- context is disabled in the Menu Configuration dialog.
function PakettiShouldRegisterMenuEntry(name)
  local pref_key = name and PakettiMenuContextPrefKey(name) or nil
  local is_paketti_gadget = PakettiMenuIsPakettiGadget(name)

  -- Tally first, before any early return, so the count is the POTENTIAL total per
  -- context — independent of whether master menus or this category are enabled.
  if not PakettiMenuTallyFrozen then
    PakettiMenuEntryContextTally.__total = PakettiMenuEntryContextTally.__total + 1
    if is_paketti_gadget then
      PakettiMenuEntryContextTally.PakettiGadgets = (PakettiMenuEntryContextTally.PakettiGadgets or 0) + 1
    elseif pref_key then
      PakettiMenuEntryContextTally[pref_key] = (PakettiMenuEntryContextTally[pref_key] or 0) + 1
    else
      PakettiMenuEntryContextTally.__uncategorized = PakettiMenuEntryContextTally.__uncategorized + 1
    end
  end

  if not PakettiShouldRegisterMenus() then
    return false
  end
  if is_paketti_gadget and preferences and preferences.pakettiMenuConfig and preferences.pakettiMenuConfig.PakettiGadgets then
    if not preferences.pakettiMenuConfig.PakettiGadgets.value then
      return false
    end
  elseif pref_key and preferences and preferences.pakettiMenuConfig and preferences.pakettiMenuConfig[pref_key] then
    if not preferences.pakettiMenuConfig[pref_key].value then
      return false
    end
  end
  return true
end

-- Helper function to conditionally add menu entry (QUEUED, not immediate)
-- Usage: PakettiAddMenuEntry{name="...", invoke=function() end}
function PakettiAddMenuEntry(args)
  if not PakettiShouldRegisterMenuEntry(args.name) then
    return false
  end
  table.insert(PakettiPendingMenuEntries, args)
  return true
end

-- DRY helper for a checkbox/toggle menu entry bound to a boolean preference, anywhere
-- in the menu tree. The codebase repeated this exact shape dozens of times: flip
-- preferences.X.value, preferences:save_as("preferences.xml"), show an "ON"/"OFF"
-- status, and a `selected` callback returning the same value so the menu draws a
-- checkmark. This wraps all of it. It routes through PakettiAddMenuEntry, so it honors
-- the master menu toggle, the per-context Menu Configuration preference, alphabetical
-- sorting, and the duplicate guard exactly like every other Paketti menu entry.
--
-- You pass the FULL menu `name` and the preference node to toggle. A leading "--"
-- separator on the name is preserved. Three ways to use it:
--
-- Pure preference toggle — helper generates flip + save + status + checkmark:
--   PakettiAddMenuToggleEntry{name="Main Menu:Options:Follow Page Pattern Toggle", pref=preferences.pakettiFollowPagePattern}
-- Custom invoke (a named toggle fn that does extra work) but checkmark from the pref:
--   PakettiAddMenuToggleEntry{name="...", invoke=PakettiToggleFollowPagePattern, pref=preferences.pakettiFollowPagePattern}
-- State the checkmark reads from a getter (a runtime global or a state function) rather
-- than a preference — the DRY form for toggles whose state is NOT a pakettiPreferences
-- boolean. You still supply `invoke`; the helper just wraps `get` as a strict boolean:
--   PakettiAddMenuToggleEntry{name="...", invoke=PakettiFrameCalculatorToggle, get=PakettiFrameCalculatorIsEnabled}
--   PakettiAddMenuToggleEntry{name="...", invoke=function() ... end, get=function() return SomeGlobal end}
-- Escape hatch — your own invoke AND selected (helper only adds nothing but routing):
--   PakettiAddMenuToggleEntry{name="...", invoke=function() ... end, selected=function() return ... end}
-- Extras: status="..." overrides the status prefix (default: the leaf minus a trailing
-- " Toggle"); after=function(on) ... end runs right after the flip (e.g. apply live).
function PakettiAddMenuToggleEntry(args)
  local raw = args.name or ""
  local dashes = raw:match("^%-*") or ""
  local path = raw:sub(#dashes + 1)
  local full_name = dashes .. path

  -- The visible leaf (last path segment, trailing " Toggle" stripped) is the default
  -- status prefix, e.g. "...:Sononymph Autostart Toggle" -> "Sononymph Autostart".
  local leaf = path:match("([^:]+)$") or path
  local status_label = args.status or (leaf:gsub("%s+Toggle$", ""))

  local pref = args.pref
  local invoke = args.invoke
  local selected = args.selected

  if pref and not invoke then
    invoke = function()
      pref.value = not pref.value
      preferences:save_as("preferences.xml")
      if args.after then args.after(pref.value) end
      renoise.app():show_status(status_label .. ": " .. (pref.value and "ON" or "OFF"))
    end
  end
  -- Strict boolean so the checkmark renders on every OS (house rule 2). Priority:
  -- explicit selected > the preference's value > a `get` getter.
  if not selected then
    if pref then
      selected = function() return pref.value and true or false end
    elseif args.get then
      local getter = args.get
      selected = function() return getter() and true or false end
    end
  end

  return PakettiAddMenuEntry{name=full_name, invoke=invoke, selected=selected}
end

-- Thin wrapper over PakettiAddMenuToggleEntry that prepends "Main Menu:Options:" so you
-- pass only the LABEL for an Options-menu checkbox. Everything else is identical.
--   PakettiAddMenuOptionsEntry{name="Sononymph Autostart Toggle", pref=preferences.SononymphAutostart}
function PakettiAddMenuOptionsEntry(args)
  local raw = args.name or ""
  local dashes = raw:match("^%-*") or ""
  local label = raw:sub(#dashes + 1)
  if not label:find("^Main Menu:Options:") then
    label = "Main Menu:Options:" .. label
  end
  local merged = {}
  for k, v in pairs(args) do merged[k] = v end
  merged.name = dashes .. label
  return PakettiAddMenuToggleEntry(merged)
end

-- Flush all pending menu entries in sorted order, then clear the queue.
-- Called once at the end of main.lua after all modules have loaded.
-- During flush, PakettiFlushingInProgress is set to true so the proxy
-- in main.lua registers entries immediately instead of re-queuing them.
function PakettiFlushMenuEntries()
  local pending = PakettiPendingMenuEntries
  local count = #pending
  local registered_names = {}
  local skipped_duplicates = 0
  -- Sort alphabetically by name (strip leading "--" for comparison).
  -- The sort key is computed ONCE per entry, not inside the comparator: with ~6,900
  -- entries table.sort runs ~89,000 comparisons, so a comparator that did the gsub +
  -- lower itself performed ~356,000 string allocations to derive only ~6,900 keys.
  -- Measured on the real entry set: 23.2 ms -> 4.6 ms, byte-identical ordering.
  -- We sort an array of INDICES rather than the entries themselves, so no helper
  -- field is ever added to the args tables that get handed to add_menu_entry.
  local keys, order = {}, {}
  for i = 1, count do
    keys[i] = ((pending[i].name or ""):gsub("^%-%-", "")):lower()
    order[i] = i
  end
  table.sort(order, function(a, b)
    local ka, kb = keys[a], keys[b]
    -- Ties keep registration order (table.sort is not stable). No ties exist in the
    -- current entry set; this only makes the result deterministic if one ever appears.
    if ka == kb then return a < b end
    return ka < kb
  end)
  -- Set bypass flag so the proxy registers immediately (not re-queue)
  PakettiFlushingInProgress = true
  -- Register all entries in sorted order (goes through proxy for hint injection)
  for i = 1, count do
    local entry = pending[order[i]]
    local name = entry and entry.name
    if name and (registered_names[name] or renoise.tool():has_menu_entry(name)) then
      skipped_duplicates = skipped_duplicates + 1
      print("PakettiFlushMenuEntries: skipped duplicate menu entry: " .. name)
    else
      if name then registered_names[name] = true end
      renoise.tool():add_menu_entry(entry)
    end
  end
  PakettiFlushingInProgress = false
  PakettiPendingMenuEntries = {}
  -- All boot-time registrations have now passed the gate; freeze the per-context
  -- tally so later live re-registrations don't inflate the Menu Configuration counts.
  PakettiMenuTallyFrozen = true
  print(string.format("PakettiFlushMenuEntries: Registered %d menu entries (sorted, skipped %d duplicates)", count - skipped_duplicates, skipped_duplicates))
end

-- ============================================================================

-- Initialize the tool
safe_initialize()


renoise.tool():add_keybinding{name="Global:Paketti:Show Paketti Preferences...",invoke=pakettiPreferences}
renoise.tool():add_keybinding{name="Global:Paketti:Show Paketti Menu Configuration...",invoke=pakettiMenuConfigDialog}
