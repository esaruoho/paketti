local vb = renoise.ViewBuilder()
local dialog -- Declare the dialog variable outside the function
local textfield_width="100%"
local DonationButtonWidth=150

local donations = {
  {"2012-02-06", "Nate Schmold", 76.51, {"3030.ca", "https://3030.ca"}, {"Ghost Cartridge", "https://ghostcartridge.com"}, {"YouTube", "https://YouTube.com/@3030-tv"}},
  {"2024-04-18", "Casiino", 17.98, {"Instagram", "https://www.instagram.com/elcasiino/"}},
  {"2024-06-30", "Zoey Samples", 13.43, {"BTD Records", "https://linktr.ee/BTD_Records"}},
  {"2024-07-19", "Casiino", 43.87, {"Instagram", "https://www.instagram.com/elcasiino/"}},
  {"2024-08-02", "Casiino", 12.40, {"Instagram", "https://www.instagram.com/elcasiino/"}},
  {"2024-08-03", "Diigitae", 10.00, {"Bandcamp", "https://diigitae.bandcamp.com/music"}},
  {"2024-08-08", "dmt", 20.00},
  {"2024-09-06", "Casiino", 8.63, {"Instagram", "https://www.instagram.com/elcasiino/"}},
  {"2024-09-19", "Casiino", 12.87, {"Instagram", "https://www.instagram.com/elcasiino/"}},
  {"2024-10-25", "grymmjack", 9.11, {"YouTube", "https://youtube.com/grymmjack"}, {"Soundcloud","https://soundcloud.com/grymmjack"},{"GitHub","https://github.com/grymmjack"}},
  {"2024-12-19", "c0der9", 4.23, {"Codingplace.de","https://codingplace.de"}},
  {"2024-12-25", "tkna | TAKAHASHI Naoki", 100.00, {"tkna", "https://tkna.work"}, {"1/a", "https://one-over-a.com"}, {"Ittteki", "https://ittteki.com"}},
  {"2025-03-26", "Brandon Hale", 20.61, {"bthale", "https://bthale.com"}, {"YouTube", "https://www.youtube.com/@brandonhale7574"}},
  {"2025-05-29", "JTPE", 6.08, {"Bandcamp", "https://plugexpert.bandcamp.com/music"}},
  {"2025-07-05", "Antti Hyypiö", 4.48},
  {"2025-07-17", "Helge H.", 47.95, {"YouTube","https://www.youtube.com/@HeiniGurke"}, {"Weizenkeim","https://planet.weizenkeim.org/"}},
  {"2025-07-21", "Jussi R.", 60.00},
  {"2025-07-28", "ShasuraMk2", 4.38},
  {"2025-07-29", "Cosmic Ollie", 96.25},
  {"2025-08-17", "Cubeinthebox", 16.39, {"Soundcloud", "https://soundcloud.com/thecubeinthebox"}},
  {"2025-08-31", "grymmjack", 9.11, {"YouTube", "https://youtube.com/grymmjack"}, {"Soundcloud","https://soundcloud.com/grymmjack"},{"GitHub","https://github.com/grymmjack"}},
  {"2025-08-30", "Bloodclot", 7.22, {"Linktree", "https://linktr.ee/bclbclbcl"}},
  {"2025-09-18", "Untilde", 3.11},
  {"2025-10-06", "Brandon Hale", 7.37, {"bthale", "https://bthale.com"}, {"YouTube", "https://www.youtube.com/@brandonhale7574"}},
  {"2025-11-03", "ted curran", 31.02},
  {"2025-12-05", "LotuaStation", 8.81, {"Web","https://lotuastation.neocities.org/"},{"YouTube", "https://www.youtube.com/@LotuaStation"}, {"SoundCloud","https://soundcloud.com/lotuastation"}},
  {"2025-12-19", "Anonymous", 200.00},
  {"2025-12-25", "tkna | TAKAHASHI Naoki", 123.54, {"tkna", "https://tkna.work"}, {"1/a", "https://one-over-a.com"}, {"Ittteki", "https://ittteki.com"}},
  {"2026-01-02", "Defense Mechanism", 16.33, {"website","https://defensemech.com/"},{"Bandcamp","https://defensemechanism.bandcamp.com/"},
{"Bluesky","https://bsky.app/profile/defensemech.com"}},
  {"2026-01-02", "xpinvert", 30.00},
  {"2026-01-29", "Casiino", 127.82, {"Instagram", "https://www.instagram.com/elcasiino/"}},
  {"2026-03-26", "Anonymous", 28.63},
  {"2026-06-04", "Casiino", 34.77, {"Instagram", "https://www.instagram.com/elcasiino/"}},
  {"2026-08-23", "Antti Hyypiö", 9.31},
  


}

local total_amount = 0
local yearly_totals = {}
for _, donation in ipairs(donations) do
  total_amount = total_amount + donation[3]
  local year = string.sub(donation[1], 1, 4)
  if not yearly_totals[year] then
    yearly_totals[year] = 0
  end
  yearly_totals[year] = yearly_totals[year] + donation[3]
end

-- Build yearly breakdown string
local years = {}
for year, _ in pairs(yearly_totals) do
  table.insert(years, year)
end
table.sort(years)
local yearly_breakdown = {}
for _, year in ipairs(years) do
  table.insert(yearly_breakdown, year .. ": " .. string.format("%.2f", yearly_totals[year]) .. "€")
end
local yearly_text = table.concat(yearly_breakdown, ", ")

-- Build donation rows dynamically
local donation_rows = {}
for i, donation in ipairs(donations) do
  local date = donation[1]
  local person = donation[2]
  local amount = donation[3]
  local links = {}

  -- Collect all links starting from index 4
  for j = 4, #donation do
    if donation[j] and type(donation[j]) == "table" and #donation[j] == 2 then
      table.insert(links, donation[j])
    end
  end

  -- Create link buttons dynamically
  local link_buttons = {}
  for _, link in ipairs(links) do
    table.insert(link_buttons, vb:button{
      text = link[1],
      notifier = function() renoise.app():open_url(link[2]) end
    })
  end

  -- Create the row
  local row_content = {
    vb:text{text = date, width = 70},
    vb:text{text = person, width = 150},
    vb:text{text = string.format("%.2f", amount) .. "€", width = 50, font = "bold"}
  }

  -- Add link buttons if any exist
  if #link_buttons > 0 then
    table.insert(row_content, vb:horizontal_aligner{
      mode = "left",
      unpack(link_buttons)
    })
  end

  table.insert(donation_rows, vb:row(row_content))
end

-- Dynamically calculate number of columns based on donation count
-- ~15 items per column, minimum 2 columns, maximum 4 columns
local items_per_column = 15
local num_columns = math.max(2, math.min(4, math.ceil(#donation_rows / items_per_column)))
local rows_per_column = math.ceil(#donation_rows / num_columns)

-- Split donations into columns
local column_data = {}
for col = 1, num_columns do
  column_data[col] = {}
end

for i, row in ipairs(donation_rows) do
  local col_index = math.ceil(i / rows_per_column)
  if col_index > num_columns then col_index = num_columns end
  table.insert(column_data[col_index], row)
end

-- Build column views
local column_views = {}
for col = 1, num_columns do
  local col_content = {margin = 5}
  for _, row in ipairs(column_data[col]) do
    table.insert(col_content, row)
  end
  table.insert(column_views, vb:column(col_content))
end

-- Build donation section with dynamic columns
local donation_section = {
  width="100%",
  style = "group",
  margin=5,
  vb:horizontal_aligner{mode="distribute",
    vb:text{text="Donations:", style = "strong", font = "bold"}},
  vb:row(column_views)
}

-- Add final elements -
table.insert(donation_section, vb:space{height = 5})
table.insert(donation_section, vb:horizontal_aligner{mode="distribute",
  vb:text{text="Total: " .. string.format("%.2f", total_amount) .. "€ (" .. yearly_text .. ")", font = "bold",style="strong"}})

-- Create dialog content
local dialog_content = vb:column{
  width=1354,
  vb:text{text="Thanks for the support / assistance:", style = "strong", font = "bold"},
  vb:multiline_textfield{width=textfield_width, height=20,text= 
  -- THANKS
  "dBlue, danoise, cortex, pandabot, ffx, Joule, Avaruus, astu/flo, syflom, Protman, vV, Bantai, taktik, Snowrobot, MXB, Jenoki, Kmaki, aleksip, Unless, martblek, schmuzoo, Sandroid, ylmrx, onetwentyeight, Gabhonga (Tobias Felsner) and the whole Renoise community."},

  vb:text{text="Ideas provided by:", style = "strong", font = "bold"},
  vb:multiline_textfield{width=textfield_width, height = 65, text = 
  -- IDEAS
  -- FEATURE-CARD >> features/note-off-cleanup.feature
  "tkna, Nate Schmold, Casiino, Royal Sexton, Bovaflux, Xerxes, ViZiON, Satoi, Kaneel, Subi, MigloJE, Yalk DX, Michael Langer, Christopher Jooste, Zoey Samples, Avaruus, Pieter Koenekoop, Widgetphreak, Bálint Magyar, Mick Rippon, MMD (Mr. Mark Dollin), ne7, renoize-user, Dionysis, untilde, Greystar, Kaidiak, sousândrade, senseiprod, Brandon Hale, dmt, Diigitae, Dávid Halmi (Nagz), tEiS, Floppi J, Aleksi Eeben, fuzzy, Jalex, Mike Pehel, grymmjack, Mister Garbanzo, tdel, Jek, Mezzguru, Run Anymore, gentleclockdivider, Aaron Munson (Ilkae), pr0t0type, Joonas Holmén (JouluPam), Ugly Cry, Jeeruff, NPC1, Vulkan, super_lsd, sodiufas, amenburoda, davide, Hyena lord, zolipapa420, Amethyst, JTPE, Cosmic Ollie, Newtined, Kusoipilled, Spencer Williams (spnw), RENEGADE ANDROiD, Phill Tew, croay, ishineee, user22c, Helge H., ShasuraMk2, Mastrcode, Cthonic, Kavoli, polyplexmescalia" ..
  ", Josh Montgomery, Filthy Animal, AZ-Rotator, Roby, Onix4MAN AKA PinkCell, Pietro Bttns, Guiq, MGI, xpinvert, Defense Mechanism, tagbody, Phaos, Daed " ..
  " and many others."},

  vb:text{text="Who made it possible:", style = "strong", font = "bold"},
  vb:multiline_textfield{width=textfield_width, height = 20, text="Lassi Nikko aka Brothomstates told me, early on, that he thought I could learn LUA. So here we are. Thanks for everything, all the mentoring in trackers and musicmaking, and all the inspiration."},

  vb:text{text="Kudos:", style = "strong", font = "bold"},
  vb:multiline_textfield{width=textfield_width, height = 40, text = 
  -- KUDOS
  "Martblek for allowing me to take his abandoned ReSpeak tool and make it into Paketti eSpeak Text-to-Speech, Kaidiak for donating ClippyClip device, Charlie Abbott for the idea of the Random Sample Append, and also for smdkun for letting me tweak their KeyBind Visualizer code and incorporate it into Paketti further down the line. mxb for the original ReCycle import code which i heavily reworked. Jaap3 for the work reverse-engineering the PTI format. Also many thanks to Phill Tew for the idea for the Additive Record Follow Pattern!, ryrun for the SFZ2XRNI Gist on GitHub."},

  vb:row{
    vb:text{text="Support Paketti",style="strong",font="bold", width=110},
    vb:button{text="Become a Patron at Patreon",width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://patreon.com/esaruoho") end},
    vb:button{text="Send a donation via PayPal",width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://www.paypal.com/donate/?hosted_button_id=PHZ9XDQZ46UR8") end},
    vb:button{text="Support via Ko-Fi",width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://ko-fi.com/esaruoho") end},
    vb:button{text="Buy Me A Coffee",width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://buymeacoffee.com/esaruoho") end},
    vb:button{text="Become a GitHub Sponsor",width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://github.com/sponsors/esaruoho") end},
    vb:button{text="Buy on Gumroad",width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://lackluster.gumroad.com/l/paketti") end},
    vb:button{text="Purchase Music via Bandcamp",width=DonationButtonWidth,notifier=function() renoise.app():open_url("http://lackluster.bandcamp.com/") end},
    vb:button{text="Linktr.ee",width=DonationButtonWidth, notifier=function() renoise.app():open_url("https://linktr.ee/esaruoho") end}
  },

  -- Insert donation section
  vb:column(donation_section),

  vb:row{
    vb:text{text="Talk about Paketti", style = "strong", font = "bold", width=110},
    vb:button{text="Paketti GitHub", width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://github.com/esaruoho/paketti") end},
    vb:button{text="Newest Paketti Release", width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://github.com/esaruoho/paketti/releases/latest") end},
    vb:button{text="Paketti Discord", width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://discord.gg/Qex7k5j4wG") end},
    vb:button{text="Paketti Renoise Forum Thread", width=DonationButtonWidth,notifier=function() renoise.app():open_url("https://forum.renoise.com/t/new-tool-3-1-pakettir3/35848/88") end},
    vb:button{text="Email", width=DonationButtonWidth,notifier=function() renoise.app():open_url("mailto:esaruoho@icloud.com") end}
  }}

function pakettiAboutDonations()
  if dialog and dialog.visible then 
    dialog:close() 
    dialog = nil
  else
    -- Create keyhandler that can manage dialog variable
    local keyhandler = create_keyhandler_for_dialog(
      function() return dialog end,
      function(value) dialog = value end
    )
    dialog = renoise.app():show_custom_dialog("About Paketti / Donations, written by Esa Juhani Ruoho (C) 2009-2026", dialog_content, keyhandler)
  end
end

----------
function randomBPM()
  local bpm_min = renoise.tool().preferences.RandomBPMMin.value
  local bpm_max = renoise.tool().preferences.RandomBPMMax.value
  local currentBPM = renoise.song().transport.bpm

  -- Generate a random BPM that differs from current
  local newBPM = math.random(bpm_min, bpm_max)
  if bpm_min ~= bpm_max then
    while newBPM == currentBPM do
      newBPM = math.random(bpm_min, bpm_max)
    end
  end

  renoise.song().transport.bpm = newBPM
  print("Random BPM set to: " .. newBPM)

  if renoise.tool().preferences.RandomBPM.value then
    write_bpm()
  end
end  

--renoise.song().transport.bpm=math.random(60,180) end}




-- Global dialog reference for Squiggler toggle behavior
local dialog = nil

-- Function to create and show the dialog with a text field.
function squigglerdialog()
  -- Check if dialog is already open and close it
  if dialog and dialog.visible then
    dialog:close()
    dialog = nil
    return
  end
  
  local vb = renoise.ViewBuilder()
  local content = vb:column{
    vb:textfield {
      value = "∿",
      edit_mode = true
    }
  }
  
  -- Create keyhandler that can manage dialog variable
  local keyhandler = create_keyhandler_for_dialog(
    function() return dialog end,
    function(value) dialog = value end
  )
  dialog = renoise.app():show_custom_dialog("Copy the Squiggler to your clipboard", content, keyhandler)
end

renoise.tool():add_keybinding{name="Global:Paketti:∿ Squiggly Sinewave to Clipboard (macOS)",invoke=function() squigglerdialog() end}
----------
local vb=renoise.ViewBuilder()
local dialog_of_dialogs=nil

-- Function to create the button list dynamically based on API version
function create_button_list()
  -- FEATURE-CARD >> features/dynamic-toolbar-actions.feature
  local buttons = {
    {"About Paketti/Donations", "pakettiAboutDonations"},
    {"Paketti Preferences", "pakettiPreferences"},
    {"Paketti Menu Configuration", "pakettiMenuConfigDialog"},
    {"Paketti Pattern/Phrase Init Prefs", "pakettiPatternPhraseInitDialog"},
    {"AKWF Load 04 Samples (XY)", "pakettiLoad04AKWFSamplesXYDialog"},
    {"AM Sine Wave Generator", "createCustomAmplitudeModulatedSinewave"},
    {"Audio Processing", "pakettiAudioProcessingToolsDialog"},
    {"Automation Value Dialog", "pakettiAutomationValue"},
    {"Batch Sample Adjust", "show_batch_sample_adjust_dialog"},
    {"Beat Structure Editor", "pakettiBeatStructureEditorDialog"},
    {"BeatDetector", "pakettiBeatDetectorDialog"},
    {"BeatSyncHack (BeatSyncLines >512)", "pakettiBeatSyncHackDialog"},
    {"BPM From Sample Length", "pakettiBpmFromSampleDialog"},
    {"BPM to MS Delay Calculator", "pakettiBPMMSCalculator"},
    {"Configure Launch App Selection/Path", "pakettiAppSelectionDialog"},
    {"Convolver Dialog", "pakettiConvolverSelectionDialog"},
    {"Debug: Available Device Information", "pakettiDebugDeviceInfoDialog"},
    {"Debug: Available Plugin Information", "pakettiDebugPluginInfoDialog"},
    {"Debug: Squiggler", "squigglerdialog"},
    {"Dynamic Views 1-3", function() pakettiDynamicViewDialog(1,3) end},
    {"Dynamic Views 4-6", function() pakettiDynamicViewDialog(4,6) end},
    {"Dynamic Views 7-9", function() pakettiDynamicViewDialog(7,9) end},
    {"EditStep Dialog", "pakettiEditStepDialog"},
    {"Effect Column CheatSheet", "pakettiPatternEditorCheatsheetDialog"},
    {"Enhanced Automation (Curves)", "PakettiAutomationCurvesShowDialog"},
    {"eSpeak Text-to-Speech", "pakettieSpeakDialog"},
    {"Find Free KeyBindings", "pakettiFreeKeybindingsDialog"},
    {"Fuzzy Search Track", "pakettiFuzzySearchTrackDialog"},
    {"Hotelsinus Matrix Overview", "createMatrixOverview"},
    {"Hotelsinus Stepsequencer","createStepSequencerDialog"},
    {"Keyzone Distributor", "pakettiKeyzoneDistributorDialog"},
    {"Merge Instruments", "pakettiMergeInstrumentsDialog"},
    {"Midi Mappings", "pakettiMIDIMappingsDialog"},
    {"MIDI Populator", "pakettiMIDIPopulator"},
    {"Native/VST/VST3/AU Devices", "pakettiLoadDevicesDialog"},
    {"New Song Dialog", "pakettiImpulseTrackerNewSongDialog"},
    {"Oblique Strategies", "pakettiObliqueStrategiesDialog"},
    {"OctaMED Note Echo", "pakettiOctaMEDNoteEchoDialog"},
    {"OctaMED Pick/Put Row", "pakettiOctaMEDPickPutRowDialog"},
    {"Output Routings", "pakettiTrackOutputRoutingsDialog"},
    {"Paketti Action Selector", "pakettiActionSelectorDialog"},
    {"Paketti Calculator", "pakettiCalculatorDialog"},
    {"Paketti EQ10 XY Control Dialog", "pakettiEQ10XYDialog"},
    {"Paketti Formula Device Manual", "pakettiFormulaDeviceDialog"},
    {"Paketti Gater", "pakettiGaterDialog"},
    {"Paketti Global Volume Adjustment", "pakettiGlobalVolumeDialog"},
    {"Paketti Groovebox 8120", "pakettiEightSlotsByOneTwentyDialog"},
    {"Paketti KeyBindings", "pakettiKeyBindingsDialog"},
    {"Paketti Offset Dialog", "pakettiOffsetDialog"},
    {"Paketti Pattern/Phrase Length Dialog", "pakettiLengthDialog"},
    {"Paketti Sample Adjust", "show_paketti_sample_adjust_dialog"},
    {"Paketti Sequencer Settings Dialog", "pakettiSequencerSettingsDialog"},
    {"Paketti Stacker", function() pakettiStackerDialog(proceed_with_stacking) end},
    {"Paketti Steppers Dialog", "PakettiSteppersDialog"},
    {"Paketti Tuplet Writer", "pakettiTupletDialog"},
    {"Paketti XRNS Probe", "pakettiXRNSProbeShowDialog"},
    {"PitchStepper Demo", "pakettiPitchStepperDemo"},
    {"PlayerPro Effect Dialog", "pakettiPlayerProEffectDialog"},
    {"PlayerPro Main Dialog", "pakettiPlayerProShowMainDialog"},
    {"PlayerPro Note Dropdown Grid", "pakettiPlayerProNoteGridShowDropdownGrid"},
    {"Polyend Buddy", "show_polyend_buddy_dialog"},
    {"Protracker MOD modulation Dialog", "showProtrackerModDialog"},
    {"Quick Load Device", "pakettiQuickLoadDialog"},
    {"Randomize Plugins/Devices", "pakettiRandomizerDialog"},
    {"Renoise KeyBindings", "pakettiRenoiseKeyBindingsDialog"},
    {"Sample Cycle Tuning Calculator", "pakettiSimpleSampleTuningDialog"},
    {"Sample Pitch Modifier Dialog", "show_sample_pitch_modifier_dialog"},
    {"SBX Playback Handler", "showSBX_dialog"},
    {"Set Selection by Hex Offset", "pakettiHexOffsetDialog"},
    {"Show Largest Samples", "pakettiShowLargestSamplesDialog"},
    {"Sine Wave Generator", "createCustomSinewave"},
    {"Slice->Pattern Sequencer Dialog", "showSliceToPatternSequencerInterface"},
    {"SlotShow", "pakettiUserPreferencesShowerDialog"},
    {"Speed and Tempo to BPM", "pakettiSpeedTempoDialog"},
    {"Switch Note Instrument Dialog", "pakettiSwitchNoteInstrumentDialog"},
    {"Theme Selector", "pakettiThemeSelectorDialogShow"},
    {"TimeStretch Dialog", "pakettiTimestretchDialog"},
    {"Track Dater / Titler", "pakettiTitlerDialog"},
    {"Track DSP Device&Instrument Loader", "pakettiDeviceChainDialog"},
    {"Track Renamer", "pakettiTrackRenamerDialog"},
    {"User-Defined Sample Folders", "pakettiUserDefinedSamplesDialog"},
    {"Value Interpolation Looper Dialog", "pakettiVolumeInterpolationLooper"},
    {"Volume/Delay/Pan Slider Controls", "pakettiVolDelayPanSliderDialog"},
    {"VST/VST3/AU Plugins", "pakettiLoadPluginsDialog"},
    {"XY Pad Sound Mixer", "showXyPaddialog"},
    {"YT-DLP Downloader", "pakettiYTDLPDialog"},
  }
  
  -- These dialogs work on all API versions (canvas elements gated internally)
  table.insert(buttons, {"Image to Sample", "PakettiImageToSampleStart"})
  table.insert(buttons, {"Sample Offset / Slice Step Sequencer", "PakettiSliceStepCreateDialog"})

  -- Add API 6.2+ specific dialogs only if supported
  if PAKETTI_API >= 6.2 then
    table.insert(buttons, {"Automation Stack", "PakettiAutomationStackShowDialog"})
    table.insert(buttons, {"Canvas Font Preview", "PakettiCanvasFontPreviewInit"})
    table.insert(buttons, {"Chebyshev Polynomial Waveshaper", "show_chebyshev_waveshaper"})
    table.insert(buttons, {"EQ Dialog", "create_eq_dialog"})
    table.insert(buttons, {"Equation Calculator", "PakettiEquationCalculator"})
    table.insert(buttons, {"Multitap", "PakettiMultitap_create_dialog"})
    table.insert(buttons, {"Paketti Device Parameter Editor", "PakettiCanvasExperimentsInit"})
    table.insert(buttons, {"Paketti Enhanced Phrase Generator", "pakettiPhraseGeneratorDialog"})
    table.insert(buttons, {"Paketti HyperEdit", "PakettiHyperEditInit"})
    table.insert(buttons, {"Paketti PCM Writer", "PCMWriterShowPcmDialog"})
    table.insert(buttons, {"Phrase Grid Performance", "PakettiPhraseGridShowPerformanceDialog"})
    table.insert(buttons, {"Phrase Grid", "PakettiPhraseGridShowDialog"})
    table.insert(buttons, {"PlayerPro Canvas Main", "pakettiPlayerProShowCanvasMainDialog"})
    table.insert(buttons, {"Sample Effect Generator", "PakettiSampleEffectGeneratorCreateDialog"})
    table.insert(buttons, {"Unused Note EQ", "create_unused_note_eq_dialog"})
    table.insert(buttons, {"Unused Note EQ64", "create_unused_note_eq64_dialog"})
    table.insert(buttons, {"V3.5 GUI Demo", "pakettiGUIDemo"})
  end

  table.insert(buttons, {"PlayerPro Waveform Viewer", "PakettiPlayerProWaveformViewerShowDialog"})
  --table.insert(buttons, {"Sample Visualizer", "show_sample_visualizer"})
  table.insert(buttons, {"Advanced Subdivision Calculator", "show_subdivision_calculator_dialog"})
  table.insert(buttons, {"Automation Curve Fill", "PakettiAutomationCurveFill"})
  table.insert(buttons, {"BPM Switcher", "PakettiBPMSwitcherDialog"})
  table.insert(buttons, {"BPM-Based Slice", "showBPMBasedSliceDialog"})
  table.insert(buttons, {"Category Management (MIDI)", "show_category_statistics"})
  table.insert(buttons, {"CCizer TXT->CC Loader", "PakettiCCizerLoader"})
  table.insert(buttons, {"CCizer TXT->MIDI Control Loader", "PakettiCreateMIDIControlFromTextFile"})
  table.insert(buttons, {"Clipboard", "PakettiClipboardDialog"})
  table.insert(buttons, {"Digitakt Sample Chain", "PakettiDigitaktDialog"})
  table.insert(buttons, {"Dynamic Macro Toolbar", "PakettiDynamicMacroToolbarToggle"})
  table.insert(buttons, {"Effect Column Curve Fill", "PakettiEffectColumnCurveFill"})
  table.insert(buttons, {"Effect Details", "pakettiDebugDeviceInfoDialog"})
  table.insert(buttons, {"Frame Calculator Song Length", "PakettiFrameCalculatorShowSongLengthDialog"})
  table.insert(buttons, {"Frame Calculator", "PakettiFrameCalculatorDialog"})
  table.insert(buttons, {"Fuzzy Sample Search", "PakettiFuzzySampleSearchDialog"})
  table.insert(buttons, {"Hold To Fill", "PakettiHoldToFillShowDialog"})
  table.insert(buttons, {"Humanize", "showHumanizeDialog"})
  table.insert(buttons, {"IFF Loader", "loadIFFSampleFromDialog"})
  table.insert(buttons, {"Instrument Info", "pakettiInstrumentInfoDialog"})
  table.insert(buttons, {"Instrument Rename", "PakettiInstrumentRenameDialog"})
  table.insert(buttons, {"Instrument Transpose Dialog", "PakettiInstrumentTransposeDialog"})
  table.insert(buttons, {"ITI Export", "pakettiITIExportDialog"})
  table.insert(buttons, {"Keyzone Distributor Filename", "pakettiKeyzoneDistributorFilenameDialog"})
  table.insert(buttons, {"LFO Envelope Editor", "pakettiLFOEnvelopeEditorDialog"})
  table.insert(buttons, {"Load Random Sample to Pattern", "loadRandomSampleToPatternDialog"})
  table.insert(buttons, {"Metric Modulation", "show_metric_modulation_dialog"})
  table.insert(buttons, {"MIDI Effect Writer", "PakettiMidiEffectWriterShowDialog"})
  table.insert(buttons, {"Mixer Parameter Exposer", "PakettiMixerParameterExposerShowDialog"})
  table.insert(buttons, {"MPC Cycler", "show_mpc_cycler_dialog"})
  table.insert(buttons, {"OctaCycle Generator", "PakettiOctaCycle"})
  table.insert(buttons, {"Octatrack .OT File Analysis", "PakettiOTDebugDialog"})
  table.insert(buttons, {"Offset Sample Buffer", "pakettiOffsetDialog"})
  table.insert(buttons, {"OpenMPT Linear Keyboard Layer", "PakettiOpenMPTLinearKeyboardLayerDialog"})
  table.insert(buttons, {"OT Debug", "PakettiOTDebugDialog"})
  table.insert(buttons, {"Paketti Arpeggiator", "PakettiArp_ShowDialog"})
  table.insert(buttons, {"Paketti Capture Last Take", "PakettiCaptureLastTakeDialog"})
  table.insert(buttons, {"Paketti Chords - Progression Player", "PakettiChords_CreateDialog"})
  table.insert(buttons, {"Paketti Execute", "PakettiExecuteShowDialog"})
  table.insert(buttons, {"Paketti Fill Dialog", "PakettiFillShowDialog"})
  table.insert(buttons, {"Paketti Golden Chord Library", "show_golden_chord_dialog"})
  table.insert(buttons, {"Paketti Golden Ratio Tempo/Rhythm", "apply_golden_tempo_relationship"})
  table.insert(buttons, {"Paketti Microtonal Tunings", "show_microtonal_tuning_dialog"})
  table.insert(buttons, {"Paketti MIDI Import", "show_midi_import_dialog"})
  table.insert(buttons, {"Paketti Minimize Cheatsheet", "pakettiMiniCheatsheetHorizontal"})
  table.insert(buttons, {"Paketti Randomize Delay Column", "PakettiFillRandomizeDelayDialog"})
  table.insert(buttons, {"Paketti Sectionizer", "PakettiSectionizer"})
  table.insert(buttons, {"Paketti Split Note into N Equal Pieces", "PakettiNoteSplitDialog"})
  table.insert(buttons, {"Paketti RePitch", "pakettiSimpleSampleTuningDialog"})
  table.insert(buttons, {"Paketti Deactivator", "PakettiDeactivatorDialog"})
  table.insert(buttons, {"Paketti XYPad Sample Rotator", "xypad"})
  table.insert(buttons, {"Pattern Delay Viewer", "PakettiPatternDelayViewerShowDialog"})
  table.insert(buttons, {"Player Pro FX Dialog", "pakettiPlayerProEffectDialog"})
  table.insert(buttons, {"Player Pro Note Selector", "pakettiPlayerProNoteGridShowDropdownGrid"})
  table.insert(buttons, {"PlayerPro Traditional Main", "pakettiPlayerProShowTraditionalMainDialog"})
  table.insert(buttons, {"Plugin Details", "pakettiDebugPluginInfoDialog"})
  table.insert(buttons, {"Plugin Slots Configuration", "pakettiPluginSlotsDialog"})
  table.insert(buttons, {"Polyend Pattern Browser", "PakettiPolyendPatternBrowser"})
  table.insert(buttons, {"Polyend Slice Switcher", "PakettiPolyendSliceSwitcherCreateDialog"})
  table.insert(buttons, {"Quick Flicks", "PakettiQuickFlicksShowDialog"})
  table.insert(buttons, {"Sample Visualizer", "pakettiSampleVisualizerDialog"})
  table.insert(buttons, {"Set EditStep&Enter", "pakettiEditStepDialog"})
  table.insert(buttons, {"Set Pattern/Phrase Length", "pakettiLengthDialog"})
  table.insert(buttons, {"Slab'o'Patterns", "PakettiSlabOPatternsToggle"})
  table.insert(buttons, {"SlicePro Config", "SliceProConfigDialog"})
  table.insert(buttons, {"SliceSafely", "SliceSafelyDialog"})
  table.insert(buttons, {"Sononymph", function() SononymphStart(true) end})
  table.insert(buttons, {"Stem Slice Randomizer", "pakettiStemSliceRandomizerDialog"})
  table.insert(buttons, {"Stem Slicer", "pakettiStemSlicerDialog"})
  table.insert(buttons, {"Subdivision Calculator", "show_subdivision_calculator_dialog"})
  table.insert(buttons, {"Switch Note Instrument Dialog", "pakettiSwitchNoteInstrumentDialog"})
  table.insert(buttons, {"Switcharoo", "PakettiSwitcharoo_CreateDialog"})
  -- "Track Mapping" removed: the dialog at PakettiPolyendPatternData.lua:1642 is a sub-dialog
  -- inside import_pattern_to_renoise(pattern_data, target_pattern_index, track_mapping, filepath)
  -- and requires real import args — it cannot be opened standalone. If a standalone version
  -- is wanted, a wrapper function needs to be written first.
  table.insert(buttons, {"Transpose Block", "show_transpose_block_dialog"})
  table.insert(buttons, {"Tuning Selection", "show_tuning_selection_dialog"})
  table.insert(buttons, {"Wavetable", "show_wavetable_dialog"})
  table.insert(buttons, {"Wonkify Advanced", "PakettiWonkifyDialog"})
  table.insert(buttons, {"Wonkify Quick", "PakettiWonkifyQuickDialog"})
  table.insert(buttons, {"ZDxx Pattern Delay", "show_zdxx_dialog"})
  table.insert(buttons, {"Zero Crossings Advanced", "PakettiZeroCrossingsAdvancedDialog"})

  return buttons
end

-- Dialog of dialogs state variables (autocomplete-style)
local dod_current_search_text = ""
local dod_filtered_buttons = {}
local dod_selected_index = 1
local dod_search_display_text = nil
local dod_status_text = nil
local dod_button_widgets = {}
local dod_keyhandler = nil
-- Sanitize on load: any stored value < 3 (legacy / accidental) snaps to 3
-- and is re-saved, so it cannot crash the dialog on next open.
local _dod_pref = preferences.pakettiDialogOfDialogsColumnsPerRow.value
if not _dod_pref or _dod_pref < 3 then
  preferences.pakettiDialogOfDialogsColumnsPerRow.value = 3
  preferences:save_as("preferences.xml")
  _dod_pref = 3
end
local dod_buttons_per_row = _dod_pref  -- User-configurable buttons per row, loaded from preferences
local dod_columns_valuebox = nil

-- Function to update dialog of dialogs search display
function update_dod_search_display()
  if dod_search_display_text then
    dod_search_display_text.text = "'" .. dod_current_search_text .. "'"
  end
end

-- Function to update dialog of dialogs suggestions
function update_dod_suggestions()
  local button_list = create_button_list()
  
  -- Apply filtering if search text is provided
  if dod_current_search_text ~= "" then
    dod_filtered_buttons = PakettiFuzzySearchUtil(button_list, dod_current_search_text, {
      search_type = "substring",
      field_extractor = function(button_def)
        return {button_def[1]} -- Search in button name only
      end
    })
  else
    dod_filtered_buttons = button_list
  end
  
  -- Reset selection
  dod_selected_index = (#dod_filtered_buttons > 0) and 1 or 0
  
  -- Update status text
  if dod_status_text then
    local max_buttons_to_show = 6 * 20  -- buttons_per_row * max_visible_rows
    local visible_count = math.min(#dod_filtered_buttons, max_buttons_to_show)
    local status_msg = string.format("(%d matches)", #dod_filtered_buttons)
    
    if dod_current_search_text ~= "" then
      status_msg = string.format("'%s' - %d matches", dod_current_search_text, #dod_filtered_buttons)
    end
    
    if #dod_filtered_buttons > max_buttons_to_show then
      status_msg = status_msg .. string.format(" - Showing first %d", visible_count)
    end
    
    if #dod_filtered_buttons > 0 and dod_selected_index > 0 then
      status_msg = status_msg .. string.format(" - Item %d selected", dod_selected_index)
    end
    dod_status_text.text = status_msg
  end
  
  -- Update button display
  update_dod_button_display()
end

-- Function to update button display (MAINTAINS FIXED GRID SIZE)
function update_dod_button_display()
  local button_index = 1
  local max_buttons_to_show = dod_buttons_per_row * math.ceil(120 / dod_buttons_per_row)  -- buttons_per_row * max_visible_rows
  
  for row_idx, row_buttons in ipairs(dod_button_widgets) do
    for col_idx, button in ipairs(row_buttons) do
      if button_index <= #dod_filtered_buttons and button_index <= max_buttons_to_show then
        local button_def = dod_filtered_buttons[button_index]
        button.text = button_def[1]
        button.visible = true
        button.active = true  -- Enable clicking
        
        -- Set deep purple background for selected button
        if button_index == dod_selected_index then
          button.color = {0x80, 0x00, 0x80} -- Deep purple (selected)
        else
          button.color = {0x00, 0x00, 0x00} -- Default (black/transparent)
        end
      else
        -- Empty button but ALWAYS VISIBLE to maintain fixed grid
        button.text = ""
        button.visible = true  -- KEEP VISIBLE to maintain grid size
        button.active = false  -- Disable clicking
        button.color = {0x00, 0x00, 0x00} -- Default color
      end
      button_index = button_index + 1
    end
  end
end

-- Function to move selection left (previous item in row)
function move_dod_selection_left()
  local buttons_per_row = dod_buttons_per_row
  local max_buttons_to_show = buttons_per_row * math.ceil(120 / buttons_per_row)
  local visible_count = math.min(#dod_filtered_buttons, max_buttons_to_show)
  if visible_count > 0 then
    if dod_selected_index <= 1 then
      dod_selected_index = visible_count -- Wrap to last item
    else
      dod_selected_index = dod_selected_index - 1
    end
    print("DOD: Selection moved left to index " .. dod_selected_index)
    update_dod_button_display()
    update_dod_status_text()
  end
end

-- Function to move selection right (next item in row)
function move_dod_selection_right()
  local buttons_per_row = dod_buttons_per_row
  local max_buttons_to_show = buttons_per_row * math.ceil(120 / buttons_per_row)
  local visible_count = math.min(#dod_filtered_buttons, max_buttons_to_show)
  if visible_count > 0 then
    if dod_selected_index >= visible_count then
      dod_selected_index = 1 -- Wrap to first item
    else
      dod_selected_index = dod_selected_index + 1
    end
    print("DOD: Selection moved right to index " .. dod_selected_index)
    update_dod_button_display()
    update_dod_status_text()
  end
end

-- Function to move selection up (previous row)
function move_dod_selection_up()
  local buttons_per_row = dod_buttons_per_row
  local max_buttons_to_show = buttons_per_row * math.ceil(120 / buttons_per_row)
  local visible_count = math.min(#dod_filtered_buttons, max_buttons_to_show)
  if visible_count > 0 then
    local new_index = dod_selected_index - buttons_per_row
    if new_index < 1 then
      -- Calculate position in last possible row
      local current_col = ((dod_selected_index - 1) % buttons_per_row) + 1
      local last_row_start = math.floor((visible_count - 1) / buttons_per_row) * buttons_per_row + 1
      new_index = math.min(last_row_start + current_col - 1, visible_count)
    end
    dod_selected_index = new_index
    print("DOD: Selection moved up to index " .. dod_selected_index)
    update_dod_button_display()
    update_dod_status_text()
  end
end

-- Function to move selection down (next row)
function move_dod_selection_down()
  local buttons_per_row = dod_buttons_per_row
  local max_buttons_to_show = buttons_per_row * math.ceil(120 / buttons_per_row)
  local visible_count = math.min(#dod_filtered_buttons, max_buttons_to_show)
  if visible_count > 0 then
    local new_index = dod_selected_index + buttons_per_row
    if new_index > visible_count then
      -- Go to same column in first row
      local current_col = ((dod_selected_index - 1) % buttons_per_row) + 1
      new_index = current_col
    end
    dod_selected_index = new_index
    print("DOD: Selection moved down to index " .. dod_selected_index)
    update_dod_button_display()
    update_dod_status_text()
  end
end

-- Helper function to update status text (extracted to avoid duplication)
function update_dod_status_text()
  if dod_status_text then
    local max_buttons_to_show = dod_buttons_per_row * math.ceil(120 / dod_buttons_per_row)  -- buttons_per_row * max_visible_rows
    local visible_count = math.min(#dod_filtered_buttons, max_buttons_to_show)
    local status_msg = string.format("(%d matches)", #dod_filtered_buttons)
    
    if dod_current_search_text ~= "" then
      status_msg = string.format("'%s' - %d matches", dod_current_search_text, #dod_filtered_buttons)
    end
    
    if #dod_filtered_buttons > max_buttons_to_show then
      status_msg = status_msg .. string.format(" - Showing first %d", visible_count)
    end
    
    if #dod_filtered_buttons > 0 and dod_selected_index > 0 then
      status_msg = status_msg .. string.format(" - Item %d selected", dod_selected_index)
    end
    dod_status_text.text = status_msg
  end
end

-- Function to execute selected dialog
function execute_dod_selection()
  if dod_selected_index > 0 and dod_selected_index <= #dod_filtered_buttons then
    local button_def = dod_filtered_buttons[dod_selected_index]
    local func = button_def[2]
    
    -- Execute the function (keep dialog open)
    -- Use rawget to bypass Renoise's strict global metatable — prevents
    -- "variable 'X' is not declared" errors if a function doesn't exist
    if type(func) == "function" then
      func()
    else
      local global_func = rawget(_G, func)
      if global_func then
        global_func()
      else
        renoise.app():show_warning("Dialog function '" .. tostring(func) .. "' is not available.\nThis feature may require a newer version of Renoise.")
      end
    end
    
    print("DOD: Executed '" .. button_def[1] .. "' - dialog stays open")
  end
end

-- Function to handle button clicks in dialog of dialogs
local function handle_dod_button_click(button_index)
  dod_selected_index = button_index
  update_dod_button_display()  -- Update selection highlight
  execute_dod_selection()  -- Execute but keep dialog open
end

-- Function to calculate optimal dialog width based on columns and content
function calculate_dod_dialog_width(buttons_per_row, button_list)
  -- Inspect EVERY button in the list, not just the first 120 — otherwise
  -- columns sized off the early items would clip later, longer names.
  local total_buttons = #button_list
  local max_visible_rows = math.ceil(total_buttons / buttons_per_row)

  local column_widths = {}
  local total_button_width = 0

  for col = 1, buttons_per_row do
    local max_length = 0
    for row = 0, max_visible_rows - 1 do
      local button_index = row * buttons_per_row + col
      if button_index <= total_buttons then
        local text_length = #button_list[button_index][1]
        if text_length > max_length then
          max_length = text_length
        end
      end
    end
    column_widths[col] = math.max(80, math.min(200, max_length * 7 + 16))
    total_button_width = total_button_width + column_widths[col]
  end

  local dialog_width = math.max(600, math.min(1800, total_button_width))
  return dialog_width, column_widths
end

-- Function to create buttons from the list with optional filtering (now autocomplete-style)
function pakettiDialogOfDialogs(search_query, custom_keyhandler)
  search_query = search_query or ""
  dod_current_search_text = search_query
  local vb = renoise.ViewBuilder()  -- Create fresh ViewBuilder instance to avoid ID conflicts
  
  -- Initialize filtered buttons - ALWAYS show all dialogs initially
  local button_list = create_button_list()
  
  -- ENSURE we always show all dialogs when no search query
  if search_query and search_query ~= "" then
    dod_filtered_buttons = PakettiFuzzySearchUtil(button_list, search_query, {
      search_type = "substring",
      field_extractor = function(button_def)
        return {button_def[1]} -- Search in button name only
      end
    })
  else
    -- Show ALL dialogs by default
    dod_filtered_buttons = button_list
  end
  
  -- Ensure we have buttons and valid selection
  if #dod_filtered_buttons > 0 then
    dod_selected_index = 1
  else
    dod_selected_index = 0
  end
  
  -- Calculate dialog width and column widths based on current settings
  local buttons_per_row = dod_buttons_per_row  -- User-configurable buttons per row
  local BUTTON_HEIGHT = 20  -- Normal button height like Renoise default

  -- Auto-clamp columns UP if the resulting grid would be taller than the
  -- screen. Renoise rejects content views taller than the screen with
  -- "view layout is broken". We never overwrite the user's preference —
  -- this only widens the grid for the current render.
  local MAX_CONTENT_HEIGHT = 720       -- safe for 800px-tall displays
  local HEADER_HEIGHT = 80              -- search/columns/status row + margins
  local PER_ROW_HEIGHT = BUTTON_HEIGHT + 2
  local available_rows = math.floor((MAX_CONTENT_HEIGHT - HEADER_HEIGHT) / PER_ROW_HEIGHT)
  if available_rows < 1 then available_rows = 1 end
  if math.ceil(#dod_filtered_buttons / buttons_per_row) > available_rows then
    buttons_per_row = math.ceil(#dod_filtered_buttons / available_rows)
    if buttons_per_row > 12 then buttons_per_row = 12 end  -- valuebox max
  end

  local max_visible_rows = math.ceil(#dod_filtered_buttons / buttons_per_row)
  local max_buttons_to_show = #dod_filtered_buttons

  -- Calculate optimal dialog width and column widths
  local dialog_width, column_widths = calculate_dod_dialog_width(buttons_per_row, button_list)
  
  dod_button_widgets = {}
  local rows = {}
  local button_index = 1
  
  -- Create a FIXED-SIZE button grid that never changes dimensions
  for row = 1, max_visible_rows do
    local current_row = {}
    local row_buttons = {}
    
    -- Always create ALL buttons for EVERY row to maintain fixed grid size
    for col = 1, buttons_per_row do
      if button_index <= #dod_filtered_buttons then
        local button_text = dod_filtered_buttons[button_index][1]
        local current_index = button_index
        
        local button = vb:button{
          text = button_text,
          width = column_widths[col],  -- Use column-specific width
          height = BUTTON_HEIGHT,
          visible = true,  -- Show button with content
          color = (button_index == dod_selected_index) and {0x80, 0x00, 0x80} or {0x00, 0x00, 0x00},
          notifier = function()
            handle_dod_button_click(current_index)
          end
        }
        
        table.insert(current_row, button)
        table.insert(row_buttons, button)
        button_index = button_index + 1
      else
        -- Create VISIBLE empty button to maintain FIXED grid structure
        local placeholder = vb:button{
          text = "",
          width = column_widths[col],  -- Use column-specific width
          height = BUTTON_HEIGHT,
          visible = true,  -- ALWAYS visible to maintain grid size
          active = false,  -- But disabled so can't be clicked
          color = {0x00, 0x00, 0x00}  -- Default color
        }
        table.insert(current_row, placeholder)
        table.insert(row_buttons, placeholder)
      end
    end
    
    table.insert(dod_button_widgets, row_buttons)
    table.insert(rows, vb:row(current_row))
  end
  
  local auto_clamped = buttons_per_row ~= dod_buttons_per_row
  local status_text_value = string.format("%d matches", #dod_filtered_buttons)
  if auto_clamped then
    status_text_value = status_text_value ..
      string.format("  (auto-fit %d cols — your pref %d would not fit screen)",
        buttons_per_row, dod_buttons_per_row)
  end

  return vb:column{
    margin = 6,
    spacing = 4,
    -- Single header row: search input, columns valuebox, status — all on one line
    vb:row{
      spacing = 8,
      vb:text{ text = "Search:", width = 50, font = "bold", style = "strong" },
      (function()
        dod_search_display_text = vb:text{
          width = 260,
          text = "'" .. dod_current_search_text .. "'",
          style = "strong"
        }
        return dod_search_display_text
      end)(),
      vb:text{ text = "Cols:", width = 36, font = "bold", style = "strong" },
      (function()
        dod_columns_valuebox = vb:valuebox{
          min = 3,   -- Cols < 3 produces a vertical wall taller than screens
          max = 12,
          value = dod_buttons_per_row,
          width = 50,
          notifier = function(value)
            if value < 3 then value = 3 end  -- defence in depth
            dod_buttons_per_row = value
            preferences.pakettiDialogOfDialogsColumnsPerRow.value = value
            preferences:save_as("preferences.xml")
            rebuild_dod_dialog()
          end
        }
        return dod_columns_valuebox
      end)(),
      (function()
        dod_status_text = vb:text{
          text = status_text_value,
          font = "bold",
          style = "strong"
        }
        return dod_status_text
      end)(),
    },

    vb:column{
      style = "group",
      width = dialog_width,
      margin = 4,
      spacing = 2,
      unpack(rows)
    }
  }
end

-- Function to rebuild dialog when columns per row changes
function rebuild_dod_dialog()
  if dialog_of_dialogs and dialog_of_dialogs.visible then
    local button_list = create_button_list()
    local dialog_count = #button_list
    
    -- Close current dialog
    dialog_of_dialogs:close()
    
    -- Recreate with new layout
    dialog_of_dialogs = renoise.app():show_custom_dialog(
      string.format("Paketti Dialog of Dialogs (%d)", dialog_count), 
      pakettiDialogOfDialogs(dod_current_search_text, dod_keyhandler), 
      dod_keyhandler
    )
    
    -- Set focus to Renoise after dialog opens for key capture
    renoise.app().window.active_middle_frame = renoise.app().window.active_middle_frame
  end
end

function pakettiDialogOfDialogsToggle()
  if dialog_of_dialogs and dialog_of_dialogs.visible then
    dialog_of_dialogs:close()
    dialog_of_dialogs = nil
  else
    -- Count the number of dialogs in current button_list
    local button_list = create_button_list()
    local dialog_count = #button_list
    
    -- Load columns per row setting from preferences, sanitizing < 3 to 3
    dod_buttons_per_row = preferences.pakettiDialogOfDialogsColumnsPerRow.value
    if not dod_buttons_per_row or dod_buttons_per_row < 3 then
      dod_buttons_per_row = 3
      preferences.pakettiDialogOfDialogsColumnsPerRow.value = 3
      preferences:save_as("preferences.xml")
    end
    
    -- Reset search state
    dod_current_search_text = ""
    dod_selected_index = 1
    
    -- Create autocomplete-style keyhandler for dialog of dialogs
    dod_keyhandler = function(dialog, key)
      print("DOD: Key pressed - name: '" .. tostring(key.name) .. "', modifiers: '" .. tostring(key.modifiers) .. "'")
      if key.name == "return" then
        print("DOD: Enter key pressed - executing selection")
        -- Execute selected dialog
        execute_dod_selection()
        return nil
      elseif key.name == "left" then
        print("DOD: Left key pressed")
        move_dod_selection_left()
        return nil
      elseif key.name == "right" then
        print("DOD: Right key pressed")
        move_dod_selection_right()
        return nil
      elseif key.name == "up" then
        print("DOD: Up key pressed")
        move_dod_selection_up()
        return nil
      elseif key.name == "down" then
        print("DOD: Down key pressed")
        move_dod_selection_down()
        return nil
      elseif key.name == "esc" then
        -- If there's text, clear it first
        if dod_current_search_text ~= "" then
          dod_current_search_text = ""
          update_dod_search_display()
          update_dod_suggestions()
          return nil
        end
        -- If no text, fall through to closer key check
      end
      
      -- Check for close key
      local closer = preferences.pakettiDialogClose.value
      if key.modifiers == "" and key.name == closer then
        dialog:close()
        dialog_of_dialogs = nil
        return nil
      elseif key.name == "back" then
        -- Remove last character (real-time like autocomplete)
        if #dod_current_search_text > 0 then
          dod_current_search_text = dod_current_search_text:sub(1, #dod_current_search_text - 1)
          update_dod_search_display()
          update_dod_suggestions()
        end
        return nil
      elseif key.name == "delete" then
        -- Clear all text (real-time)
        dod_current_search_text = ""
        update_dod_search_display()
        update_dod_suggestions()
        return nil
      elseif key.name == "space" then
        -- Add space character (real-time)
        dod_current_search_text = dod_current_search_text .. " "
        update_dod_search_display()
        update_dod_suggestions()
        return nil
      elseif string.len(key.name) == 1 then
        -- Ignore the '<' character altogether (prevents interference from shift-cmd-< etc)
        if key.name ~= "<" then
          -- Add typed character immediately (real-time like autocomplete)
          dod_current_search_text = dod_current_search_text .. key.name
          update_dod_search_display()
          update_dod_suggestions()
        end
        return nil
      else
        -- Let other keys pass through
        return key
      end
    end
    
    dialog_of_dialogs = renoise.app():show_custom_dialog(
      string.format("Paketti Dialog of Dialogs (%d)", dialog_count), 
      pakettiDialogOfDialogs("", dod_keyhandler), 
      dod_keyhandler
    )
    
    -- Set focus to Renoise after dialog opens for key capture (like autocomplete)
    renoise.app().window.active_middle_frame = renoise.app().window.active_middle_frame
  end
end

renoise.tool():add_keybinding{name="Global:Paketti:Toggle Paketti Dialog of Dialogs...",invoke=function() pakettiDialogOfDialogsToggle() end}





renoise.tool():add_keybinding{name="Global:Paketti:About Paketti/Donations...",invoke=function() pakettiAboutDonations() end}
