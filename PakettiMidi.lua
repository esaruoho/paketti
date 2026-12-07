--- This is the way
-- function(message) if message:is_trigger() then

-- Helper function to clean device names for MIDI mapping names
local function clean_device_name(name)
  if not name then return "" end
  -- Remove special characters and spaces, keep alphanumeric and some basic punctuation
  -- Replace spaces and special chars with underscores
  local cleaned = name:gsub("[^%w%s%-]", ""):gsub("%s+", "_")
  return cleaned
end


-------------------------------------------------------------------------------------------------------------------------------
-- Helper function for handling groove settings
function handle_groove_setting(midi_message, indices)
  local ga = renoise.song().transport.groove_amounts
  if not renoise.song().transport.groove_enabled then 
    renoise.song().transport.groove_enabled = true 
  end
  renoise.app().window.active_lower_frame = 1
    
  local new_value
  if midi_message:is_abs_value() then
    -- For absolute values (0-127), directly map to 0-1 range
    new_value = midi_message.int_value / 127
  elseif midi_message:is_rel_value() then
    -- For relative values, adjust current value
    local change = (midi_message.int_value / 127) * 0.1 -- Scale the change to be smaller for finer control
    -- Use the first index as reference for relative changes
    new_value = math.max(0, math.min(1, ga[indices[1]] + change))
  end
    
  if new_value then
    local new_amounts = {ga[1], ga[2], ga[3], ga[4]}
    for _, index in ipairs(indices) do
      new_amounts[index] = new_value
    end
    renoise.song().transport.groove_amounts = new_amounts
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Groove Settings Groove #2&4 x[Knob]",invoke=function(midi_message) handle_groove_setting(midi_message, {2, 4}) end}

--Groove Settings, re-written and simplified by mxb
--Control Grooves with a slider
renoise.tool():add_midi_mapping{name="Paketti:Groove Settings Groove #1 x[Knob]",invoke=function(midi_message) handle_groove_setting(midi_message, {1}) end}
renoise.tool():add_midi_mapping{name="Paketti:Groove Settings Groove #2 x[Knob]",invoke=function(midi_message) handle_groove_setting(midi_message, {2}) end}
renoise.tool():add_midi_mapping{name="Paketti:Groove Settings Groove #3 x[Knob]",invoke=function(midi_message) handle_groove_setting(midi_message, {3}) end}
renoise.tool():add_midi_mapping{name="Paketti:Groove Settings Groove #4 x[Knob]",invoke=function(midi_message) handle_groove_setting(midi_message, {4}) end}
-----------------------------------------------------------------------------------------------------------------------------------------
-- Control Computer Keyboard Velocity with a slider.
renoise.tool():add_midi_mapping{name="Paketti:Computer Keyboard Velocity Slider x[Knob]",
  invoke=function(midi_message) 
    local t = renoise.song().transport
    if t.keyboard_velocity_enabled == false then 
      t.keyboard_velocity_enabled = true 
    end
    
    if midi_message:is_abs_value() then
      -- For absolute values (0-127), directly set the velocity
      t.keyboard_velocity = midi_message.int_value
    elseif midi_message:is_rel_value() then
      -- For relative values (-63 to +63), adjust current velocity
      local new_value = t.keyboard_velocity + midi_message.int_value
      -- Clamp between 0 and 127
      t.keyboard_velocity = math.max(0, math.min(127, new_value))
    end
  end}

-- Destructively control Sample volume with a slider
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Volume x[Slider]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      -- For absolute values (0-127), scale to 0-1 range
      sample.volume = midi_message.int_value / 127
    elseif midi_message:is_rel_value() then
      -- For relative values (-63 to +63), adjust current volume
      local new_value = sample.volume + (midi_message.int_value / 127)
      -- Clamp between 0 and 1
      sample.volume = math.max(0, math.min(1, new_value))
    end
  end}

renoise.tool():add_midi_mapping{name="Paketti:Delay Column (DEPRECATED) x[Slider]",
  invoke=function(midi_message)
    local track = renoise.song().selected_track
    local note_column = renoise.song().selected_note_column
    
    if not note_column then
      renoise.app():show_status("No note column selected")
      return
    end
    
    -- Ensure delay column is visible
    track.delay_column_visible = true
    renoise.app().window.active_middle_frame = 1
    
    if midi_message:is_abs_value() then
      -- For absolute values (0-127), scale to 0-256 range (Renoise delay range)
      note_column.delay_value = math.floor(midi_message.int_value * 2)
    elseif midi_message:is_rel_value() then
      -- For relative values (-63 to +63), adjust current delay
      local new_value = note_column.delay_value + (midi_message.int_value * 2)
      -- Clamp between 0 and 256
      note_column.delay_value = math.max(0, math.min(256, new_value))
    end
  end}
-------------------------------------------------------------------------------------------------------------------------------------
--Midi Mapping for Metronome On/Off Toggle
renoise.tool():add_midi_mapping{name="Paketti:Metronome On/Off x[Toggle]",invoke=function(message) if message:is_trigger() then MetronomeOff() end end}
--Midi Mapping for Expand/Collapse
renoise.tool():add_midi_mapping{name="Paketti:Uncollapser",invoke=function(message) if message:is_trigger() then Uncollapser() end end}
renoise.tool():add_midi_mapping{name="Paketti:Collapser",invoke=function(message) if message:is_trigger() then Collapser() end end} 
renoise.tool():add_midi_mapping{name="Paketti:Show/Hide Pattern Matrix x[Toggle]",invoke=function(message) if message:is_trigger() then showhidepatternmatrix() end end}
-----------------------------------------------------------------------------------------------------------------------------------------
--- Show or hide pattern matrix
function MidiRecordAndFollowToggle()
local t=renoise.song().transport
local w=renoise.app().window
if t.edit_mode == true then 
t.edit_mode = false
t.follow_player = false
t.playing = false
else
t.edit_mode = true
t.follow_player = true
t.playing = true
w.active_middle_frame = renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR
w.lock_keyboard_focus = true

end
end

-- Plain play/stop toggle: if the transport is playing, stop; if not, play (from
-- the current position). No record, no follow — just start/stop.
function PakettiStartStopPlaybackToggle()
  local song = renoise.song()
  if not song then return end
  if song.transport.playing then
    song.transport:stop()
    renoise.app():show_status("Playback: stopped")
  else
    song.transport:start(renoise.Transport.PLAYMODE_CONTINUE_PATTERN)
    renoise.app():show_status("Playback: playing")
  end
end
renoise.tool():add_midi_mapping{name="Paketti:Start/Stop Playback Toggle [Trigger]",invoke=function(message) if message:is_trigger() then PakettiStartStopPlaybackToggle() end end}
renoise.tool():add_keybinding{name="Global:Paketti:Start/Stop Playback Toggle",invoke=function() PakettiStartStopPlaybackToggle() end}

renoise.tool():add_midi_mapping{name="Paketti:Record and Follow and Start/Stop Playback x[Toggle]",invoke=function(message) if message:is_trigger() then MidiRecordAndFollowToggle() end end}

renoise.tool():add_midi_mapping{name="Paketti:Record and Follow and Start/Stop Playback On/Off x[Knob]",invoke=function(midi_message) 
--Aided by dblue
local t=renoise.song().transport
local w=renoise.app().window
if (midi_message.int_value == 127) then t.edit_mode = true t.follow_player = true t.playing = true
  w.active_middle_frame = renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR 
  w.lock_keyboard_focus = true
else end
if (midi_message.int_value == 0) then t.edit_mode = false t.follow_player = false t.playing = false
else end

    if (midi_message.int_value >= 100) then
      t.edit_mode = true
      t.follow_player = true 
      w.active_middle_frame = renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR 
      w.lock_keyboard_focus = true      
    else 
      t.edit_mode = false
      t.follow_player = false
    end
end}
---------------------------------------------------------------------------------------------------------------------------
--Record Quantize On/Off for Midi_Mapping
renoise.tool():add_midi_mapping{name="Paketti:Record Quantize On/Off x[Toggle]",
invoke=function(message) if message:is_trigger() then
  if renoise.song().transport.record_quantize_enabled==true then
     renoise.song().transport.record_quantize_enabled=false
  else
     renoise.song().transport.record_quantize_enabled=true
   end end
end}
-----------------------------------------------------------------------------------------------------------------------------------------
renoise.tool():add_midi_mapping{name="Paketti:Impulse Tracker F7 Start Playback from Cursor Row x[Toggle]",  invoke=function(message) if message:is_trigger() then ImpulseTrackerPlayFromLine() end end}
renoise.tool():add_midi_mapping{name="Paketti:Impulse Tracker Toggle Marker Position (CTRL-F7) x[Toggle]",  invoke=function(message) if message:is_trigger() then PakettiCaptureMarkerPosition() end end}
renoise.tool():add_midi_mapping{name="Paketti:Stop Playback (Panic) x[Toggle]",  invoke=function(message) if message:is_trigger() then  ImpulseTrackerStop() end end}
renoise.tool():add_midi_mapping{name="Paketti:Play Current Line & Advance by EditStep x[Toggle]",invoke=function(message) if message:is_trigger() then  PlayCurrentLine() end end}
renoise.tool():add_midi_mapping{name="Paketti:Impulse Tracker Pattern (Next) x[Toggle]",invoke=function(message) if message:is_trigger() then ImpulseTrackerNextPattern() end end}
renoise.tool():add_midi_mapping{name="Paketti:Impulse Tracker Pattern (Previous) x[Toggle]",invoke=function(message) if message:is_trigger() then ImpulseTrackerPrevPattern() end end}

renoise.tool():add_midi_mapping{name="Paketti:Impulse Tracker F5 Start Playback x[Toggle]",invoke=function(message) if message:is_trigger() then  ImpulseTrackerPlaySong() end end}
renoise.tool():add_midi_mapping{name="Paketti:Impulse Tracker F8 Stop Playback (Panic) x[Toggle]",invoke=function(message) if message:is_trigger() then ImpulseTrackerStop() end end}
renoise.tool():add_midi_mapping{name="Paketti:Switch to Automation",invoke=function(message) if message:is_trigger() then  
  local w=renoise.app().window
  local raw=renoise.ApplicationWindow
if raw.MIDDLE_FRAME_MIXER == false and w.active_lower_frame == raw.LOWER_FRAME_TRACK_AUTOMATION 
then w.active_middle_frame=raw.MIDDLE_FRAME_MIXER return
else w.active_middle_frame=raw.MIDDLE_FRAME_MIXER end
showAutomation() end end}

renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice (004) x[Toggle]",invoke=function(message) if message:is_trigger() then slicerough(4) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice (008) x[Toggle]",invoke=function(message) if message:is_trigger() then slicerough(8) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice (016) x[Toggle]",invoke=function(message) if message:is_trigger() then slicerough(16) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice (032) x[Toggle]",invoke=function(message) if message:is_trigger() then slicerough(32) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice (064) x[Toggle]",invoke=function(message) if message:is_trigger() then slicerough(64) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice (128) x[Toggle]",invoke=function(message) if message:is_trigger() then slicerough(128) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice (256) x[Toggle]",invoke=function(message) if message:is_trigger() then slicerough(256) end end}

renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (002) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(2) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (004) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(4) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (008) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(8) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (016) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(16) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (032) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(32) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (064) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(64) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (128) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(128) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Phrase (256) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPhraseContinuous(256) end end}

renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (002) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(2) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (004) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(4) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (008) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(8) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (016) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(16) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (032) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(32) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (064) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(64) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (128) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(128) end end}
renoise.tool():add_midi_mapping{name="Paketti:Wipe&Slice&Pattern (256) x[Toggle]",invoke=function(message) if message:is_trigger() then WipeSliceAndPatternEqual(256) end end}

renoise.tool():add_midi_mapping{name="Paketti:Set Delay (+1) x[Toggle]",invoke=function(message) if message:is_trigger() then delayInput(1) end end}
renoise.tool():add_midi_mapping{name="Paketti:Set Delay (-1) x[Toggle]",invoke=function(message) if message:is_trigger() then delayInput(-1) end end}


-----------------------------------------------------------------------------------------------------------------------------------------
-- //TODO check that these work

renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 0 x[Toggle]",  invoke=function(message) if message:is_trigger() then selectplay(0) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 1 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(1) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 2 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(2) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 3 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(3) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 4 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(4) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 5 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(5) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 6 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(6) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 7 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(7) end end}
renoise.tool():add_midi_mapping{name="Paketti:Numpad SelectPlay 8 x[Toggle]",  invoke=function(message) if message:is_trigger() then  selectplay(8) end end}

renoise.tool():add_midi_mapping{name="Paketti:Capture Nearest Instrument and Octave",invoke=function(message) if message:is_trigger() then capture_ins_oct() end end} 
renoise.tool():add_midi_mapping{name="Paketti:Simple Play",invoke=function(message) if message:is_trigger() then simpleplay() end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Delay Increase (+1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columns(1,1) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Delay Decrease (-1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columns(-1,1) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Panning Increase (+1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columns(1,2) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Panning Decrease (-1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columns(-1,2) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Volume Increase (+1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columns(1,3) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Volume Decrease (-1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columns(-1,3) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Effect Number Increase (+1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columnspart2(1,4) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Effect Number Decrease (-1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columnspart2(-1,4) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Effect Amount Increase (+1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columnspart2(1,5) end end}
renoise.tool():add_midi_mapping{name="Paketti:Columnizer Effect Amount Decrease (-1) x[Toggle]",invoke=function(message) if message:is_trigger() then  columnspart2(-1,5) end end}

renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Loop Mode x[Knob]",
  invoke=function(midi_message)
    local value = midi_message.int_value
    local loop_modes = {
      [0] = 1,   -- No Loop
      [1] = 2,   -- Forward Loop
      [2] = 3,   -- Backward Loop
      [3] = 4    -- PingPong Loop
    }
    if value == 0 then
      renoise.song().selected_sample.loop_mode = loop_modes[0] -- No Loop
    elseif value >= 1 and value <= 63 then
      renoise.song().selected_sample.loop_mode = loop_modes[1] -- Forward Loop
    elseif value >= 64 and value <= 126 then
      renoise.song().selected_sample.loop_mode = loop_modes[2] -- Backward Loop
    elseif value == 127 then
      renoise.song().selected_sample.loop_mode = loop_modes[3] -- PingPong Loop
    end
  end
}

function selectedSampleLoopTo(loopMode)
renoise.song().selected_sample.loop_mode=loopMode
end

function toggleSelectedSampleLoopTo(loopMode)
      if renoise.song().selected_sample.loop_mode==loopMode
      then renoise.song().selected_sample.loop_mode = 1
      else renoise.song().selected_sample.loop_mode=loopMode
      end
end

renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 1 No Loop x[On]",invoke=function() selectedSampleLoopTo(1) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 2 Forward x[On]",invoke=function() selectedSampleLoopTo(2) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 3 Backward x[On]",invoke=function() selectedSampleLoopTo(3) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 4 PingPong x[On]",invoke=function() selectedSampleLoopTo(4) end}

renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 1 No Loop x[Toggle]",invoke=function() toggleSelectedSampleLoopTo(1) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 2 Forward x[Toggle]",invoke=function() toggleSelectedSampleLoopTo(2) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 3 Backward x[Toggle]",invoke=function() toggleSelectedSampleLoopTo(3) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Sample Loop to 4 PingPong x[Toggle]",invoke=function() toggleSelectedSampleLoopTo(4) end}

local function PakettiRecordToCurrentTrackTransportSetup()
  local t=renoise.song().transport
  if t.playing==false then t.playing=true end
  t.loop_block_enabled=false
  t.follow_player=true
  renoise.app().window.active_lower_frame=2
  renoise.app().window.lower_frame_is_visible=true
  -- Uncomment and refine these for specific playback position control if needed:
  -- local startpos = t.playback_pos  
  -- startpos.line = renoise.song().selected_line_index
  -- startpos.sequence = renoise.song().selected_sequence_index
  -- t.playback_pos = startpos
  -- t:start(renoise.Transport.PLAYMODE_CONTINUE_PATTERN)
end

renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track x[Toggle]",invoke=function() 
  recordtocurrenttrack()
  PakettiRecordToCurrentTrackTransportSetup()
end}

-- REPORT-CARD >> features/pedal-record.feature
function PakettiRecordToCurrentTrackPatternSyncShortcut()
  if PakettiRecordToCurrentTrackIsRecording() then
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status("Record to Current Track (Pattern Sync): stopped")
    end
    return
  end

  PakettiRecordToCurrentTrackPatternSyncMode(true)
  PakettiRecordToCurrentTrackTimestampName(true)
  if PakettiRecordToCurrentTrackStart() then
    PakettiRecordToCurrentTrackTransportSetup()
    renoise.app():show_status("Record to Current Track (Pattern Sync): recording")
  end
end

function PakettiRecordToCurrentTrackAndRowShortcut()
  if PakettiRecordToCurrentTrackIsRecording() then
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status("Record to Current Track and Row: stopped")
    end
    return
  end

  PakettiRecordToCurrentTrackSkipDefaultRow1Note(true)
  PakettiRecordToCurrentTrackPatternSyncMode(false)
  if PakettiRecordToCurrentTrackStart() then
    PakettiRecordToCurrentTrackTransportSetup()
    PakettiRecordToCurrentTrackWriteCurrentRow()
  end
end

function PakettiRecordToCurrentTrackAndRowNewTrackShortcut()
  if PakettiRecordToCurrentTrackIsRecording() then
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status("Record to Current Track and Row New Track: stopped")
    end
    return
  end

  PakettiRecordToCurrentTrackCreateFreshSequencerTrack()
  PakettiRecordToCurrentTrackSkipDefaultRow1Note(true)
  PakettiRecordToCurrentTrackPatternSyncMode(false)
  if PakettiRecordToCurrentTrackStart() then
    PakettiRecordToCurrentTrackTransportSetup()
    PakettiRecordToCurrentTrackWriteCurrentRow()
  end
end

local function PakettiPedalRecordMidiValue(message)
  if not message then
    return nil
  end

  if message.int_value ~= nil then
    return message.int_value
  end

  if message.value ~= nil then
    return math.floor((message.value * 127) + 0.5)
  end

  if message.boolean_value ~= nil then
    return message.boolean_value and 127 or 0
  end

  return nil
end

function PakettiPedalRecord(message)
  local value = PakettiPedalRecordMidiValue(message)
  if value == nil then
    return
  end

  if value == 127 then
    if PakettiRecordToCurrentTrackStart() then
      PakettiRecordToCurrentTrackTransportSetup()
      renoise.app():show_status("Pedal Record: recording")
    end
  else
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status("Pedal Record: stopped")
    end
  end
end

-- Pattern-sync pedal: forces Sample Recorder Pattern Sync on and names the take
-- with a timestamp (Renoise does not expose the audio input source to Lua, so we
-- cannot name it after the physical input). Distinct from the plain pedal above,
-- which keeps the Overdub<NN> naming.
function PakettiPedalRecordPatternSync(message)
  local value = PakettiPedalRecordMidiValue(message)
  if value == nil then
    return
  end

  if value == 127 then
    if not PakettiRecordToCurrentTrackIsRecording() then
      PakettiRecordToCurrentTrackPatternSyncMode(true)
      PakettiRecordToCurrentTrackTimestampName(true)
    end
    if PakettiRecordToCurrentTrackStart() then
      PakettiRecordToCurrentTrackTransportSetup()
      renoise.app():show_status("Pedal Record (Pattern Sync): recording")
    end
  else
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status("Pedal Record (Pattern Sync): stopped")
    end
  end
end

function PakettiRecordToCurrentTrackWriteCurrentRow()
  local song = renoise.song()
  local track = song.selected_track

  if track.type ~= renoise.Track.TRACK_TYPE_SEQUENCER then
    renoise.app():show_status("Record to Current Track and Row: select a sequencer track")
    return false
  end

  if track.visible_note_columns < 1 then
    track.visible_note_columns = 1
  end

  local column_index = song.selected_note_column_index
  if not column_index or column_index < 1 then
    column_index = 1
    song.selected_note_column_index = 1
  end

  if column_index > track.visible_note_columns then
    track.visible_note_columns = column_index
  end

  local line = song.selected_pattern.tracks[song.selected_track_index].lines[song.selected_line_index]
  local note_column = line.note_columns[column_index]
  note_column.note_string = "C-4"
  note_column.instrument_value = song.selected_instrument_index - 1

  renoise.app():show_status(string.format(
    "Record to Current Track and Row: wrote C-4 %02X",
    song.selected_instrument_index - 1))
  return true
end

function PakettiRecordToCurrentTrackCreateFreshSequencerTrack()
  local song = renoise.song()
  local insert_index

  if song.selected_track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
    insert_index = math.min(song.selected_track_index + 1, song.sequencer_track_count + 1)
  else
    insert_index = song.sequencer_track_count + 1
  end

  song:insert_track_at(insert_index)
  song.selected_track_index = insert_index
  song.selected_track.visible_note_columns = 1
  renoise.app():show_status(string.format(
    "Record to Current Track and Row: created sequencer track %02d",
    insert_index))
  return insert_index
end

function PakettiPedalRecordAndWriteRow(message)
  local value = PakettiPedalRecordMidiValue(message)
  if value == nil then
    return
  end

  if value == 127 then
    if not PakettiRecordToCurrentTrackIsRecording() then
      PakettiRecordToCurrentTrackSkipDefaultRow1Note(true)
      PakettiRecordToCurrentTrackPatternSyncMode(false)
    end

    if PakettiRecordToCurrentTrackStart() then
      PakettiRecordToCurrentTrackTransportSetup()
      PakettiRecordToCurrentTrackWriteCurrentRow()
    end
  else
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status("Record to Current Track and Row: stopped")
    end
  end
end

function PakettiPedalRecordNewTrackAndWriteRow(message)
  local value = PakettiPedalRecordMidiValue(message)
  if value == nil then
    return
  end

  if value == 127 then
    if not PakettiRecordToCurrentTrackIsRecording() then
      PakettiRecordToCurrentTrackCreateFreshSequencerTrack()
      PakettiRecordToCurrentTrackSkipDefaultRow1Note(true)
      PakettiRecordToCurrentTrackPatternSyncMode(false)
    end

    if PakettiRecordToCurrentTrackStart() then
      PakettiRecordToCurrentTrackTransportSetup()
      PakettiRecordToCurrentTrackWriteCurrentRow()
    end
  else
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status("Record to Current Track and Row New Track: stopped")
    end
  end
end

-- REPORT-CARD >> features/pedal-record.feature
-- Momentary hold-to-record with the Sample Recorder's Pattern Sync forced OFF:
-- CC 127 (button/pedal down, or knob turned fully up) starts recording at once,
-- any lower value (release) stops it. Built for live use on a CC button.
-- skip_note=true: the take is NOT written to the pattern (no C-4, no 0G01, no
-- new track when row 1 is full) — the sample just lands in the instrument.
function PakettiPedalRecordNoSync(message, skip_note)
  local value = PakettiPedalRecordMidiValue(message)
  if value == nil then
    return
  end
  local label = skip_note and "Record to Current Track (No Sync) (No Note)" or "Record to Current Track (No Sync)"

  if value == 127 then
    if PakettiRecordToCurrentTrackIsRecording() then return end
    PakettiRecordToCurrentTrackPatternSyncMode(false)
    PakettiRecordToCurrentTrackSkipDefaultRow1Note(skip_note == true)
    if PakettiRecordToCurrentTrackStart() then
      PakettiRecordToCurrentTrackTransportSetup()
      renoise.app():show_status(label .. ": recording")
    end
  else
    if PakettiRecordToCurrentTrackStop() then
      renoise.app():show_status(label .. ": stopped")
    end
  end
end

-- Keyboard toggle version: first press starts, second press stops.
function PakettiRecordToCurrentTrackNoSyncNoNoteShortcut()
  if PakettiRecordToCurrentTrackIsRecording() then
    PakettiPedalRecordNoSync({int_value=0}, true)
  else
    PakettiPedalRecordNoSync({int_value=127}, true)
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (No Sync) (No Note) (Hold) x[Knob]",invoke=function(message) PakettiPedalRecordNoSync(message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (No Sync) (No Note) (Hold) (2nd) x[Knob]",invoke=function(message) PakettiPedalRecordNoSync(message, true) end}
renoise.tool():add_keybinding{name="Global:Paketti:Record to Current Track (No Sync) (No Note)",invoke=function() PakettiRecordToCurrentTrackNoSyncNoNoteShortcut() end}

renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (No Sync) (Hold) x[Knob]",invoke=function(message) PakettiPedalRecordNoSync(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (No Sync) (Hold) (2nd) x[Knob]",invoke=function(message) PakettiPedalRecordNoSync(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (Pedal) x[Knob]",invoke=function(message) PakettiPedalRecord(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (Pattern Sync) (Pedal) x[Knob]",invoke=function(message) PakettiPedalRecordPatternSync(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track and Row Pedal x[Knob]",invoke=function(message) PakettiPedalRecordAndWriteRow(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track and Row New Track Pedal x[Knob]",invoke=function(message) PakettiPedalRecordNewTrackAndWriteRow(message) end}


renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (Pedal) (2nd) x[Knob]",invoke=function(message) PakettiPedalRecord(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track (Pattern Sync) (Pedal) (2nd) x[Knob]",invoke=function(message) PakettiPedalRecordPatternSync(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track and Row Pedal (2nd) x[Knob]",invoke=function(message) PakettiPedalRecordAndWriteRow(message) end}
renoise.tool():add_midi_mapping{name="Paketti:Record to Current Track and Row New Track Pedal (2nd) x[Knob]",invoke=function(message) PakettiPedalRecordNewTrackAndWriteRow(message) end}

function PakettiPedalRecordToNewInstrument(message)
  local value = PakettiPedalRecordMidiValue(message)
  if value == nil then
    return
  end

  if value == 127 then
    if not PakettiRecordToNewInstrumentIsRecording() then
      if PakettiRecordToNewInstrumentStart() then
        renoise.app():show_status("Record to New Instrument: recording...")
      end
    end
  else
    if PakettiRecordToNewInstrumentIsRecording() then
      PakettiRecordToNewInstrumentStop()
      renoise.app():show_status("Record to New Instrument: stopped, finalizing...")
    end
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Record to New Instrument x[Toggle]",invoke=function(message)
  if message:is_trigger() then PakettiRecordToNewInstrumentToggle() end
end}
renoise.tool():add_midi_mapping{name="Paketti:Record to New Instrument (2nd) x[Toggle]",invoke=function(message)
  if message:is_trigger() then PakettiRecordToNewInstrumentToggle() end
end}
renoise.tool():add_midi_mapping{name="Paketti:Record to New Instrument (Pedal) x[Knob]",invoke=function(message)
  PakettiPedalRecordToNewInstrument(message)
end}
renoise.tool():add_midi_mapping{name="Paketti:Record to New Instrument (Pedal) (2nd) x[Knob]",invoke=function(message)
  PakettiPedalRecordToNewInstrument(message)
end}


renoise.tool():add_keybinding{name="Global:Paketti:Record to Current Track (Pattern Sync)",invoke=function() PakettiRecordToCurrentTrackPatternSyncShortcut() end}
renoise.tool():add_keybinding{name="Global:Paketti:Record to Current Track and Row",invoke=function() PakettiRecordToCurrentTrackAndRowShortcut() end}
renoise.tool():add_keybinding{name="Global:Paketti:Record to Current Track and Row New Track",invoke=function() PakettiRecordToCurrentTrackAndRowNewTrackShortcut() end}

renoise.tool():add_midi_mapping{name="Paketti:Simple Play Record Follow",invoke=function() simpleplayrecordfollow() end}

--------------
function midiEnableDSP(deviceNumber,onOrOff)
if #renoise.song().selected_track.devices < 2 then return
else 
local deviceNumberActual = deviceNumber+1
if #renoise.song().selected_track.devices < deviceNumberActual then return
else
renoise.song().selected_track.devices[deviceNumberActual].is_active = onOrOff
end
end
end

function midiToggleDSP(deviceNumber)

if #renoise.song().selected_track.devices < 2 then return
else 
local deviceNumberActual = deviceNumber+1
if #renoise.song().selected_track.devices < deviceNumberActual then return
else
if renoise.song().selected_track.devices[deviceNumberActual].is_active == true then
renoise.song().selected_track.devices[deviceNumberActual].is_active = false
else
renoise.song().selected_track.devices[deviceNumberActual].is_active = true
end
end
end
end

for i = 1, 9 do 
renoise.tool():add_midi_mapping{name="Paketti:Enable Track DSP Device 0" .. i,invoke=function() midiEnableDSP(i, true) end}
end

for i = 10, 32 do 
renoise.tool():add_midi_mapping{name="Paketti:Enable Track DSP Device " .. i,invoke=function() midiEnableDSP(i, true) end}
end


for i = 1, 9 do 
renoise.tool():add_midi_mapping{name="Paketti:Disable Track DSP Device 0" .. i,invoke=function() midiEnableDSP(i, false) end}
end

for i = 10, 32 do 
renoise.tool():add_midi_mapping{name="Paketti:Disable Track DSP Device " .. i,invoke=function() midiEnableDSP(i, false) end}
end

for i = 1, 9 do 
renoise.tool():add_midi_mapping{name="Paketti:Toggle Track DSP Device 0" .. i,invoke=function() midiToggleDSP(i) end}
end

for i = 10, 32 do 
renoise.tool():add_midi_mapping{name="Paketti:Toggle Track DSP Device " .. i,invoke=function() midiToggleDSP(i) end}
end

-------
-- Helper function to map MIDI value (1-127) to pattern position (0 to pattern_length-1)
function mapPatternPosition(midi_value, pattern_length)
  -- Ensure midi_value is 1-127
  midi_value = math.max(1, math.min(127, midi_value))
  -- Map 1-127 to 0-(pattern_length-1)
  return math.floor((midi_value - 1) * (pattern_length - 1) / 126)
end

renoise.tool():add_midi_mapping{name="Paketti:Midi Change Pattern Row Position x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local song=renoise.song()
      local pattern = song:pattern(song.selected_pattern_index)
      local pattern_length = pattern.number_of_lines
      local new_position = mapPatternPosition(message.int_value, pattern_length)
      
      -- Set the new pattern position
      renoise.song().selected_line_index = new_position + 1  -- +1 because Renoise uses 1-based indexing
      
      -- Show feedback
      renoise.app():show_status(string.format("Pattern Position: %d/%d", new_position + 1, pattern_length))
    end
  end
}

-- Direct MIDI to row mapping (0-127 maps directly to rows, capped at pattern length)
renoise.tool():add_midi_mapping{name="Paketti:Midi Change Pattern Row Position Direct x[Knob]",
  invoke=function(message)
    local song=renoise.song()
    local pattern = song:pattern(song.selected_pattern_index)
    local pattern_length = pattern.number_of_lines
    
    if message:is_abs_value() then
      -- Map MIDI value directly to row, but cap at pattern length
      local new_position = math.min(message.int_value, pattern_length - 1)
      
      -- Set the new pattern position (+1 for Renoise's 1-based indexing)
      renoise.song().selected_line_index = new_position + 1
      
      -- Show feedback
      renoise.app():show_status(string.format("Pattern Row: %d (max: %d)", new_position + 1, pattern_length))
    elseif message:is_rel_value() then
      -- Get current position
      local current_position = song.selected_line_index
      
      -- Add relative change (-63 to +63)
      local new_position = current_position + message.int_value
      
      -- Clamp to valid pattern range (1 to pattern_length)
      new_position = math.max(1, math.min(pattern_length, new_position))
      
      -- Set the new position
      renoise.song().selected_line_index = new_position
      
      -- Show feedback
      renoise.app():show_status(string.format("Pattern Row: %d (max: %d)", new_position, pattern_length))
    end
  end
}

---
renoise.tool():add_midi_mapping{name="Paketti:Midi Change EditStep 1-64 x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      -- Handle absolute values (0-127)
      midiValues(1, 64, renoise.song().transport, 'edit_step', message)
    elseif message:is_rel_value() then
      -- Handle relative values (-63 to +63)
      local current_value = renoise.song().transport.edit_step
      -- Add the relative change to current value
      local new_value = current_value + message.int_value
      -- Clamp between 1 and 64
      new_value = math.max(1, math.min(64, new_value))
      renoise.song().transport.edit_step = new_value
    end
  end}

  renoise.tool():add_midi_mapping{name="Paketti:Midi Change EditStep 0-64 x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      -- Handle absolute values (0-127)
      midiValues(0, 64, renoise.song().transport, 'edit_step', message)
    elseif message:is_rel_value() then
      -- Handle relative values (-63 to +63)
      local current_value = renoise.song().transport.edit_step
      -- Add the relative change to current value
      local new_value = current_value + message.int_value
      -- Clamp between 0 and 64
      new_value = math.max(0, math.min(64, new_value))
      renoise.song().transport.edit_step = new_value
    end
  end}

  renoise.tool():add_midi_mapping{name="Paketti:Midi Change LPB 1-64 x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      -- Pass the actual property object, not just the value
      midiValues(1, 64, renoise.song().transport, 'lpb', message)
    elseif message:is_rel_value() then
      -- Handle relative values
      local transport = renoise.song().transport
      local current_lpb = transport.lpb
      local new_lpb = current_lpb + message.int_value
      -- Clamp between 1 and 256 (Renoise max LPB)
      new_lpb = math.max(1, math.min(256, new_lpb))
      transport.lpb = new_lpb
    end
  end}



-- A function to handle MIDI input and map it to a specified range and property
function midiValues(minValue, maxValue, object, propertyName, midi_message)
  if midi_message:is_abs_value() then
    local scaledValue = scaleValue(midi_message.int_value, 0, 127, minValue, maxValue)
    object[propertyName] = math.floor(math.max(minValue, math.min(scaledValue, maxValue)))
  elseif midi_message:is_rel_value() then
    local current_value = object[propertyName]
    -- Scale the relative change appropriately for the value range
    local value_range = maxValue - minValue
    local relative_change = (midi_message.int_value / 127) * value_range
    local new_value = current_value + relative_change
    -- Clamp to valid range
    object[propertyName] = math.floor(math.max(minValue, math.min(new_value, maxValue)))
  end
end

-- Scales an input value from a given input range to a specified output range
function scaleValue(input, inputMin, inputMax, outputMin, outputMax)
  local scale = (outputMax - outputMin) / (inputMax - inputMin)
  local output = (input - inputMin) * scale + outputMin
  return output
end


function midiMappedEditStep(stepNumber)
renoise.song().transport.edit_step = stepNumber
end

for i=0,9 do
renoise.tool():add_midi_mapping{name="Paketti:Set EditStep to 0" .. i,invoke=function() midiMappedEditStep(i) end}
end

for i=10,64 do
renoise.tool():add_midi_mapping{name="Paketti:Set EditStep to " .. i,invoke=function() midiMappedEditStep(i) end}
end
------
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Group (Previous)",invoke=function(message) if message:is_trigger() then selectPreviousGroupTrack() end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Group (Next)",invoke=function(message) if message:is_trigger() then  selectNextGroupTrack() end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track (Previous)",invoke=function(message) if message:is_trigger() then  selectPreviousTrack() end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track (Next)",invoke=function(message) if message:is_trigger() then  selectNextTrack() end end}
-----
-- Retrieve all group track indices
function groupTrackIndices()
    local song=renoise.song()
    local indices = {}
    for i = 1, #song.tracks do
        if song.tracks[i].type == renoise.Track.TRACK_TYPE_GROUP then
            table.insert(indices, i)
        end
    end
    return indices
end

-- Function to select a group track by index
function selectGroupTrackByIndex(index)
    local song=renoise.song()
    local groups = groupTrackIndices()
    if #groups > 0 and index >= 1 and index <= #groups then
        song.selected_track_index = groups[index]
    end
end

-- Handle MIDI input and map it to group track selection
function changeGroupTrackWithMidi(message)
    if message:is_abs_value() then
        local group_count = #groupTrackIndices()
        local index = scaleValue(message.int_value, 0, 127, 1, group_count)
        selectGroupTrackByIndex(math.floor(index))
    elseif message:is_rel_value() then
        -- Handle relative values
        local song = renoise.song()
        local groups = groupTrackIndices()
        if #groups == 0 then return end
        
        -- Find current group track index in the groups array
        local current_track_index = song.selected_track_index
        local current_group_index = nil
        for i, group_track_index in ipairs(groups) do
            if group_track_index == current_track_index then
                current_group_index = i
                break
            end
        end
        
        -- If current track is not a group, select first group
        if not current_group_index then
            selectGroupTrackByIndex(1)
            return
        end
        
        -- Calculate new group index
        local new_group_index = current_group_index + message.int_value
        -- Clamp between 1 and group count
        new_group_index = math.max(1, math.min(#groups, new_group_index))
        selectGroupTrackByIndex(new_group_index)
    end
end


renoise.tool():add_midi_mapping{name="Paketti:Midi Select Group Tracks x[Knob]",invoke=changeGroupTrackWithMidi}
--------
--
renoise.tool():add_midi_mapping{name="Paketti:Midi Change Octave x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      midiValues(0, 8, renoise.song().transport, 'octave', message)
    elseif message:is_rel_value() then
      -- Handle relative values
      local transport = renoise.song().transport
      local current_octave = transport.octave
      local new_octave = current_octave + message.int_value
      -- Clamp between 0 and 8
      new_octave = math.max(0, math.min(8, new_octave))
      transport.octave = new_octave
    end
end}

renoise.tool():add_midi_mapping{name="Paketti:Midi Change Selected Track x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local trackCount = #renoise.song().tracks
      midiValues(1, trackCount, renoise.song(), 'selected_track_index', message)
    elseif message:is_rel_value() then
      -- Handle relative values
      local song = renoise.song()
      local trackCount = #song.tracks
      local current_index = song.selected_track_index
      local new_index = current_index + message.int_value
      -- Clamp between 1 and trackCount
      new_index = math.max(1, math.min(trackCount, new_index))
      song.selected_track_index = new_index
    end
end}

renoise.tool():add_midi_mapping{name="Paketti:Midi Change Selected Track DSP Device x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local deviceCount = #renoise.song().selected_track.devices
      if deviceCount < 2 then 
        renoise.app():show_status("There are no Track DSP Devices on this channel.")
      else
        midiValues(2, deviceCount, renoise.song(), 'selected_device_index', message)
      end
    elseif message:is_rel_value() then
      -- Handle relative values
      local song = renoise.song()
      local deviceCount = #song.selected_track.devices
      if deviceCount < 2 then 
        renoise.app():show_status("There are no Track DSP Devices on this channel.")
      else
        local current_index = song.selected_device_index
        local new_index = current_index + message.int_value
        -- Clamp between 2 and deviceCount
        new_index = math.max(2, math.min(deviceCount, new_index))
        song.selected_device_index = new_index
      end
    end
end}

renoise.tool():add_midi_mapping{name="Paketti:Midi Change Selected Instrument x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local instrumentCount = #renoise.song().instruments
      midiValues(1, instrumentCount, renoise.song(), 'selected_instrument_index', message)
    elseif message:is_rel_value() then
      -- Handle relative values
      local song = renoise.song()
      local instrumentCount = #song.instruments
      local current_index = song.selected_instrument_index
      local new_index = current_index + message.int_value
      -- Clamp between 1 and instrumentCount
      new_index = math.max(1, math.min(instrumentCount, new_index))
      song.selected_instrument_index = new_index
    end
end}
----------------
renoise.tool():add_midi_mapping{name="Paketti:Midi Change Selected Sample Loop 01 Start x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
    local sampleEndPosition = renoise.song().selected_sample.loop_end -1
      midiValues(1, sampleEndPosition, renoise.song().selected_sample, 'loop_start', message)
    end
end}

renoise.tool():add_midi_mapping{name="Paketti:Midi Change Selected Sample Loop 02 End x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
    local loopStart = renoise.song().selected_sample.loop_start
      midiValues(loopStart, renoise.song().selected_sample.sample_buffer.number_of_frames, renoise.song().selected_sample, 'loop_end', message)
    end
end}

renoise.tool():add_midi_mapping{name="Sample Editor:Paketti:Sample Buffer Selection 01 Start x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
    local selectionEnd=renoise.song().selected_sample.sample_buffer.selection_end
    local selectionStart=renoise.song().selected_sample.sample_buffer.selection_start
    local range=renoise.song().selected_sample.sample_buffer.selection_range 
      midiValues(1, renoise.song().selected_sample.sample_buffer.number_of_frames, renoise.song().selected_sample.sample_buffer, 'selection_start', message)
    end
end}

renoise.tool():add_midi_mapping{name="Sample Editor:Paketti:Sample Buffer Selection 02 End x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
    local selectionEnd=renoise.song().selected_sample.sample_buffer.selection_end
    local selectionStart=renoise.song().selected_sample.sample_buffer.selection_start
    local range=renoise.song().selected_sample.sample_buffer.selection_range
      midiValues(1, renoise.song().selected_sample.sample_buffer.number_of_frames, renoise.song().selected_sample.sample_buffer, 'selection_end', message)
    end
end}

-- REPORT-CARD >> features/sample-slice-selection.feature
function PakettiMidiSampleBufferPointSelection(message)
  if not message:is_abs_value() then return end

  local sample = renoise.song().selected_sample
  if not sample or not sample.sample_buffer or not sample.sample_buffer.has_sample_data then
    renoise.app():show_status("No sample selected or sample buffer empty")
    return
  end

  focus_sample_editor()

  local buffer = sample.sample_buffer
  local frame = math.floor(scaleValue(message.int_value, 0, 127, 1, buffer.number_of_frames))
  frame = math.max(1, math.min(frame, buffer.number_of_frames))
  buffer.selection_range = {frame, frame}
end

renoise.tool():add_midi_mapping{name="Sample Editor:Paketti:Sample Buffer Selection Point 0-127 x[Knob]",
  invoke=function(message)
    PakettiMidiSampleBufferPointSelection(message)
  end}
----------
-- List of available automation curve functions
local automation_curves = {
  "apply_constant_automation_bottom_to_bottom", -- 0 to 0
  "apply_selection_up_linear", -- line 0..1
  "apply_exponential_automation_curveUP", -- curve 0..1
  "apply_constant_automation_top_to_top", -- 1 to 1
  "apply_selection_down_linear", -- line 1..0
  "apply_exponential_automation_curveDOWN", -- exp 1..0
  "apply_constant_automation_bottom_to_bottom", -- 0 to 0
}

-- Function to apply the selected automation curve based on index
function apply_automation_curve_by_index(index, curves)
  local curve_function_name = curves[index]
  if curve_function_name and _G[curve_function_name] then
    _G[curve_function_name]()
  end
end

renoise.tool():add_midi_mapping{name="Track Automation:Paketti:Midi Automation Curve Draw Selection x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local selected_parameter = renoise.song().selected_automation_parameter
      local curves_to_use = automation_curves
      local num_curves = #automation_curves

      -- Check if the selected automation parameter is PitchBend, Pitch, or Panning
      if selected_parameter and (
        selected_parameter.name == "PitchBend" or
        selected_parameter.name == "Pitchbend" or
        selected_parameter.name == "Pitch" or
        selected_parameter.name == "Panning"
      ) then
        -- Filter the curves for the specific parameter
        curves_to_use = {
          "set_to_center",
          "center_up_linear", -- line center->up 
          "apply_exponential_automation_curve_center_to_top", -- curve center->up
          "apply_constant_automation_top_to_top", -- max up
          "up_center_linear", -- line up->center
          "apply_exponential_automation_curve_top_to_center", -- curve up->center
          "center_down_linear", -- line center->down
          "apply_exponential_automation_curve_center_to_bottom", -- curve center->down
          "apply_constant_automation_bottom_to_bottom", -- min bottom
          "down_center_linear", -- line down->center
          "apply_exponential_automation_curve_bottom_to_center", -- curve down->center
          "set_to_center" -- set to center
        }
        num_curves = #curves_to_use
      end

      local step = 128 / num_curves
      local index = math.floor(message.int_value / step) + 1
      index = math.min(index, num_curves) -- Ensure the index is within bounds

      apply_automation_curve_by_index(index, curves_to_use)
    end
  end
}

-- Define the function to set the automation point value based on MIDI input
function midiValuesAutomation(start_point, end_point, automation, property, value)
  -- Convert MIDI value (0-127) to automation range (start_point to end_point)
  local converted_value = start_point + (value / 127) * (end_point - start_point)
  local selection_range = automation.selection_range

  if property == 'selection_start' then
    selection_range[1] = converted_value
    if selection_range[2] < selection_range[1] then
      selection_range[2] = selection_range[1]
    end
  elseif property == 'selection_end' then
    selection_range[2] = converted_value
    if selection_range[1] > selection_range[2] then
      selection_range[1] = selection_range[2]
    end
  end

  automation.selection_range = selection_range
end

renoise.tool():add_midi_mapping{name="Paketti:Midi Automation Selection 01 Start x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local automation = renoise.song().selected_pattern_track:find_automation(renoise.song().selected_automation_parameter)
      if automation then
        local start_point = 1
        local end_point = automation.length + 1
        midiValuesAutomation(start_point, end_point, automation, 'selection_start', message.int_value)
      end
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Midi Automation Selection 02 End x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local automation = renoise.song().selected_pattern_track:find_automation(renoise.song().selected_automation_parameter)
      if automation then
        local start_point = 1
        local end_point = automation.length + 1
        midiValuesAutomation(start_point, end_point, automation, 'selection_end', message.int_value)
      end
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Create New Instrument & Loop from Selection",invoke=function(message) if message:is_trigger() then create_new_instrument_from_selection() end end}
--------------

-- Global table to keep track of added MIDI mappings
local added_midi_mappings = {}

-- Function to map MIDI values to macro values with optional automation writing
function map_midi_value_to_macro_with_automation(macro_index, midi_message, write_automation)
  -- Validate macro index (1-8)
  if macro_index < 1 or macro_index > 8 then
    renoise.app():show_status("Macro index must be between 1 and 8")
    return
  end

  local song = renoise.song()
  local instrument = song.selected_instrument
  local current_value = instrument.macros[macro_index].value
  local new_value = nil

  -- Calculate new macro value (same logic as existing function)
  if midi_message:is_abs_value() then
    new_value = midi_message.int_value / 127
  elseif midi_message:is_rel_value() then
    local relative_change = midi_message.int_value / 127
    new_value = math.max(0, math.min(1, current_value + relative_change))
  end

  if not new_value then return end

  -- Always set the macro value directly
  instrument.macros[macro_index].value = new_value

  -- Write to automation or pattern if requested AND edit mode is ON
  if write_automation and song.transport.edit_mode then
    local record_mode = song.transport.record_parameter_mode
    
    if record_mode == 2 then
      -- AUTOMATION MODE: Write to automation envelope
      -- Find or create *Instr. Macros device on selected track
      local track = song.selected_track
      local macro_device = nil
      
      -- Search for existing *Instr. Macros device
      for _, device in ipairs(track.devices) do
        if device.device_path == "Audio/Effects/Native/*Instr. Macros" then
          macro_device = device
          break
        end
      end
      
      -- Create *Instr. Macros if not found
      if not macro_device then
        track:insert_device_at("Audio/Effects/Native/*Instr. Macros", 2)
        macro_device = track.devices[2]
      end
      
      -- Get the device parameter for this macro (parameters 1-8 = macros 1-8)
      local parameter = macro_device.parameters[macro_index]
      
      if parameter and parameter.is_automatable then
        local pattern_index = song.selected_pattern_index
        local track_index = song.selected_track_index
        local track_automation = song:pattern(pattern_index):track(track_index)
        
        -- Find or create automation envelope
        local envelope = track_automation:find_automation(parameter)
        if not envelope then
          envelope = track_automation:create_automation(parameter)
        end
        
        -- Determine write position based on follow_player state
        local write_line
        if song.transport.follow_player then
          write_line = song.transport.playback_pos.line
        else
          write_line = song.selected_line_index
        end
        
        -- Write automation point
        envelope:add_point_at(write_line, new_value)
      end
      
    elseif record_mode == 1 then
      -- PATTERN MODE: Write to effect columns
      local track = song.selected_track
      local pattern_index = song.selected_pattern_index
      local track_index = song.selected_track_index
      local macro_device_index = nil
      
      -- Find the *Instr. Macros device to know which effect command to use
      for i, device in ipairs(track.devices) do
        if device.device_path == "Audio/Effects/Native/*Instr. Macros" then
          macro_device_index = i
          break
        end
      end
      
      -- Create *Instr. Macros if not found
      if not macro_device_index then
        track:insert_device_at("Audio/Effects/Native/*Instr. Macros", 2)
        macro_device_index = 2
      end
      
      -- Ensure effect columns are visible
      if track.visible_effect_columns == 0 then
        track.visible_effect_columns = 1
      end
      
      -- Determine write position based on follow_player state
      local write_line
      if song.transport.follow_player then
        write_line = song.transport.playback_pos.line
      else
        write_line = song.selected_line_index
      end
      
      -- Get the pattern track and line
      local pattern_track = song:pattern(pattern_index):track(track_index)
      local line = pattern_track:line(write_line)
      
      -- Look for existing 12XX effect command to overwrite
      local target_column = nil
      local effect_column = nil
      local effect_command = string.format("1%d", macro_index) -- e.g., "12", "13", etc.
      
      -- Ensure we have enough effect columns visible for this macro
      if track.visible_effect_columns < macro_index then
        track.visible_effect_columns = macro_index
      end
      
      -- First, search for existing 12XX effect command to overwrite
      for col = 1, track.visible_effect_columns do
        effect_column = line:effect_column(col)
        if effect_column and effect_column.number_string == effect_command then
          -- Found existing 12XX command, overwrite it
          target_column = col
          break
        end
      end
      
      -- If no existing 12XX command found, use the macro's preferred column
      if not target_column then
        target_column = macro_index
        effect_column = line:effect_column(target_column)
      end
      
      -- Write macro value to the target effect column
      if effect_column then
        -- Convert macro value (0-1) to hex (00-FF)
        local hex_value = string.format("%02X", math.floor(new_value * 255 + 0.5))
        effect_column.number_string = effect_command
        effect_column.amount_string = hex_value
      end
    end
  end
end

-- Function to map MIDI values to macro values (non-writing version)
function map_midi_value_to_macro(macro_index, midi_message)
  print("MIDI Macro " .. macro_index .. " value: " .. midi_message.int_value)
  map_midi_value_to_macro_with_automation(macro_index, midi_message, false)
end

-- Static MIDI mappings for each of the 8 macros
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 1 (PitchBend)",invoke=function(midi_message) map_midi_value_to_macro(1, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 2 (Cutoff)",invoke=function(midi_message) map_midi_value_to_macro(2, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 3 (Resonance)",invoke=function(midi_message) map_midi_value_to_macro(3, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 4 (Cutoff LfoAmp)",invoke=function(midi_message) map_midi_value_to_macro(4, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 5 (Cutoff LfoFreq)",invoke=function(midi_message) map_midi_value_to_macro(5, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 6 (Overdrive)",invoke=function(midi_message) map_midi_value_to_macro(6, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 7 (ParallelCompression)",invoke=function(midi_message) map_midi_value_to_macro(7, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 8 (PB Inertia)",invoke=function(midi_message) map_midi_value_to_macro(8, midi_message) end}

renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 1 (2nd) (PitchBend)",invoke=function(midi_message) map_midi_value_to_macro(1, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 2 (2nd) (Cutoff)",invoke=function(midi_message) map_midi_value_to_macro(2, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 3 (2nd) (Resonance)",invoke=function(midi_message) map_midi_value_to_macro(3, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 4 (2nd) (Cutoff LfoAmp)",invoke=function(midi_message) map_midi_value_to_macro(4, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 5 (2nd) (Cutoff LfoFreq)",invoke=function(midi_message) map_midi_value_to_macro(5, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 6 (2nd) (Overdrive)",invoke=function(midi_message) map_midi_value_to_macro(6, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 7 (2nd) (ParallelCompression)",invoke=function(midi_message) map_midi_value_to_macro(7, midi_message) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 8 (2nd) (PB Inertia)",invoke=function(midi_message) map_midi_value_to_macro(8, midi_message) end}

-- Automation-writing versions of macro mappings
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 1 (PitchBend) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(1, midi_message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 2 (Cutoff) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(2, midi_message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 3 (Resonance) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(3, midi_message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 4 (Cutoff LfoAmp) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(4, midi_message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 5 (Cutoff LfoFreq) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(5, midi_message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 6 (Overdrive) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(6, midi_message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 7 (ParallelCompression) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(7, midi_message, true) end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Selected Instrument Macro 8 (PB Inertia) Write Automation",invoke=function(midi_message) map_midi_value_to_macro_with_automation(8, midi_message, true) end}

----------------
-- Script to map MIDI values to sample modulation set filter types in Renoise
-- Ensure this script is named 'Paketti_Midi_Change_Sample_Modulation_Set_Filter.lua'

-- Define a function to change the sample modulation set filter type based on MIDI value
function change_sample_modulation_set_filter(midi_value)
  -- Get the current song
  local song=renoise.song()
  
  -- Check if a sample and modulation set are selected
  if song.selected_sample and song.selected_sample_modulation_set then
    -- Get the available filter types
    local filter_types = song.selected_sample_modulation_set.available_filter_types
    
    -- Calculate the index in the filter types list based on the MIDI value
    local index = math.floor((midi_value / 127) * (#filter_types - 1)) + 1
    
    -- Set the filter type
    song.selected_sample_modulation_set.filter_type = filter_types[index]
    
    -- Show status message with the selected filter type
    renoise.app():show_status("Selected Filter Type: " .. filter_types[index])
  else
    -- Show status message if no sample or modulation set is selected
    renoise.app():show_status("No sample or modulation set selected")
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Midi Change Sample Modulation Set Filter",invoke=function(message)
  change_sample_modulation_set_filter(message.int_value) end}

---------
function midiprogram(change)
  local midi = renoise.song().selected_instrument.midi_output_properties
  local currentprg = midi.program
  currentprg = math.max(0, math.min(128, currentprg + change))
  renoise.song().selected_instrument.midi_output_properties.program = currentprg
  local status_text = (currentprg == 0) and "MIDI Program: OFF" or ("MIDI Program: " .. currentprg)
  renoise.app():show_status(status_text)
end

renoise.tool():add_keybinding{name="Global:Paketti:Selected Instrument Midi Program +1 (Next)",invoke=function() midiprogram(1) end}
renoise.tool():add_keybinding{name="Global:Paketti:Selected Instrument Midi Program -1 (Previous)",invoke=function() midiprogram(-1) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Instrument Midi Program +1 (Next)",invoke=function(message) if message:is_trigger() then midiprogram(1) end end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Instrument Midi Program -1 (Previous)",invoke=function(message) if message:is_trigger() then midiprogram(-1) end end}  
-----------
function pakettiMidiValuesColumn(minValue, maxValue, note_column_index, propertyName, midiInput)
  local scaledValue = pakettiScaleValuesColumn(midiInput, 0, 127, minValue, maxValue)
  local song=renoise.song()
  local selection = song.selection_in_pattern

  -- Handle cases where no note column is selected
  if renoise.song().selected_note_column_index == nil or renoise.song().selected_note_column_index == 0 then 
    note_column_index = 1
  end
  
  if selection then
    -- Loop through the selected tracks
    for track_idx = selection.start_track, selection.end_track do
      local track = song:track(track_idx)

      -- Skip group, send, or master tracks (track types 2, 3, 4)
      if track.type == renoise.Track.TRACK_TYPE_SEQUENCER  then
        local visible_note_columns = track.visible_note_columns or 0 -- Handle cases with 0 or no note columns

        -- Only process if the track has visible note columns
        if visible_note_columns > 0 then
          -- Loop through the selected lines
          for line = selection.start_line, selection.end_line do
            local line_data = song:pattern(song.selected_pattern_index):track(track_idx):line(line)
            
            -- Determine the column range for this track
            local start_column = (track_idx == selection.start_track) and selection.start_column or 1
            local end_column = (track_idx == selection.end_track) and selection.end_column or visible_note_columns

            -- Modify the note columns in the selected range
            for col_idx = start_column, end_column do
              if col_idx <= visible_note_columns then
                local note_col = line_data.note_columns[col_idx]
                if note_col then
                  note_col[propertyName] = math.floor(math.max(minValue, math.min(scaledValue, maxValue)))
                end
              end
            end
          end
        end
      end
    end
  else
    -- Single-line modification if no selection
    local track = song:track(song.selected_track_index)

    -- Skip group, send, or master tracks
    if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
      if track.visible_note_columns and track.visible_note_columns > 0 then
        local note_col = song.selected_line.note_columns[note_column_index]
        if note_col then
          note_col[propertyName] = math.floor(math.max(minValue, math.min(scaledValue, maxValue)))
        end
      end
    end
  end
end

-- Scales an input value from a given input range to a specified output range
function pakettiScaleValuesColumn(input, inputMin, inputMax, outputMin, outputMax)
  local scale = (outputMax - outputMin) / (inputMax - inputMin)
  local output = (input - inputMin) * scale + outputMin
  return output
end




-- Volume Column MIDI Mapping
renoise.tool():add_midi_mapping{name="Paketti:Midi Change 01 Volume Column Value x[Knob]",invoke=function(message)
  if message:is_abs_value() then
    local song=renoise.song()
    local selection = song.selection_in_pattern
    
    -- Check if there's an active selection in the pattern
    if selection then
      -- Iterate over all tracks in the selection
      for track_idx = selection.start_track, selection.end_track do
        local track = song:track(track_idx)
        -- Set the volume column visible if the track is a sequencer track
        if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
          track.volume_column_visible = true
        end
      end
    else
      -- If no selection, apply to the currently selected track
      local track = song.selected_track
      if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
        track.volume_column_visible = true
      end
    end
    
    -- Apply the volume value change using the pakettiMidiValuesColumn function
    pakettiMidiValuesColumn(0, 128, song.selected_note_column_index, 'volume_value', message.int_value)
  end
end}

-- Panning Column MIDI Mapping
renoise.tool():add_midi_mapping{name="Paketti:Midi Change 02 Panning Column Value x[Knob]",invoke=function(message)
  if message:is_abs_value() then
    local song=renoise.song()
    local selection = song.selection_in_pattern
    
    -- Check if there's an active selection in the pattern
    if selection then
      -- Iterate over all tracks in the selection
      for track_idx = selection.start_track, selection.end_track do
        local track = song:track(track_idx)
        -- Set the panning column visible if the track is a sequencer track
        if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
          track.panning_column_visible = true
        end
      end
    else
      -- If no selection, apply to the currently selected track
      local track = song.selected_track
      if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
        track.panning_column_visible = true
      end
    end
    
    -- Apply the panning value change using the pakettiMidiValuesColumn function
    pakettiMidiValuesColumn(0, 128, song.selected_note_column_index, 'panning_value', message.int_value)
  end
end}

-- Delay Column MIDI Mapping
renoise.tool():add_midi_mapping{name="Paketti:Midi Change 03 Delay Column Value x[Knob]",invoke=function(message)
  if message:is_abs_value() then
    local song=renoise.song()
    local selection = song.selection_in_pattern
    
    -- Check if there's an active selection in the pattern
    if selection then
      -- Iterate over all tracks in the selection
      for track_idx = selection.start_track, selection.end_track do
        local track = song:track(track_idx)
        -- Set the delay column visible if the track is a sequencer track
        if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
          track.delay_column_visible = true
        end
      end
    else
      -- If no selection, apply to the currently selected track
      local track = song.selected_track
      if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
        track.delay_column_visible = true
      end
    end
    
    -- Apply the delay value change using the pakettiMidiValuesColumn function
    pakettiMidiValuesColumn(0, 255, song.selected_note_column_index, 'delay_value', message.int_value)
  end
end}

-- Sample FX Column MIDI Mapping
renoise.tool():add_midi_mapping{name="Paketti:Midi Change 04 Sample FX Column Value x[Knob]",invoke=function(message)
  if message:is_abs_value() then
    local song=renoise.song()
    local selection = song.selection_in_pattern
    
    -- Check if there's an active selection in the pattern
    if selection then
      -- Iterate over all tracks in the selection
      for track_idx = selection.start_track, selection.end_track do
        local track = song:track(track_idx)
        -- Set the sample effects column visible if the track is a sequencer track
        if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
          track.sample_effects_column_visible = true
        end
      end
    else
      -- If no selection, apply to the currently selected track
      local track = song.selected_track
      if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
        track.sample_effects_column_visible = true
      end
    end
    
    -- Apply the sample FX value change using the pakettiMidiValuesColumn function
    pakettiMidiValuesColumn(0, 255, song.selected_note_column_index, 'effect_amount_value', message.int_value)
  end
end}

-- Function to process MIDI values and set the appropriate property
function pakettiMidiValuesEffectColumn(minValue, maxValue, effect_column_index, propertyName, midiInput)
  local scaledValue = pakettiScaleValuesColumn(midiInput, 0, 127, minValue, maxValue)
local song=renoise.song()
local selection = song.selection_in_pattern

if selection then
  for track_idx = selection.start_track, selection.end_track do
    local track = song:track(track_idx)
    local visible_note_columns = track.visible_note_columns or 0 -- Handle cases where note columns might be 0 or nil
    local visible_effect_columns = track.visible_effect_columns
    local total_visible_columns = visible_note_columns + visible_effect_columns

    -- For each line within the selected range
    for line = selection.start_line, selection.end_line do
      local line_data = song:pattern(song.selected_pattern_index):track(track_idx):line(line)

      -- Determine the column range based on track index
      local start_column = (track_idx == selection.start_track) and selection.start_column or 1
      local end_column = (track_idx == selection.end_track) and selection.end_column or total_visible_columns

      -- Adjust the selected columns to match the effect columns in this track
      for col_idx = start_column, end_column do
        if col_idx > visible_note_columns then
          local effect_col_idx = col_idx - visible_note_columns
          if effect_col_idx <= visible_effect_columns then
            -- Modify the effect column
            local effect_column = line_data.effect_columns[effect_col_idx]
            if effect_column then
              effect_column[propertyName] = math.floor(math.max(minValue, math.min(scaledValue, maxValue)))
            end
          end
        end
      end
    end
  end
else
  -- Handle single-line modification if no selection is available
  if renoise.song().selected_effect_column_index ~= 0 then 
      local effect_col_idx = renoise.song().selected_effect_column_index
      local effect_column = song.selected_line.effect_columns[effect_col_idx]
      if effect_column then
        effect_column[propertyName] = math.floor(math.max(minValue, math.min(scaledValue, maxValue)))
      end
  else 
  local effect_column = song.selected_line.effect_columns[1]
  if effect_column then
    effect_column[propertyName] = math.floor(math.max(minValue, math.min(scaledValue, maxValue)))
  end 
  end
  end

end
-- Scales an input value from a given input range to a specified output range
function pakettiScaleValuesEffectColumn(input, inputMin, inputMax, outputMin, outputMax)
  local scale = (outputMax - outputMin) / (inputMax - inputMin)
  local output = (input - inputMin) * scale + outputMin
  return output
end


renoise.tool():add_midi_mapping{name="Paketti:Midi Change 05 Effect Column Value x[Knob]",invoke=function(message)
  if message:is_abs_value() then
    if renoise.song().selected_track.visible_effect_columns == 0 then 
    renoise.song().selected_track.visible_effect_columns = 1 end
    
        pakettiMidiValuesEffectColumn(0, 255, 1, 'amount_value', message.int_value)
  end
end}


--------
-- Function to double the edit step
function PakettiEditStepDouble()
  local transport = renoise.song().transport
  local current_step = transport.edit_step
  if current_step == 0 then
    current_step = 1
  else
    current_step = current_step * 2
  end
  transport.edit_step = math.min(current_step, 64)
  renoise.app():show_status("EditStep doubled to " .. transport.edit_step)
end

-- Function to halve the edit step
function PakettiEditStepHalve()
  local transport = renoise.song().transport
  local current_step = transport.edit_step
  if current_step > 1 then
    current_step = math.floor(current_step / 2)
  end
  transport.edit_step = current_step
  renoise.app():show_status("EditStep halved to " .. transport.edit_step)
end

renoise.tool():add_midi_mapping{name="Paketti:EditStep Double x[Button]",invoke=function(message) if message:is_trigger() then PakettiEditStepDouble() end end}
renoise.tool():add_midi_mapping{name="Paketti:EditStep Halve x[Button]",invoke=function(message) if message:is_trigger() then PakettiEditStepHalve() end end}

--------
-- Slice Start/End Movement Functions

-- Helper function to find the currently selected slice marker index
function PakettiGetCurrentSliceIndex()
  local song = renoise.song()
  local selected_sample_index = song.selected_sample_index
  
  -- If we're on a slice sample (not the first sample), use that slice index
  if selected_sample_index > 1 then
    return selected_sample_index - 1
  end
  
  -- If we're on the first sample, use the selection position to determine slice
  local sample = song.selected_sample
  
  if not sample or not sample.sample_buffer or not sample.sample_buffer.has_sample_data then
    return nil
  end
  
  if #sample.slice_markers == 0 then
    return nil
  end
  
  local selection_start = sample.sample_buffer.selection_start
  local slice_markers = sample.slice_markers
  
  -- Find which slice the selection_start is in
  for i = #slice_markers, 1, -1 do
    if selection_start >= slice_markers[i] then
      return i
    end
  end
  
  return 1
end

-- Core function to move slice start by delta
function PakettiMoveSliceStart(delta)
  local song = renoise.song()
  local instrument = song.selected_instrument
  
  if not instrument or #instrument.samples == 0 then
    renoise.app():show_status("No instrument or samples available")
    return false
  end
  
  -- Always work with the first sample (which has the slice markers)
  local sample = instrument.samples[1]
  
  if not sample or not sample.sample_buffer or not sample.sample_buffer.has_sample_data then
    renoise.app():show_status("No sample data available")
    return false
  end
  
  if #sample.slice_markers == 0 then
    renoise.app():show_status("No slice markers found")
    return false
  end
  
  local slice_index = PakettiGetCurrentSliceIndex()
  if not slice_index then
    renoise.app():show_status("Could not determine current slice")
    return false
  end
  
  local slice_markers = sample.slice_markers
  local current_pos = slice_markers[slice_index]
  local min_pos, max_pos
  
  -- Calculate bounds
  if slice_index == 1 then
    min_pos = 1
    max_pos = (slice_markers[slice_index + 1] or sample.sample_buffer.number_of_frames) - 1
  elseif slice_index == #slice_markers then
    min_pos = slice_markers[slice_index - 1] + 1
    max_pos = sample.sample_buffer.number_of_frames - 1
  else
    min_pos = slice_markers[slice_index - 1] + 1
    max_pos = slice_markers[slice_index + 1] - 1
  end
  
  -- Calculate new position
  local new_pos = current_pos + delta
  new_pos = math.max(min_pos, math.min(new_pos, max_pos))
  
  -- Move the slice marker
  sample:move_slice_marker(current_pos, new_pos)
  return true
end

-- Core function to move slice end by delta
function PakettiMoveSliceEnd(delta)
  local song = renoise.song()
  local instrument = song.selected_instrument
  
  if not instrument or #instrument.samples == 0 then
    renoise.app():show_status("No instrument or samples available")
    return false
  end
  
  -- Always work with the first sample (which has the slice markers)
  local sample = instrument.samples[1]
  
  if not sample or not sample.sample_buffer or not sample.sample_buffer.has_sample_data then
    renoise.app():show_status("No sample data available")
    return false
  end
  
  if #sample.slice_markers == 0 then
    renoise.app():show_status("No slice markers found")
    return false
  end
  
  local slice_index = PakettiGetCurrentSliceIndex()
  if not slice_index then
    renoise.app():show_status("Could not determine current slice")
    return false
  end
  
  local slice_markers = sample.slice_markers
  
  -- For slice end, we need to move the NEXT marker (if it exists)
  local next_index = slice_index + 1
  if next_index > #slice_markers then
    renoise.app():show_status("Already at last slice (no end marker to move)")
    return false
  end
  
  local current_pos = slice_markers[next_index]
  local min_pos, max_pos
  
  -- Calculate bounds for the next marker
  min_pos = slice_markers[next_index - 1] + 1
  if next_index == #slice_markers then
    max_pos = sample.sample_buffer.number_of_frames - 1
  else
    max_pos = slice_markers[next_index + 1] - 1
  end
  
  -- Calculate new position
  local new_pos = current_pos + delta
  new_pos = math.max(min_pos, math.min(new_pos, max_pos))
  
  -- Move the slice marker
  sample:move_slice_marker(current_pos, new_pos)
  return true
end

-- Smart knob function for moving slice start with multiplier support
function PakettiMoveSliceStartKnob(message, multiplier)
  multiplier = multiplier or 1
  local song = renoise.song()
  local instrument = song.selected_instrument
  
  if not instrument or #instrument.samples == 0 then
    renoise.app():show_status("No instrument or samples available")
    return
  end
  
  -- Always work with the first sample (which has the slice markers)
  local sample = instrument.samples[1]
  
  if not sample or not sample.sample_buffer or not sample.sample_buffer.has_sample_data then
    renoise.app():show_status("No sample data available")
    return
  end
  
  if #sample.slice_markers == 0 then
    renoise.app():show_status("No slice markers found")
    return
  end
  
  local slice_index = PakettiGetCurrentSliceIndex()
  if not slice_index then
    renoise.app():show_status("Could not determine current slice")
    return
  end
  
  local slice_markers = sample.slice_markers
  local current_pos = slice_markers[slice_index]
  local min_pos, max_pos
  
  -- Calculate bounds
  if slice_index == 1 then
    min_pos = 1
    max_pos = (slice_markers[slice_index + 1] or sample.sample_buffer.number_of_frames) - 1
  elseif slice_index == #slice_markers then
    min_pos = slice_markers[slice_index - 1] + 1
    max_pos = sample.sample_buffer.number_of_frames - 1
  else
    min_pos = slice_markers[slice_index - 1] + 1
    max_pos = slice_markers[slice_index + 1] - 1
  end
  
  local new_pos
  
  if message:is_abs_value() then
    -- Absolute mode: scale MIDI value (0-127) to the valid range
    new_pos = min_pos + math.floor((max_pos - min_pos) * (message.int_value / 127))
  else
    -- Relative mode: adjust by the relative delta with multiplier
    local delta = message.int_value
    if delta > 64 then
      delta = delta - 128  -- Convert to negative for CCW rotation
    end
    delta = delta * multiplier
    new_pos = current_pos + delta
    new_pos = math.max(min_pos, math.min(new_pos, max_pos))
  end
  
  -- Move the slice marker
  sample:move_slice_marker(current_pos, new_pos)
  renoise.app():show_status(string.format("Slice %d start: %d", slice_index, new_pos))
end

-- Smart knob function for moving slice end with multiplier support
function PakettiMoveSliceEndKnob(message, multiplier)
  multiplier = multiplier or 1
  local song = renoise.song()
  local instrument = song.selected_instrument
  
  if not instrument or #instrument.samples == 0 then
    renoise.app():show_status("No instrument or samples available")
    return
  end
  
  -- Always work with the first sample (which has the slice markers)
  local sample = instrument.samples[1]
  
  if not sample or not sample.sample_buffer or not sample.sample_buffer.has_sample_data then
    renoise.app():show_status("No sample data available")
    return
  end
  
  if #sample.slice_markers == 0 then
    renoise.app():show_status("No slice markers found")
    return
  end
  
  local slice_index = PakettiGetCurrentSliceIndex()
  if not slice_index then
    renoise.app():show_status("Could not determine current slice")
    return
  end
  
  local slice_markers = sample.slice_markers
  
  -- For slice end, we need to move the NEXT marker (if it exists)
  local next_index = slice_index + 1
  if next_index > #slice_markers then
    renoise.app():show_status("Already at last slice (no end marker to move)")
    return
  end
  
  local current_pos = slice_markers[next_index]
  local min_pos, max_pos
  
  -- Calculate bounds for the next marker
  min_pos = slice_markers[next_index - 1] + 1
  if next_index == #slice_markers then
    max_pos = sample.sample_buffer.number_of_frames - 1
  else
    max_pos = slice_markers[next_index + 1] - 1
  end
  
  local new_pos
  
  if message:is_abs_value() then
    -- Absolute mode: scale MIDI value (0-127) to the valid range
    new_pos = min_pos + math.floor((max_pos - min_pos) * (message.int_value / 127))
  else
    -- Relative mode: adjust by the relative delta with multiplier
    local delta = message.int_value
    if delta > 64 then
      delta = delta - 128  -- Convert to negative for CCW rotation
    end
    delta = delta * multiplier
    new_pos = current_pos + delta
    new_pos = math.max(min_pos, math.min(new_pos, max_pos))
  end
  
  -- Move the slice marker
  sample:move_slice_marker(current_pos, new_pos)
  renoise.app():show_status(string.format("Slice %d end: %d", slice_index, new_pos))
end

------
-- MIDI mappings for button controls using DRY principle
local slice_button_deltas = {10, 100, 300, 500}

for _, delta in ipairs(slice_button_deltas) do
  local d = delta
  
  renoise.tool():add_midi_mapping{
    name = "Sample Editor:Paketti:Move Slice Start Left by " .. d,
    invoke = function(message) 
      if message:is_trigger() then 
        PakettiMoveSliceStart(-d)
      end 
    end
  }
  
  renoise.tool():add_midi_mapping{
    name = "Sample Editor:Paketti:Move Slice Start Right by " .. d,
    invoke = function(message) 
      if message:is_trigger() then 
        PakettiMoveSliceStart(d)
      end 
    end
  }
  
  renoise.tool():add_midi_mapping{
    name = "Sample Editor:Paketti:Move Slice End Left by " .. d,
    invoke = function(message) 
      if message:is_trigger() then 
        PakettiMoveSliceEnd(-d)
      end 
    end
  }
  
  renoise.tool():add_midi_mapping{
    name = "Sample Editor:Paketti:Move Slice End Right by " .. d,
    invoke = function(message) 
      if message:is_trigger() then 
        PakettiMoveSliceEnd(d)
      end 
    end
  }
end

-- Knob mappings for slice start/end with absolute and relative support
-- Using DRY principle to generate multiple mappings with different multipliers
local slice_knob_multipliers = {
  {name = "x1", mult = 1},
  {name = "x10", mult = 10},
  {name = "x50", mult = 50},
  {name = "x100", mult = 100}
}

for _, config in ipairs(slice_knob_multipliers) do
  local mult = config.mult  -- Capture the multiplier value explicitly
  local name = config.name
  
  renoise.tool():add_midi_mapping{
    name = "Sample Editor:Paketti:Move Slice Start x[Knob] " .. name,
    invoke = function(message) PakettiMoveSliceStartKnob(message, mult) end
  }
  renoise.tool():add_midi_mapping{
    name = "Sample Editor:Paketti:Move Slice End x[Knob] " .. name,
    invoke = function(message) PakettiMoveSliceEndKnob(message, mult) end
  }
end

-- Fine resolution knob (3 frames for testing)
renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice Start x[Knob] Fine",
  invoke = function(message) PakettiMoveSliceStartKnob(message, 3) end
}
renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice End x[Knob] Fine",
  invoke = function(message) PakettiMoveSliceEndKnob(message, 3) end
}

-- Current resolution knob (uses PakettiSliceMoveResolution global variable)
function PakettiMoveSliceStartKnobCurrentResolution(message)
  PakettiMoveSliceStartKnob(message, PakettiSliceMoveResolution)
end

function PakettiMoveSliceEndKnobCurrentResolution(message)
  PakettiMoveSliceEndKnob(message, PakettiSliceMoveResolution)
end

renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice Start x[Knob] Current Resolution",
  invoke = function(message) PakettiMoveSliceStartKnobCurrentResolution(message) end
}
renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice End x[Knob] Current Resolution",
  invoke = function(message) PakettiMoveSliceEndKnobCurrentResolution(message) end
}

--------
-- Slice Move Resolution System
-- Configurable resolution for slice movement

-- Configuration: Set your desired resolution range here
local SLICE_MOVE_RESOLUTION_MIN = 1
local SLICE_MOVE_RESOLUTION_MAX = 1000
local SLICE_MOVE_RESOLUTION_DEFAULT = 10

-- Global variable to store current resolution
PakettiSliceMoveResolution = SLICE_MOVE_RESOLUTION_DEFAULT

-- Function to change slice move resolution
function PakettiSliceMoveResolutionChange(message)
  if message:is_abs_value() then
    -- Absolute mode: map 0-127 to min-max range
    local range = SLICE_MOVE_RESOLUTION_MAX - SLICE_MOVE_RESOLUTION_MIN
    PakettiSliceMoveResolution = SLICE_MOVE_RESOLUTION_MIN + math.floor((range * message.int_value) / 127)
  else
    -- Relative mode: increment/decrement
    local delta = message.int_value
    if delta > 64 then
      delta = delta - 128
    end
    PakettiSliceMoveResolution = PakettiSliceMoveResolution + delta
    PakettiSliceMoveResolution = math.max(SLICE_MOVE_RESOLUTION_MIN, math.min(PakettiSliceMoveResolution, SLICE_MOVE_RESOLUTION_MAX))
  end
  
  renoise.app():show_status(string.format("Slice Move Resolution: %d frames", PakettiSliceMoveResolution))
end

-- Function to move slice start with current resolution
function PakettiSliceMoveStartWithResolution(message)
  if not message:is_trigger() then return end
  PakettiMoveSliceStart(PakettiSliceMoveResolution)
end

-- Function to move slice end with current resolution
function PakettiSliceMoveEndWithResolution(message)
  if not message:is_trigger() then return end
  PakettiMoveSliceEnd(PakettiSliceMoveResolution)
end

-- Function to move slice start backwards with current resolution
function PakettiSliceMoveStartBackwardWithResolution(message)
  if not message:is_trigger() then return end
  PakettiMoveSliceStart(-PakettiSliceMoveResolution)
end

-- Function to move slice end backwards with current resolution
function PakettiSliceMoveEndBackwardWithResolution(message)
  if not message:is_trigger() then return end
  PakettiMoveSliceEnd(-PakettiSliceMoveResolution)
end

-- MIDI Mappings
renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Slice Move Resolution x[Knob]",
  invoke = function(message) PakettiSliceMoveResolutionChange(message) end
}

renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice Start Forward With Resolution x[Button]",
  invoke = function(message) PakettiSliceMoveStartWithResolution(message) end
}

renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice Start Backward With Resolution x[Button]",
  invoke = function(message) PakettiSliceMoveStartBackwardWithResolution(message) end
}

renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice End Forward With Resolution x[Button]",
  invoke = function(message) PakettiSliceMoveEndWithResolution(message) end
}

renoise.tool():add_midi_mapping{
  name = "Sample Editor:Paketti:Move Slice End Backward With Resolution x[Button]",
  invoke = function(message) PakettiSliceMoveEndBackwardWithResolution(message) end
}

----------------
renoise.tool():add_midi_mapping{name="Paketti:Set Beatsync Value for Selected Sample x[Knob]",invoke=function(message) 
  if message:is_abs_value() then
  if renoise.song().selected_instrument ~= nil and renoise.song().selected_sample ~= nil then
    renoise.song().selected_sample.beat_sync_enabled=true
    midiValues(1, 128, renoise.song().selected_sample, 'beat_sync_lines', message)
  else renoise.app():show_status("There is no Instrument and no Sample.") end
  end
  end}
  renoise.tool():add_midi_mapping{name="Paketti:Set All Beatsync Values for Instrument x[Knob]",
      invoke=function(message)
        if message:is_abs_value() then
          local instrument = renoise.song().selected_instrument
          if instrument then
            -- Calculate beat sync lines value once
            local beat_sync_lines = math.floor(message.int_value * (128/127) + 0.5)
            if beat_sync_lines < 1 then beat_sync_lines = 1 end
            if beat_sync_lines > 128 then beat_sync_lines = 128 end
            
            for _, sample in ipairs(instrument.samples) do
              sample.beat_sync_enabled = true
              sample.beat_sync_lines = beat_sync_lines
            end
            renoise.app():show_status(string.format("Set beatsync to %d lines for all samples", beat_sync_lines))
          else 
            renoise.app():show_status("No instrument selected")
          end
        end
      end
    }
---
function PakettiMidiSendBang(number)
  local selected_track = renoise.song().selected_track
  local send_devices = {}
  
  -- Collect indices of all send devices on the track
  for i = 1, #selected_track.devices do
    local device = selected_track.devices[i]
    if device.device_path == "Audio/Effects/Native/#Send" or 
       device.device_path == "Audio/Effects/Native/#Multiband Send" then
      table.insert(send_devices, i)
    end
  end
  
  -- Check if there are any send devices
  if #send_devices == 0 then
    renoise.app():show_status("No send tracks available.")
    return
  end
  
  -- Check if the requested send number exists
  if #send_devices < number then
    renoise.app():show_status("The Send at " .. number .. " does not exist, doing nothing.")
    return
  end
  
  -- Toggle the is_active state of the appropriate send device
  local send_device_index = send_devices[number]
  local send_device = selected_track.devices[send_device_index]
  
  send_device.is_active = not send_device.is_active
  renoise.app():show_status("Toggled Send " .. number .. " to " .. tostring(send_device.is_active))
end

-- Setup the MIDI mappings for the first 63 sends
for i = 2, 64 do
  local actual_number = i - 1
  renoise.tool():add_midi_mapping{name="Paketti:Selected Track Send " .. string.format("%02d", actual_number) .. " On/Off Toggle",
    invoke=function(message)
      if message:is_trigger() then
        PakettiMidiSendBang(actual_number)
      end
    end
  }
end


renoise.tool():add_midi_mapping{name="Paketti:Selected Track Mute x[Toggle]",invoke=function(message) if message:is_trigger() then 
if renoise.song().tracks[renoise.song().selected_track_index].mute_state == 1 then
renoise.song().selected_track:mute()
else
renoise.song().selected_track:unmute() end end end}


for i=1,64 do
renoise.tool():add_midi_mapping{name="Paketti:Selected Track Mute " .. string.format("%02d", i) .. " x[Toggle]",invoke=function(message) if message:is_trigger() then 
if renoise.song().tracks[i] ~= nil then
if renoise.song().tracks[i].mute_state == 1 then
renoise.song().tracks[i]:mute()
else
renoise.song().tracks[i]:unmute() end end end 
renoise.app():show_status("The selected track " .. string.format("%02d", i) .. " does not exist, doing nothing.")

end}


end

---------
local previous_value = nil

-- REPORT-CARD >> features/pattern-transform-shortcuts.feature
function PakettiTransposeNotesInSelectionOrRow(transpose_amount)
  local song=renoise.song()
  local pattern = song:pattern(song.selected_pattern_index)
  local notes_changed = 0

  if song.selection_in_pattern then
    local selection = song.selection_in_pattern
    for track_idx = selection.start_track, selection.end_track do
      local track = song.tracks[track_idx]
      if track and track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
        local visible_note_columns = track.visible_note_columns
        local start_column = 1
        local end_column = visible_note_columns

        if track_idx == selection.start_track then
          start_column = math.max(start_column, selection.start_column)
        end
        if track_idx == selection.end_track then
          end_column = math.min(end_column, selection.end_column)
        end

      for line_idx = selection.start_line, selection.end_line do
          local line = pattern:track(track_idx):line(line_idx)
          for col_idx = start_column, end_column do
          local note_col = line:note_column(col_idx)
            if note_col and not note_col.is_empty and note_col.note_value < 120 then
            note_col.note_value = math.max(0, math.min(note_col.note_value + transpose_amount, 119))
              notes_changed = notes_changed + 1
            end
          end
        end
      end
    end
  else
    if song.selected_note_column_index == 0 then
      renoise.app():show_status("No note column selected for transpose")
      return
    end

    local line = song.selected_line
    local note_col = line:note_column(song.selected_note_column_index)
    if note_col and not note_col.is_empty and note_col.note_value < 120 then
      note_col.note_value = math.max(0, math.min(note_col.note_value + transpose_amount, 119))
      notes_changed = 1
    end
  end

  renoise.app().window.active_middle_frame = renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR
  renoise.app():show_status(string.format("Transposed %d note(s) by %+d", notes_changed, transpose_amount))
end

function transpose_notes_by_midi_knob(message)
  local transpose_amount = 0

  if message:is_rel_value() then
    if message.int_value > 0 then
      transpose_amount = 1
    elseif message.int_value < 0 then
      transpose_amount = -1
    end
  else
    local value = message.int_value
    if previous_value then
      local change = value - previous_value
      if change > 0 then
        transpose_amount = 1
      elseif change < 0 then
        transpose_amount = -1
      end
    end
    previous_value = value
  end

  if transpose_amount ~= 0 then
    PakettiTransposeNotesInSelectionOrRow(transpose_amount)
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Transpose Notes in Selection/Row x[Knob]",invoke=transpose_notes_by_midi_knob}
renoise.tool():add_midi_mapping{name="Paketti:Transpose Notes in Selection/Row Up (+1)",invoke=function(message) if message:is_trigger() then PakettiTransposeNotesInSelectionOrRow(1) end end}
renoise.tool():add_midi_mapping{name="Paketti:Transpose Notes in Selection/Row Down (-1)",invoke=function(message) if message:is_trigger() then PakettiTransposeNotesInSelectionOrRow(-1) end end}
renoise.tool():add_keybinding{name="Pattern Editor:Paketti:Transpose Notes in Selection/Row Up (+1)",invoke=function() PakettiTransposeNotesInSelectionOrRow(1) end}
renoise.tool():add_keybinding{name="Pattern Editor:Paketti:Transpose Notes in Selection/Row Down (-1)",invoke=function() PakettiTransposeNotesInSelectionOrRow(-1) end}
renoise.tool():add_keybinding{name="Global:Paketti:Transpose Notes in Selection/Row Up (+1)",invoke=function() PakettiTransposeNotesInSelectionOrRow(1) end}
renoise.tool():add_keybinding{name="Global:Paketti:Transpose Notes in Selection/Row Down (-1)",invoke=function() PakettiTransposeNotesInSelectionOrRow(-1) end}
-----------------
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Instrument (Next) x[Knob]",
invoke=function(message) if message:is_trigger() then
local currInst= renoise.song().selected_instrument_index
local newInst = currInst + 1
if newInst > #renoise.song().instruments then newInst = #renoise.song().instruments end
renoise.song().selected_instrument_index = newInst
end end}

renoise.tool():add_midi_mapping{name="Paketti:Change Selected Instrument (Previous) x[Knob]",
invoke=function(message) if message:is_trigger() then
local currInst= renoise.song().selected_instrument_index
local newInst = currInst - 1
if newInst < 1 then newInst = 1 end
renoise.song().selected_instrument_index = newInst
end end}



-------
-- Clamp the value between 0.0 and 1.0
local function clamp_value(value)
  return math.max(0.0, math.min(1.0, value))
end

-- Function to modify the selected device parameter directly or record to automation
function MidiSelectedAutomationParameter(number, message)
  local song=renoise.song()
  local selected_device = song.selected_device
  local playback_active = song.transport.playing
  local edit_mode = song.transport.edit_mode
  local follow_pattern = song.transport.follow_player

  -- Check if a device is selected
  if selected_device == nil then
    print("No device selected.")
    return
  end
  

  -- Validate that the parameter exists at the given index (1-128)
  local device_parameter = selected_device.parameters[number]
  if device_parameter == nil then
    print("No parameter found for index " .. number)
    return
  end

  -- Clamp the message value
  local clamped_message = clamp_value(message)

  -- Always allow editing the device parameter directly with MIDI knobs
  device_parameter.value = clamped_message
  print("Changed device parameter '" .. device_parameter.name ..
        "' directly on device '" .. selected_device.name .. "' to value: " .. tostring(clamped_message))

  -- Scenario: If Edit Mode = True, write automation
  if edit_mode then
    -- Get the selected pattern and track
    local pattern_index = song.selected_pattern_index
    local track_index = song.selected_track_index

    -- Get the track automation for the parameter
    local track_automation = song:pattern(pattern_index):track(track_index)
    local envelope = track_automation:find_automation(device_parameter)

    -- Create the automation if it doesn't exist
    if not envelope then
      envelope = track_automation:create_automation(device_parameter)
      print("Created new automation for parameter '" .. device_parameter.name ..
            "' on device '" .. selected_device.name .. "'")
    end

    -- Determine where to write automation:
    -- 1. If Playback is OFF, always write to the cursor position (selected line).
    -- 2. If Playback is ON:
    --    - If Follow Pattern is ON, write to the playhead position.
    --    - If Follow Pattern is OFF, write to the cursor position (selected line).
    local line_to_write
    if not playback_active then
      line_to_write = song.selected_line_index  -- Write to cursor if Playback is off
    elseif follow_pattern then
      line_to_write = song.transport.playback_pos.line  -- Write to playhead if Follow Pattern is on
    else
      line_to_write = song.selected_line_index  -- Write to cursor if Follow Pattern is off
    end

    -- Record the value to the automation envelope at the determined line
    envelope:add_point_at(line_to_write, clamped_message)

    -- Debug output
    print("Recorded automation parameter '" .. device_parameter.name ..
          "' on device '" .. selected_device.name ..
          "' at line " .. line_to_write ..
          " to value: " .. tostring(clamped_message))
  end
end

-- Capture the selected device parameter's existing value without requiring a
-- MIDI movement event. This is useful when a controller is already sitting at
-- the desired value and the automation lane needs an initial point.
-- REPORT-CARD >> features/section-loop-midi-capture.feature
function PakettiCaptureSelectedDeviceAutomationParameter(number)
  local song = renoise.song()
  local selected_device = song.selected_device
  local parameter = selected_device and selected_device.parameters[number]
  if not parameter then
    renoise.app():show_status("No selected device parameter at index " .. tostring(number))
    return
  end
  if not parameter.is_automatable then
    renoise.app():show_status("Selected parameter is not automatable")
    return
  end

  local track = song:pattern(song.selected_pattern_index):track(song.selected_track_index)
  local envelope = track:find_automation(parameter)
  if not envelope then envelope = track:create_automation(parameter) end

  local line_to_write = song.selected_line_index
  if song.transport.playing and song.transport.follow_player then
    line_to_write = song.transport.playback_pos.line
  end
  envelope:add_point_at(line_to_write, parameter.value)
  renoise.app():show_status(string.format(
    "Captured %s at line %d (%.3f)", parameter.name, line_to_write, parameter.value))
end

-- Generate MIDI mappings for automation parameters 001-128
for i = 1, 128 do
  renoise.tool():add_midi_mapping{name=string.format("Paketti:Selected Device Automation Parameter %03d", i),
    invoke=function(message)
      -- Normalize the MIDI message (0-127) to a range of 0.0 - 1.0
      local normalized_message = message.int_value / 127
      -- Change device parameter or record to automation based on the logic
      MidiSelectedAutomationParameter(i, normalized_message)
    end
  }
  renoise.tool():add_midi_mapping{name=string.format("Paketti:Capture Selected Device Automation Parameter %03d", i),
    invoke=function(message)
      if message:is_trigger() then PakettiCaptureSelectedDeviceAutomationParameter(i) end
    end
  }
end




------


local function clamp_value(value)
  -- Ensure the value is clamped between 0.0 and 1.0
  return math.max(0.0, math.min(1.0, value))
end

function record_midi_value(value)
  local song=renoise.song()
  local automation_parameter = song.selected_automation_parameter

  -- Check if the automation parameter is valid and automatable
  if not automation_parameter or not automation_parameter.is_automatable then
    renoise.app():show_status("Please select an automatable parameter.")
    print("No automatable parameter selected.")
    return
  end
  

  -- Find or create the automation envelope for the selected parameter
  local track_automation = song:pattern(song.selected_pattern_index):track(song.selected_track_index)
  local envelope = track_automation:find_automation(automation_parameter)
  
  if not envelope then
    envelope = track_automation:create_automation(automation_parameter)
    print("Created new automation envelope for parameter: " .. automation_parameter.name)
  end

  -- Ensure the value is clamped between 0.0 and 1.0
  local clamped_value = clamp_value(value)

  -- Check for a valid selection range
  local selection = envelope.selection_range

  -- Case 1: If not playing and a selection exists, clear the selection range and write new points
  if not song.transport.playing and selection then
    local start_line = selection[1]
    local end_line = selection[2]
    
    -- Clear the range before writing
    envelope:clear_range(start_line, end_line)
    print("Cleared automation range from line " .. start_line .. " to line " .. end_line)

    -- Write the automation points in the cleared range
    for line = start_line, end_line do
      local time = line -- Time in pattern lines
      -- Create or modify an automation point at the specified time
      envelope:add_point_at(time, clamped_value)
--      print("Added automation point at time: " .. time .. " with value: " .. tostring(clamped_value))
    end
    
    renoise.app():show_status("Automation points written to cleared selection from line " .. start_line .. " to line " .. end_line)
    return -- We return after writing to the selection range
  end

  -- Case 2: If playing, Follow Pattern is off, and a selection exists, clear the selection and write
  if song.transport.playing and not song.transport.follow_player and selection then
    local start_line = selection[1]
    local end_line = selection[2]
    
    -- Clear the range before writing
    envelope:clear_range(start_line, end_line)
    print("Cleared automation range from line " .. start_line .. " to line " .. end_line)

    -- Write the automation points in the cleared range
    for line = start_line, end_line do
      local time = line -- Time in pattern lines
      -- Create or modify an automation point at the specified time
      envelope:add_point_at(time, clamped_value)
--      print("Added automation point at time: " .. time .. " with value: " .. tostring(clamped_value))
    end
    
    renoise.app():show_status("Automation points written to cleared selection from line " .. start_line .. " to line " .. end_line)
    return -- We return after writing to the selection range
  end

  -- If no selection exists or other conditions aren't met, write to playhead
  local playhead_line = song.transport.playback_pos.line
  envelope:add_point_at(playhead_line, clamped_value)
--  renoise.app():show_status("Automation recorded at playhead: " .. playhead_line .. " with value: " .. tostring(clamped_value))
--  print("Automation recorded at playhead: " .. playhead_line .. " with value: " .. tostring(clamped_value))
end

renoise.tool():add_midi_mapping{name="Paketti:Record Automation to Selected Parameter",
  invoke=function(midi_msg)
    -- Normalize the MIDI value (0-127) to a range of 0.0 - 1.0
    renoise.song().transport.record_parameter_mode=renoise.Transport.RECORD_PARAMETER_MODE_AUTOMATION
    local normalized_value = midi_msg.int_value / 127
--    print("Received MIDI value: " .. tostring(midi_msg.int_value) .. " (normalized: " .. tostring(normalized_value) .. ")")  
    record_midi_value(normalized_value)
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Record Automation to Selected Parameter (2nd)",
  invoke=function(midi_msg)
    -- Normalize the MIDI value (0-127) to a range of 0.0 - 1.0
    renoise.song().transport.record_parameter_mode=renoise.Transport.RECORD_PARAMETER_MODE_AUTOMATION
    local normalized_value = midi_msg.int_value / 127
--    print("Received MIDI value: " .. tostring(midi_msg.int_value) .. " (normalized: " .. tostring(normalized_value) .. ")")
    
    record_midi_value(normalized_value)
  end
}



------------
-- Helper function to introduce a short delay (via the idle observer)
local idle_observable = renoise.tool().app_idle_observable
local function short_delay(callback,int_value)
  local idle_func -- Declare it beforehand
  local idle_count = 0
  idle_func = function()
  
  if int_value == 0 then
  for i, device in ipairs(track.devices) do
    if device.display_name == "Repeater" then
      device_found = true
      device_index = i
      device.is_active = false
      break
    end
  end

      
  end
  
    idle_count = idle_count + 1
    if idle_count >= 2 then -- Roughly a millisecond delay
      idle_observable:remove_notifier(idle_func)
      callback()
    end
  end
  idle_observable:add_notifier(idle_func)
end

-- Define the table for base time divisions, starting with OFF at [1], followed by divisions from 1/1 to 1/128
local base_time_divisions = {
  [1] = "OFF",  -- OFF state
  [2] = "1 / 1", [3] = "1 / 2", [4] = "1 / 4", [5] = "1 / 8", 
  [6] = "1 / 16", [7] = "1 / 32", [8] = "1 / 64", [9] = "1 / 128"
}

-- Define the modes as a list for easy cycling (Even, Triplet, Dotted)
local modes = {
  [1] = "Even",
  [2] = "Triplet",
  [3] = "Dotted"
}

renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local int_value = message.int_value

      if int_value <= 5 then
        deactivate_repeater(false) -- Pass false to not change the track name
        return -- Exit early as it's in the OFF range
      end
      update_repeater_with_midi_value(int_value, false)
    end
  end}

renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value (Name Tracks) x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local int_value = message.int_value
      if int_value <= 5 then
        deactivate_repeater(true) -- Pass true to change the track name
        return -- Exit early as it's in the OFF range
      end
      update_repeater_with_midi_value(int_value, true)
    end
  end}

-- Function to handle repeater MIDI messages for specific tracks
local function handle_track_repeater_midi(message, track_number, name_tracks)
  if message:is_abs_value() then
    renoise.song().selected_track_index = track_number
    renoise.song().selected_instrument_index = track_number
    local int_value = message.int_value
    if int_value <= 5 then
      deactivate_repeater(name_tracks)
      return -- Exit early as it's in the OFF range
    end
    update_repeater_with_midi_value(int_value, name_tracks)
  end
end

-- Track-specific repeater MIDI mappings (1-8)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value Track " .. track .. " x[Knob]",
    invoke=function(message) handle_track_repeater_midi(message, track, false) end}
end

-- Track-specific repeater MIDI mappings with name tracks (1-8)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value (Name Tracks) Track " .. track .. " x[Knob]",
    invoke=function(message) handle_track_repeater_midi(message, track, true) end}
end

-- Track-specific repeater MIDI mappings (1-8) (2nd)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value Track " .. track .. " x[Knob] (2nd)",
    invoke=function(message) handle_track_repeater_midi(message, track, false) end}
end

-- Track-specific repeater MIDI mappings with name tracks (1-8) (2nd)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value (Name Tracks) Track " .. track .. " x[Knob] (2nd)",
    invoke=function(message) handle_track_repeater_midi(message, track, true) end}
end

renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value (2nd) x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local int_value = message.int_value

      if int_value <= 5 then
        deactivate_repeater(false) -- Pass false to not change the track name
        return -- Exit early as it's in the OFF range
      end
      update_repeater_with_midi_value(int_value, false)
    end
  end}

renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Value (Name Tracks) (2nd) x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local int_value = message.int_value
      if int_value <= 5 then
        deactivate_repeater(true) -- Pass true to change the track name
        return -- Exit early as it's in the OFF range
      end
      update_repeater_with_midi_value(int_value, true)
    end
  end}

------------------------------------------------------------------------
-- Repeater Automation Envelope MIDI Mappings
------------------------------------------------------------------------

-- Helper function to find or insert a Repeater device on a track
-- Returns the device if found/inserted, nil if track doesn't support devices
function PakettiFindOrInsertRepeater(track)
  if not track then
    track = renoise.song().selected_track
  end
  if not track or not track.devices then
    renoise.app():show_status("Cannot add Repeater: no device track")
    return nil
  end
  
  -- Check if the Repeater device already exists on the track
  for i, device in ipairs(track.devices) do
    if device.display_name == "Repeater" then
      return device
    end
  end
  
  -- If no device is found, insert a new Repeater
  local ok, err = pcall(function()
    track:insert_device_at("Audio/Effects/Native/Repeater", #track.devices + 1)
  end)
  if not ok then
    renoise.app():show_status("Cannot add Repeater to this track")
    print("PakettiFindOrInsertRepeater: " .. tostring(err))
    return nil
  end
  local device = track.devices[#track.devices]
  if device.parameters[2] then
    device.parameters[2].show_in_mixer = true
  end
  print("Repeater device added for automation")
  return device
end

local PakettiRepeaterDivisions = {
  "1 / 1", "1 / 2", "1 / 4", "1 / 8",
  "1 / 16", "1 / 32", "1 / 64", "1 / 128"
}

local PakettiRepeaterModeNames = {
  [1] = "Free",
  [2] = "Even",
  [3] = "Triplet",
  [4] = "Dotted"
}

local PakettiRepeaterModeOrder = {2, 3, 4}

local function PakettiRepeaterGetMasterTrack()
  local song = renoise.song()
  local ok, master_track = pcall(function() return song.master_track end)
  if ok and master_track then return master_track end
  return song.tracks[song.sequencer_track_count + 1]
end

local function PakettiRepeaterGetTargetTrack(target)
  if target == "master" then
    return PakettiRepeaterGetMasterTrack(), "Master"
  end
  return renoise.song().selected_track, "Selected Track"
end

local function PakettiRepeaterFindDevice(track)
  if not track or not track.devices then return nil end
  for _, device in ipairs(track.devices) do
    if device.display_name == "Repeater" then
      return device
    end
  end
  return nil
end

local function PakettiRepeaterModeName(mode)
  return PakettiRepeaterModeNames[mode] or ("Mode " .. tostring(mode))
end

local function PakettiRepeaterCurrentDivisionIndex(device)
  if not device or not device.parameters[2] then return 4 end
  local current = device.parameters[2].value_string
  for index, division in ipairs(PakettiRepeaterDivisions) do
    if current == division then return index end
  end
  return 4
end

function PakettiRepeaterSetActive(target, active)
  local track, label = PakettiRepeaterGetTargetTrack(target)
  local device = active and PakettiFindOrInsertRepeater(track) or PakettiRepeaterFindDevice(track)
  if not device then
    renoise.app():show_status("No Repeater on " .. label)
    return
  end
  device.is_active = active
  renoise.app():show_status(label .. " Repeater " .. (active and "enabled" or "bypassed"))
end

function PakettiRepeaterToggleActive(target)
  local track, label = PakettiRepeaterGetTargetTrack(target)
  local device = PakettiFindOrInsertRepeater(track)
  if not device then return end
  device.is_active = not device.is_active
  renoise.app():show_status(label .. " Repeater " .. (device.is_active and "enabled" or "bypassed"))
end

function PakettiRepeaterSetMode(target, mode)
  local track, label = PakettiRepeaterGetTargetTrack(target)
  local device = PakettiFindOrInsertRepeater(track)
  if not device or not device.parameters[1] then return end
  device.parameters[1].value = mode
  device.is_active = true
  renoise.app():show_status(label .. " Repeater mode: " .. PakettiRepeaterModeName(mode))
end

function PakettiRepeaterSwitchMode(target)
  local track = PakettiRepeaterGetTargetTrack(target)
  local device = PakettiFindOrInsertRepeater(track)
  if not device or not device.parameters[1] then return end
  local current = math.floor(device.parameters[1].value + 0.5)
  local next_mode = PakettiRepeaterModeOrder[1]
  for index, mode in ipairs(PakettiRepeaterModeOrder) do
    if current == mode then
      next_mode = PakettiRepeaterModeOrder[(index % #PakettiRepeaterModeOrder) + 1]
      break
    end
  end
  PakettiRepeaterSetMode(target, next_mode)
end

function PakettiRepeaterSetDivision(target, division_index, mode, toggle_same)
  local track, label = PakettiRepeaterGetTargetTrack(target)
  local device = PakettiFindOrInsertRepeater(track)
  if not device or not device.parameters[1] or not device.parameters[2] then return end
  local division = PakettiRepeaterDivisions[division_index]
  if not division then return end
  local current_mode = math.floor(device.parameters[1].value + 0.5)
  if toggle_same and device.is_active and current_mode == mode and device.parameters[2].value_string == division then
    device.is_active = false
    renoise.app():show_status(label .. " Repeater bypassed")
    return
  end
  device.parameters[1].value = mode
  device.parameters[2].value_string = division
  device.parameters[2].show_in_mixer = true
  device.is_active = true
  renoise.app():show_status(label .. " Repeater: " .. division .. " " .. PakettiRepeaterModeName(mode))
end

function PakettiRepeaterStepDivision(target, amount)
  local track = PakettiRepeaterGetTargetTrack(target)
  local device = PakettiFindOrInsertRepeater(track)
  if not device or not device.parameters[1] then return end
  local next_index = math.max(1, math.min(#PakettiRepeaterDivisions, PakettiRepeaterCurrentDivisionIndex(device) + amount))
  local mode = math.floor(device.parameters[1].value + 0.5)
  if mode < 2 or mode > 4 then mode = 2 end
  PakettiRepeaterSetDivision(target, next_index, mode, false)
end

function PakettiRepeaterToggleSyncMode(target)
  local track, label = PakettiRepeaterGetTargetTrack(target)
  local device = PakettiFindOrInsertRepeater(track)
  local sync_param = device and device.parameters[3]
  if not sync_param then
    renoise.app():show_status("Repeater Sync Mode parameter not found")
    return
  end
  local midpoint = (sync_param.value_min + sync_param.value_max) / 2
  if sync_param.value <= midpoint then
    sync_param.value = sync_param.value_max
  else
    sync_param.value = sync_param.value_min
  end
  renoise.app():show_status(label .. " Repeater sync: " .. sync_param.value_string)
end

function PakettiRepeaterSetFreeDivisorFromMidi(target, int_value)
  local index = math.floor((math.max(0, math.min(127, int_value)) / 128) * #PakettiRepeaterDivisions) + 1
  index = math.max(1, math.min(#PakettiRepeaterDivisions, index))
  PakettiRepeaterSetDivision(target, index, 1, false)
end

local function PakettiRepeaterHandleHold(message, target, division_index, mode)
  if not message:is_abs_value() then return end
  if message.int_value > 0 then
    PakettiRepeaterSetDivision(target, division_index, mode, false)
  else
    PakettiRepeaterSetActive(target, false)
  end
end

-- Core function to write MIDI value to Repeater parameter automation envelope
-- param_index: 1 = Mode, 2 = Rate (Time Division), or "active" for device bypass
-- normalized_value: 0.0 to 1.0 range
-- track: optional, defaults to selected track
function PakettiWriteRepeaterAutomation(param_index, normalized_value, track)
  local song = renoise.song()
  
  if not track then
    track = song.selected_track
  end
  
  -- Find or insert Repeater device
  local device = PakettiFindOrInsertRepeater(track)
  if not device then return end
  
  -- Get the target parameter
  local param
  if param_index == "active" then
    -- The "Active" parameter is typically the first parameter on native devices
    -- We need to find it by name
    for _, p in ipairs(device.parameters) do
      if p.name == "Active" then
        param = p
        break
      end
    end
    if not param then
      renoise.app():show_status("Active parameter not found on Repeater")
      return
    end
  else
    param = device.parameters[param_index]
  end
  
  if not param then
    renoise.app():show_status("Parameter " .. tostring(param_index) .. " not found on Repeater")
    return
  end
  
  if not param.is_automatable then
    renoise.app():show_status("Parameter '" .. param.name .. "' is not automatable")
    return
  end
  
  -- Get the track index for automation
  -- rawequal, not ==: Renoise Track objects have no __eq and comparing them
  -- throws 'unknown property or function __eq', which aborted this whole writer.
  local track_index = nil
  for i, t in ipairs(song.tracks) do
    if rawequal(t, track) then
      track_index = i
      break
    end
  end
  if not track_index then
    renoise.app():show_status("Could not find track index")
    return
  end
  
  -- Get/create automation envelope
  local track_auto = song:pattern(song.selected_pattern_index):track(track_index)
  local envelope = track_auto:find_automation(param)
  if not envelope then
    envelope = track_auto:create_automation(param)
    print("Created automation envelope for Repeater parameter: " .. param.name)
  end
  
  -- Clamp value between 0.0 and 1.0
  local clamped_value = math.max(0.0, math.min(1.0, normalized_value))
  
  -- Check for a valid selection range
  local selection = envelope.selection_range
  
  -- Case 1: If not playing and a selection exists, clear the selection range and write new points
  if not song.transport.playing and selection then
    local start_line = selection[1]
    local end_line = selection[2]
    envelope:clear_range(start_line, end_line)
    for line = start_line, end_line do
      envelope:add_point_at(line, clamped_value)
    end
    renoise.app():show_status("Repeater " .. param.name .. " automation written to selection")
    return
  end
  
  -- Case 2: If playing, Follow Pattern is off, and a selection exists
  if song.transport.playing and not song.transport.follow_player and selection then
    local start_line = selection[1]
    local end_line = selection[2]
    envelope:clear_range(start_line, end_line)
    for line = start_line, end_line do
      envelope:add_point_at(line, clamped_value)
    end
    renoise.app():show_status("Repeater " .. param.name .. " automation written to selection")
    return
  end
  
  -- Default: Write to playhead position
  local playhead_line = song.transport.playback_pos.line
  envelope:add_point_at(playhead_line, clamped_value)
end

-- MIDI Mappings for Repeater Automation (Mode)
renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Mode (Automation) x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local normalized_value = message.int_value / 127
      PakettiWriteRepeaterAutomation(1, normalized_value)
    end
  end}

renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Mode (Automation) x[Knob] (2nd)",
  invoke=function(message)
    if message:is_abs_value() then
      local normalized_value = message.int_value / 127
      PakettiWriteRepeaterAutomation(1, normalized_value)
    end
  end}

-- MIDI Mappings for Repeater Automation (Rate/Time Division)
renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Rate (Automation) x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local normalized_value = message.int_value / 127
      PakettiWriteRepeaterAutomation(2, normalized_value)
    end
  end}

renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Rate (Automation) x[Knob] (2nd)",
  invoke=function(message)
    if message:is_abs_value() then
      local normalized_value = message.int_value / 127
      PakettiWriteRepeaterAutomation(2, normalized_value)
    end
  end}

-- MIDI Mappings for Repeater Automation (Active/Bypass)
renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Active (Automation) x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      local normalized_value = message.int_value / 127
      PakettiWriteRepeaterAutomation("active", normalized_value)
    end
  end}

renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Active (Automation) x[Knob] (2nd)",
  invoke=function(message)
    if message:is_abs_value() then
      local normalized_value = message.int_value / 127
      PakettiWriteRepeaterAutomation("active", normalized_value)
    end
  end}

-- Helper function for track-specific Repeater automation MIDI handling
function PakettiHandleTrackRepeaterAutomation(message, track_number, param_index)
  if message:is_abs_value() then
    local song = renoise.song()
    if track_number > #song.tracks then
      renoise.app():show_status("Track " .. track_number .. " does not exist")
      return
    end
    local track = song.tracks[track_number]
    local normalized_value = message.int_value / 127
    PakettiWriteRepeaterAutomation(param_index, normalized_value, track)
  end
end

-- Track-specific Repeater Mode Automation MIDI mappings (1-8)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Mode (Automation) Track " .. track .. " x[Knob]",
    invoke=function(message) PakettiHandleTrackRepeaterAutomation(message, track, 1) end}
end

-- Track-specific Repeater Mode Automation MIDI mappings (1-8) (2nd)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Mode (Automation) Track " .. track .. " x[Knob] (2nd)",
    invoke=function(message) PakettiHandleTrackRepeaterAutomation(message, track, 1) end}
end

-- Track-specific Repeater Rate Automation MIDI mappings (1-8)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Rate (Automation) Track " .. track .. " x[Knob]",
    invoke=function(message) PakettiHandleTrackRepeaterAutomation(message, track, 2) end}
end

-- Track-specific Repeater Rate Automation MIDI mappings (1-8) (2nd)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Rate (Automation) Track " .. track .. " x[Knob] (2nd)",
    invoke=function(message) PakettiHandleTrackRepeaterAutomation(message, track, 2) end}
end

-- Track-specific Repeater Active Automation MIDI mappings (1-8)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Active (Automation) Track " .. track .. " x[Knob]",
    invoke=function(message) PakettiHandleTrackRepeaterAutomation(message, track, "active") end}
end

-- Track-specific Repeater Active Automation MIDI mappings (1-8) (2nd)
for track = 1, 8 do
  renoise.tool():add_midi_mapping{name="Paketti:Set Repeater Active (Automation) Track " .. track .. " x[Knob] (2nd)",
    invoke=function(message) PakettiHandleTrackRepeaterAutomation(message, track, "active") end}
end

------------------------------------------------------------------------
-- Repeater Direct Key/MIDI Controls (GitHub issue #538)
------------------------------------------------------------------------
-- REPORT-CARD >> features/repeater-control.feature

local function PakettiRepeaterAddActionKeybindings(target, prefix)
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Toggle Enable/Bypass",
    invoke=function() PakettiRepeaterToggleActive(target) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Enable",
    invoke=function() PakettiRepeaterSetActive(target, true) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Bypass",
    invoke=function() PakettiRepeaterSetActive(target, false) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Mode Even",
    invoke=function() PakettiRepeaterSetMode(target, 2) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Mode Triplet",
    invoke=function() PakettiRepeaterSetMode(target, 3) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Mode Dotted",
    invoke=function() PakettiRepeaterSetMode(target, 4) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Switch Even/Triplet/Dotted",
    invoke=function() PakettiRepeaterSwitchMode(target) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Halve Divisor",
    invoke=function() PakettiRepeaterStepDivision(target, -1) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Double Divisor",
    invoke=function() PakettiRepeaterStepDivision(target, 1) end}
  renoise.tool():add_keybinding{name="Global:Paketti:" .. prefix .. " Toggle Sync Repeats/Lines",
    invoke=function() PakettiRepeaterToggleSyncMode(target) end}
end

local function PakettiRepeaterAddActionMidiMappings(target, prefix)
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Toggle Enable/Bypass x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterToggleActive(target) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Enable x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterSetActive(target, true) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Bypass x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterSetActive(target, false) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Mode Even x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterSetMode(target, 2) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Mode Triplet x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterSetMode(target, 3) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Mode Dotted x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterSetMode(target, 4) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Switch Even/Triplet/Dotted x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterSwitchMode(target) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Halve Divisor x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterStepDivision(target, -1) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Double Divisor x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterStepDivision(target, 1) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Toggle Sync Repeats/Lines x[Button]",
    invoke=function(message) if message:is_trigger() then PakettiRepeaterToggleSyncMode(target) end end}
  renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " Free Divisor x[Knob]",
    invoke=function(message)
      if message:is_abs_value() then
        PakettiRepeaterSetFreeDivisorFromMidi(target, message.int_value)
      end
    end}
end

local function PakettiRepeaterAddPresetMidiMappings(target, prefix)
  for division_index, division in ipairs(PakettiRepeaterDivisions) do
    for _, mode in ipairs(PakettiRepeaterModeOrder) do
      local label = division .. " " .. PakettiRepeaterModeName(mode)
      renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " " .. label .. " x[Button]",
        invoke=function(message)
          if message:is_trigger() then
            PakettiRepeaterSetDivision(target, division_index, mode, true)
          end
        end}
      renoise.tool():add_midi_mapping{name="Paketti:" .. prefix .. " " .. label .. " Hold x[Button]",
        invoke=function(message)
          PakettiRepeaterHandleHold(message, target, division_index, mode)
        end}
    end
  end
end

local function PakettiRepeaterAddMasterPresetKeybindings()
  for division_index, division in ipairs(PakettiRepeaterDivisions) do
    for _, mode in ipairs(PakettiRepeaterModeOrder) do
      local label = division .. " " .. PakettiRepeaterModeName(mode)
      renoise.tool():add_keybinding{name="Global:Paketti:Repeater Master " .. label,
        invoke=function() PakettiRepeaterSetDivision("master", division_index, mode, true) end}
    end
  end
end

PakettiRepeaterAddActionKeybindings(nil, "Repeater")
PakettiRepeaterAddActionKeybindings("master", "Repeater Master")
PakettiRepeaterAddActionMidiMappings(nil, "Repeater")
PakettiRepeaterAddActionMidiMappings("master", "Repeater Master")
PakettiRepeaterAddPresetMidiMappings(nil, "Repeater")
PakettiRepeaterAddPresetMidiMappings("master", "Repeater Master")
PakettiRepeaterAddMasterPresetKeybindings()

-- Function to deactivate the Repeater without making any other parameter changes
-- track_name_change: if true, changes the track name
function deactivate_repeater(track_name_change)
  local track = renoise.song().selected_track
  local device_found = false
  local device_index = nil

  -- Check if the Repeater device already exists on the track
  for i, device in ipairs(track.devices) do
    if device.display_name == "Repeater" then
      device_found = true
      device_index = i
      break
    end
  end

  if device_found then
    local device = track.devices[device_index]
    
    -- Deactivate the device without updating parameters
    if device.is_active then
      device.is_active = false
      -- Show status when the repeater is turned off
      renoise.app():show_status("Repeater is now Off")
      print("Repeater deactivated")

      -- Optionally change track name to "OFF"
      if track_name_change then
        track.name = "OFF"
      end
    end
  else
    print("No Repeater device found on the selected track")
  end
end


-- Function to handle MIDI knob input and update the Repeater accordingly
-- track_name_change: if true, changes the track name
function update_repeater_with_midi_value(int_value, track_name_change)
  local track = renoise.song().selected_track
  local device_found = false
  local device_index = nil

  -- Check if the Repeater device already exists on the track
  for i, device in ipairs(track.devices) do
    if device.display_name == "Repeater" then
      device_found = true
      device_index = i
      break
    end
  end

  -- If no device is found, insert a new Repeater
  if not device_found then
    renoise.song().selected_track:insert_device_at("Audio/Effects/Native/Repeater", #track.devices + 1)
    device_index = #track.devices -- Index of the newly added device
    device_found = true
    renoise.song().selected_track.devices[device_index].parameters[2].show_in_mixer=true
--    print("Repeater device added")
  end

  if device_found then
    -- Get time division and mode based on MIDI value (6 to 127)
    local time_division, mode = get_time_division_from_midi(int_value)

    -- Show status of the new division
    renoise.app():show_status("Repeater is now " .. time_division .. " " .. mode)

    -- Optionally change the track name to the new division
    if track_name_change then
      track.name = time_division .. " " .. mode
    end

    -- Map mode to the Repeater's mode parameter
    local mode_value = 2 -- Default to Even
    if mode == "Triplet" then
      mode_value = 3 -- Triplet
    elseif mode == "Dotted" then
      mode_value = 4 -- Dotted
    end

    -- Update the Repeater parameters and briefly toggle it off and on
    update_and_toggle_repeater(time_division, mode_value, int_value)
  end
end

-- Function to update the Repeater with the appropriate parameters, deactivate for a millisecond, and reactivate
function update_and_toggle_repeater(time_division, mode_value, midi_int_value)
  local track = renoise.song().selected_track
  local device_found = false
  local device_index = nil

  -- Check if the Repeater device already exists on the track
  for i, device in ipairs(track.devices) do
    if device.display_name == "Repeater" then
      device_found = true
      device_index = i
      break
    end
  end

  if device_found then
    local device = track.devices[device_index]

    -- Apply time division and mode
    device.parameters[1].value = mode_value -- Set the mode (Even, Triplet, Dotted)
    device.parameters[2].value_string = time_division -- Set the time division (1 / 1 to 1 / 128)

    -- Deactivate the device before updating
    device.is_active = false
    print("Repeater deactivated for parameter update")

    -- Short delay before reactivating the device
    short_delay(function()
      if midi_int_value ~= 0 then
        -- Reactivate the device after a brief delay
        device.is_active = true
      else
        device.is_active = false
        print("Repeater remains off")
      end
    end)
  end
end

-- Function to get time division and mode based on MIDI int_value (6 to 127 range)
function get_time_division_from_midi(int_value)
  -- Ensure int_value is within 6-127 range
  int_value = math.max(6, math.min(int_value, 127))

  -- Special handling for the last three values: 125, 126, and 127 map to 1/128 Dotted
  if int_value >= 125 then
    return base_time_divisions[9], modes[3] -- 1/128 Dotted
  end

  -- Map the int_value to a spread of 21 steps for divisions up to 1/128 Triplet
  local total_steps = 21 -- 7 divisions * 3 modes (Even, Triplet, Dotted), up to 1/128 Triplet
  local midi_range = 124 - 6 + 1 -- Total MIDI values to distribute (6 to 124)
  local step_size = math.floor(midi_range / total_steps) -- Calculate size per step

  -- Calculate the index in the range (spread evenly)
  local index = math.floor((int_value - 6) / step_size) + 1

  -- Calculate the time division (step) and mode
  local step = math.floor((index - 1) / 3) + 2 -- Adjust to map from 1/1 to 1/128 Triplet
  local mode = (index - 1) % 3 + 1 -- Mode: Even, Triplet, Dotted

  -- Return the time division and mode
  return base_time_divisions[step] or "Unknown Division", modes[mode] or "Unknown Mode"
end






-------


-- Define target devices and their respective parameters
local target_devices = {
  {path="Audio/Effects/Native/Compressor", params={"Threshold", "Ratio", "Release", "Makeup"}},
  {path="Audio/Effects/Native/Delay", params={"L Delay", "R Delay", "L Feedb.", "R Feedb.", "Send", "L Sync Time", "R Sync Time"}},
  {path="Audio/Effects/Native/Analog Filter", params={"Type", "Cutoff", "Resonance", "Drive", "Inertia"}},
  {path="Audio/Effects/Native/*XY Pad", params={"X-Axis", "Y-Axis"}},
  {path="Audio/Effects/Native/Doofer", params={1,2,3,4,5,6,7,8}}, -- Doofer uses parameter indices instead of names
  {path="Audio/Effects/Native/EQ 10", params={}} -- EQ 10 now explicitly handled
}

-- v2 devices are API 6.1 (Renoise 3.3) only — add MIDI mappings conditionally
if PAKETTI_API >= 6.1 then
  local v2_target_devices = {
    {path="Audio/Effects/Native/Comb Filter 2", params={"Note", "Transpose", "Feedback", "Dry/Wet"}},
    {path="Audio/Effects/Native/RingMod 2", params={"Note", "Transpose", "Dry/Wet"}},
    {path="Audio/Effects/Native/mpReverb 2", params={"Duration", "Color", "Wet Mix", "Width"}},
    {path="Audio/Effects/Native/Phaser 2", params={"Floor", "Ceiling", "Rate", "Feedback", "Depth", "Stages"}},
    {path="Audio/Effects/Native/LofiMat 2", params={"Bit Crunch", "Rate", "Noise", "Wet Mix","Dry Mix"}},
  }
  for _, dev in ipairs(v2_target_devices) do
    table.insert(target_devices, dev)
  end
end


-- Write a device parameter's current value into its automation envelope, using
-- the same rule as the other Paketti MIDI automation writers (see
-- MidiSelectedAutomationParameter and PakettiWriteRepeaterAutomation): only when
-- Edit Mode is on, at the playhead while following playback and at the cursor
-- otherwise. Without this the "Selected Track Dev ..." knobs moved the live
-- parameter but left no automation behind - GitHub issue #610.
function PakettiWriteDeviceParameterAutomation(param, track)
  local song = renoise.song()
  if not song.transport.edit_mode then return end
  if not param or not param.is_automatable then return end
  if param.value_max == param.value_min then return end

  -- Renoise Track objects have no __eq, so comparing two of them with == throws
  -- and takes the caller down with it. rawequal compares identity without it.
  local track_index = nil
  for index, candidate in ipairs(song.tracks) do
    if rawequal(candidate, track) then
      track_index = index
      break
    end
  end
  if not track_index then return end

  local pattern_track = song:pattern(song.selected_pattern_index):track(track_index)
  local envelope = pattern_track:find_automation(param)
  if not envelope then
    envelope = pattern_track:create_automation(param)
  end

  local line
  if song.transport.playing and song.transport.follow_player then
    line = song.transport.playback_pos.line
  else
    line = song.selected_line_index
  end
  local pattern_lines = song:pattern(song.selected_pattern_index).number_of_lines
  if line < 1 then line = 1 end
  if line > pattern_lines then line = pattern_lines end

  -- Automation envelopes are normalised 0.0-1.0 regardless of the parameter range
  local normalized = (param.value - param.value_min) / (param.value_max - param.value_min)
  envelope:add_point_at(line, math.max(0.0, math.min(1.0, normalized)))
end

-- Function to map MIDI value to parameter range
local function scale_midi_to_param(midi_value, param)
  return param.value_min + ((param.value_max - param.value_min) * (midi_value / 127))
end

-- Function to find and modify parameters of the target devices
-- Function to find and modify parameters of the target devices
local function modify_device_param(device_path, param_identifier, midi_message)
  local track = renoise.song().selected_track
  local found_device = false
  
  for device_index, device in ipairs(track.devices) do
    if device.device_path == device_path then
      found_device = true
      local param

      -- Handle numeric parameter indices (for Doofer and EQ 10)
      if type(param_identifier) == "number" then
        -- Check if the parameter index exists
        if param_identifier <= #device.parameters then
          param = device.parameters[param_identifier]
          -- For Doofer, just try to access the parameter - if it's not available, it won't exist
          if device_path:match("Doofer$") and not param then
            renoise.app():show_status(string.format("Doofer Macro %02d not available", param_identifier))
            return
          end
        else
          renoise.app():show_status(string.format("Parameter %d not available", param_identifier))
          return
        end
      else
        -- Handle parameter names (for other devices)
        for _, parameter in ipairs(device.parameters) do
          if parameter.name == param_identifier then
            param = parameter
            break
          end
        end
      end

      if param then
        if midi_message:is_abs_value() then
          -- Handle absolute values (0-127)
          param.value = param.value_min + ((param.value_max - param.value_min) * (midi_message.int_value / 127))
        elseif midi_message:is_rel_value() then
          -- Handle relative values (-63 to +63)
          local value_range = param.value_max - param.value_min
          local relative_change = (midi_message.int_value / 127) * value_range
          local new_value = param.value + relative_change
          -- Clamp to parameter's valid range
          new_value = math.max(param.value_min, math.min(param.value_max, new_value))
          param.value = new_value
        end
        
        -- Make parameter visible in mixer
        param.show_in_mixer = true
        
        -- Record it as automation too, when Edit Mode is on
        PakettiWriteDeviceParameterAutomation(param, track)
        
        local status = param.name .. " of " .. device.name .. " modified (now visible in mixer)"
        if renoise.song().transport.edit_mode and param.is_automatable then
          status = status .. " and written to automation"
        end
        renoise.app():show_status(status)
      else
        renoise.app():show_status("Parameter not found in " .. device.name)
        return
      end
      return
    end
  end

  if not found_device then
    -- Device not found, so load it first
    local track = renoise.song().selected_track
    
    -- Check if track type supports this device
    if track.type == renoise.Track.TRACK_TYPE_GROUP or 
       track.type == renoise.Track.TRACK_TYPE_SEND or 
       track.type == renoise.Track.TRACK_TYPE_MASTER then
      if device_path:find("*Instr.") or device_path:find("*Key Tracker") or 
         device_path:find("*Velocity Tracker") or device_path:find("*MIDI Control") then
        renoise.app():show_status("Cannot load MIDI/Instrument devices on " .. track.type .. " track")
        return
      end
    end
    
    -- Find insertion position - after track volume/pan (index 1) and Line Input if present
    local insert_index = 2
    if track.devices[2] and track.devices[2].name == "#Line Input" then
      insert_index = 3
    end
    
    -- Insert the device
    track:insert_device_at(device_path, insert_index)
    local new_device = track.devices[insert_index]
    
    if new_device then
      -- Now modify the parameter on the newly loaded device
      local param
      
      -- Handle numeric parameter indices (for Doofer and EQ 10)
      if type(param_identifier) == "number" then
        if param_identifier <= #new_device.parameters then
          param = new_device.parameters[param_identifier]
        end
      else
        -- Handle parameter names (for other devices)
        for _, parameter in ipairs(new_device.parameters) do
          if parameter.name == param_identifier then
            param = parameter
            break
          end
        end
      end
      
      if param then
        if midi_message:is_abs_value() then
          param.value = param.value_min + ((param.value_max - param.value_min) * (midi_message.int_value / 127))
        elseif midi_message:is_rel_value() then
          local value_range = param.value_max - param.value_min
          local relative_change = (midi_message.int_value / 127) * value_range
          local new_value = param.value + relative_change
          new_value = math.max(param.value_min, math.min(param.value_max, new_value))
          param.value = new_value
        end
        
        -- Make parameter visible in mixer
        param.show_in_mixer = true
        
        -- Record it as automation too, when Edit Mode is on
        PakettiWriteDeviceParameterAutomation(param, track)
        
        local status = "Loaded " .. new_device.name .. " and modified " .. param.name .. " (now visible in mixer)"
        if renoise.song().transport.edit_mode and param.is_automatable then
          status = status .. " and written to automation"
        end
        renoise.app():show_status(status)
      else
        renoise.app():show_status("Parameter not found in newly loaded " .. new_device.name)
      end
    else
      renoise.app():show_status("Failed to load device " .. device_path)
    end
  end
end

-- The MIDI mappings also need to be updated to pass the entire message:
for _, device_info in ipairs(target_devices) do
  local device_path = device_info.path
  local device_name_clean = clean_device_name(device_path:match("[^/]+$"))

  if device_path == "Audio/Effects/Native/Doofer" then
    -- Generate mappings for Doofer parameters by index
    for _, param_index in ipairs(device_info.params) do
      local mapping_name = string.format("Paketti:Selected Track Dev Doofer Macro %02d", param_index)
      renoise.tool():add_midi_mapping{name=mapping_name,
        invoke=function(message)
          modify_device_param(device_path, param_index, message)  -- Pass entire message
        end
      }
    end

  -- Generate mappings for EQ 10 parameters directly
  elseif device_path == "Audio/Effects/Native/EQ 10" then
    -- Generate 10 Gain mappings
    for i = 1, 10 do
      local mapping_name="Paketti:Selected Track Dev EQ 10 Gain " .. string.format("%02d", i)
      renoise.tool():add_midi_mapping{name=mapping_name,
        invoke=function(message)
          modify_device_param(device_path, i, message)  -- Pass entire message
        end
      }
    end
    
    -- Generate 10 Frequency mappings
    for i = 11, 20 do
      local mapping_name="Paketti:Selected Track Dev EQ 10 Frequency " .. string.format("%02d", i - 10)
      renoise.tool():add_midi_mapping{name=mapping_name,
        invoke=function(message)
          modify_device_param(device_path, i, message)  -- Pass entire message
        end
      }
    end

    -- Generate 10 Bandwidth mappings
    for i = 21, 30 do
      local mapping_name="Paketti:Selected Track Dev EQ 10 Bandwidth " .. string.format("%02d", i - 20)
      renoise.tool():add_midi_mapping{name=mapping_name,
        invoke=function(message)
          modify_device_param(device_path, i, message)  -- Pass entire message
        end
      }
    end
  else
    -- For other devices (Compressor, Comb Filter, RingMod)
    for _, param_name in ipairs(device_info.params) do
      local mapping_name="Paketti:Selected Track Dev " .. device_name_clean .. " " .. param_name

      renoise.tool():add_midi_mapping{name=mapping_name,
        invoke=function(message)
          modify_device_param(device_path, param_name, message)  -- Pass entire message
        end
      }
    end
  end
end
----------
local filter_types = {
  "2P K35",
  "2P Moog", 
  "4P Moog",
  "4P Diode"
}

-- Function to modify only the filter type in XML
function modify_filter_type(midi_value)
  local track = renoise.song().selected_track
  local found_device = false
  
  -- Find the Analog Filter device
  for _, device in ipairs(track.devices) do
    if device.device_path == "Audio/Effects/Native/Analog Filter" then
      found_device = true
      
      -- Get current XML data
      local xml_data = device.active_preset_data
      
      -- Calculate which filter type to use based on MIDI value (0-127)
      local type_index = math.floor((midi_value / 127) * (#filter_types - 0.01)) + 1
      type_index = math.min(type_index, #filter_types)
      local new_type = filter_types[type_index]
      
      -- Replace only the Model tag in XML
      local new_xml = xml_data:gsub(
        '<Model>[^<]+</Model>',
        '<Model>' .. new_type .. '</Model>'
      )
      
      -- Apply the modified XML
      device.active_preset_data = new_xml
      
      -- Make the Type parameter visible in mixer (parameter 1 is Type)
      if device.parameters[1] then
        device.parameters[1].show_in_mixer = true
      end
      
      -- Show status message
      renoise.app():show_status("Analog Filter Type changed to: " .. new_type .. " (now visible in mixer)")
      return
    end
  end
  
  if not found_device then
    -- Device not found, so load it first
    local track = renoise.song().selected_track
    
    -- Check if track type supports this device
    if track.type == renoise.Track.TRACK_TYPE_GROUP or 
       track.type == renoise.Track.TRACK_TYPE_SEND or 
       track.type == renoise.Track.TRACK_TYPE_MASTER then
      renoise.app():show_status("Cannot load Analog Filter on " .. track.type .. " track")
      return
    end
    
    -- Find insertion position
    local insert_index = 2
    if track.devices[2] and track.devices[2].name == "#Line Input" then
      insert_index = 3
    end
    
    -- Insert the Analog Filter device
    track:insert_device_at("Audio/Effects/Native/Analog Filter", insert_index)
    local new_device = track.devices[insert_index]
    
    if new_device then
      -- Get current XML data
      local xml_data = new_device.active_preset_data
      
      -- Calculate which filter type to use based on MIDI value (0-127)
      local type_index = math.floor((midi_value / 127) * (#filter_types - 0.01)) + 1
      type_index = math.min(type_index, #filter_types)
      local new_type = filter_types[type_index]
      
      -- Replace only the Model tag in XML
      local new_xml = xml_data:gsub(
        '<Model>[^<]+</Model>',
        '<Model>' .. new_type .. '</Model>'
      )
      
      -- Apply the modified XML
      new_device.active_preset_data = new_xml
      
      -- Make the Type parameter visible in mixer (parameter 1 is Type)
      if new_device.parameters[1] then
        new_device.parameters[1].show_in_mixer = true
      end
      
      renoise.app():show_status("Loaded Analog Filter and changed Type to: " .. new_type .. " (now visible in mixer)")
    else
      renoise.app():show_status("Failed to load Analog Filter device")
    end
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Selected Track Dev Analog_Filter Filter Type",
  invoke=function(message)
    if message:is_abs_value() then
      modify_filter_type(message.int_value)
    end
  end
}

---------


renoise.tool():add_midi_mapping{name="Paketti:Clear Current Track in Pattern",invoke=function()
renoise.song().selected_pattern.tracks[renoise.song().selected_track_index]:clear()
end}
-------

-- Function to write MIDI-controlled effect command to pattern
function MidiWriteEffectToLine(effect_number, range_min, range_max, clear_on_zero)
  return function(midi_value)
    local song=renoise.song()
    local pattern = song:pattern(song.selected_pattern_index)
    local track = pattern:track(song.selected_track_index)
    local selection = song.selection_in_pattern
    
    -- Function to write effect to a specific line
    local function write_effect_to_line(line)
      -- Ensure at least one effect column is visible
      if song.selected_track.visible_effect_columns == 0 then
        song.selected_track.visible_effect_columns = 1
      end
      
      -- Get the first effect column
      local effect_column = line.effect_columns[1]
      if effect_column then
        if clear_on_zero and midi_value == 0 then
          -- Clear the effect column
          effect_column:clear()
        else
          -- Scale MIDI value (0-127) to desired range
          local scaled_value = math.floor(range_min + (midi_value * (range_max - range_min) / 127))
          local hex_value = string.format("%02X", scaled_value)
          
          effect_column.number_string = effect_number
          effect_column.amount_string = hex_value
        end
      end
    end
    
    if selection then
      -- Write to selection
      for line_idx = selection.start_line, selection.end_line do
        local line = track:line(line_idx)
        write_effect_to_line(line)
      end
      if clear_on_zero and midi_value == 0 then
        renoise.app():show_status("Cleared effect columns in selection")
      else
        local scaled_value = math.floor(range_min + (midi_value * (range_max - range_min) / 127))
        local hex_value = string.format("%02X", scaled_value)
        renoise.app():show_status(string.format("Wrote %s%s to selection", effect_number, hex_value))
      end
    else
      -- Write to current line only
      write_effect_to_line(song.selected_line)
      if clear_on_zero and midi_value == 0 then
        renoise.app():show_status("Cleared effect column in current line")
      else
        local scaled_value = math.floor(range_min + (midi_value * (range_max - range_min) / 127))
        local hex_value = string.format("%02X", scaled_value)
        renoise.app():show_status(string.format("Wrote %s%s to current line", effect_number, hex_value))
      end
    end
  end
end

-- Example mappings using the new system
renoise.tool():add_midi_mapping{name="Paketti:Write 0Sxx Command (Selection / Row) 00-7F x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommand("0S", PakettiMidiToHex7F(message.int_value))
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Write 0Sxx Command (Selection / Row) 00-FF x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommand("0S", PakettiMidiToHexFF(message.int_value))
    end
  end
}
  

renoise.tool():add_midi_mapping{name="Paketti:Write ZLxx Command x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      MidiWriteEffectToLine("ZL", 1, 64, true)(message.int_value)
    end
  end}

renoise.tool():add_midi_mapping{name="Paketti:Write ZTxx Command x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      MidiWriteEffectToLine("ZT", 20, 255)(message.int_value)
    end
  end}

-- Function to get slice marker count for current instrument
function get_slice_marker_count()
  local song=renoise.song()
  local instrument = song.selected_instrument
  
  -- Check if we have an instrument with samples and slice markers
  if instrument and instrument.samples[1] then
    local sample = instrument.samples[1]
    if sample.slice_markers and #sample.slice_markers > 0 then
      return #sample.slice_markers
    end
  end
  return nil
end

-- Function to write random slice or offset commands
function write_random_slice_command()
  trueRandomSeed()

  local song=renoise.song()
  local pattern = song:pattern(song.selected_pattern_index)
  local track = pattern:track(song.selected_track_index)
  local selection = song.selection_in_pattern
  local slice_count = get_slice_marker_count()
  
  -- Function to write effect to a specific line
  local function write_random_to_line(line)
    if song.selected_track.visible_effect_columns == 0 then
      song.selected_track.visible_effect_columns = 1
    end
    
    local effect_column = line.effect_columns[1]
    if effect_column then
      local random_value = slice_count and math.random(1, slice_count) or math.random(0, 255)
      effect_column.number_string = "0S"
      effect_column.amount_string = string.format("%02X", random_value)
    end
  end
  
  if selection then
    -- Write to selection
    for line_idx = selection.start_line, selection.end_line do
      write_random_to_line(track:line(line_idx))
    end
  else
    -- Write to current line only
    write_random_to_line(song.selected_line)
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Write 0Sxx Command Random Slice/Offset x[Toggle]",invoke=function(message) if message:is_trigger() then write_random_slice_command() end end}
renoise.tool():add_keybinding{name="Pattern Editor:Paketti:Write 0Sxx Command Random Slice/Offset",invoke=function() write_random_slice_command() end}

-- Helper function to analyze a single track and return sample names
function analyze_track_samples(track_idx, pattern_track, instrument_cache)
  local song = renoise.song()
  local song_track = song.tracks[track_idx]
  local track_samples = {}
  
  -- Skip master, send tracks, and group tracks
  if song_track.type ~= renoise.Track.TRACK_TYPE_SEQUENCER then
    return track_samples
  end
  
  -- Early exit if track has no lines
  if #pattern_track.lines == 0 then
    return track_samples
  end
  
  for line_idx, line in ipairs(pattern_track.lines) do
    -- Early exit if line has no note columns
    if #line.note_columns > 0 then
      for _, note_col in ipairs(line.note_columns) do
        if note_col.note_value >= 0 and note_col.instrument_value >= 0 then
          local instr_idx = note_col.instrument_value + 1
          
          -- Use cached instrument data
          local instr = instrument_cache[instr_idx]
          if not instr then
            instr = song.instruments[instr_idx]
            if instr then
              instrument_cache[instr_idx] = instr
            end
          end
          
          if instr then
            local found_sample = false
            
            -- Check each mapping group
            for map_group_idx, map_group in ipairs(instr.sample_mappings) do
              -- Check each individual mapping in the group
              for map_idx = 1, #map_group do
                local mapping = map_group[map_idx]
                if mapping and mapping.note_range then
                  -- Check if note is in range
                  if note_col.note_value >= mapping.note_range[1] and 
                     note_col.note_value <= mapping.note_range[2] then
                    -- Get the sample directly from the mapping
                    if mapping.sample then
                      local name = mapping.sample.name
                      if name and name ~= "" then
                        track_samples[name] = true
                        found_sample = true
                        break
                      end
                    end
                  end
                end
              end
              if found_sample then break end
            end
            
            -- Only use first sample as fallback if no mapping was found
            if not found_sample and #instr.samples > 0 then
              local sample = instr.samples[1]
              if sample and sample.sample_buffer.has_sample_data then
                local name = sample.name
                if name and name ~= "" then
                  track_samples[name] = true
                end
              end
            end
          end
        end
      end
    end
  end
  
  return track_samples
end

-- Helper function to rename a track based on sample names
function rename_track_from_samples(song_track, track_samples)
  local samples_found = {}
  for sample_name, _ in pairs(track_samples) do
    table.insert(samples_found, sample_name)
  end
  
  if #samples_found > 0 then
    if #samples_found == 1 then
      song_track.name = samples_found[1]
    else
      local max_samples = math.min(3, #samples_found)
      local new_name = samples_found[1]
      for i = 2, max_samples do
        new_name = new_name .. "+" .. samples_found[i]
      end
      if #samples_found > 3 then
        new_name = new_name .. "+..."
      end
      song_track.name = new_name
    end
    return true
  end
  return false
end

-- Function to rename ALL tracks based on actual samples being played
function rename_tracks_by_played_samples()
  local song = renoise.song()
  local pattern = song:pattern(song.selected_pattern_index)
  
  -- Cache for instrument data to avoid repeated lookups
  local instrument_cache = {}
  local renamed_count = 0
  
  -- Scan pattern for used samples in ALL tracks
  for track_idx, track in ipairs(pattern.tracks) do
    local song_track = song.tracks[track_idx]
    local track_samples = analyze_track_samples(track_idx, track, instrument_cache)
    
    if rename_track_from_samples(song_track, track_samples) then
      renamed_count = renamed_count + 1
    end
  end
  
  -- Single status update instead of individual ones
  if renamed_count > 0 then
    renoise.app():show_status("Renamed " .. renamed_count .. " tracks based on played samples")
  else
    renoise.app():show_status("No tracks renamed - no samples found in pattern")
  end
end

-- Function to rename ONLY the selected track (for automatic monitoring)
function rename_selected_track_by_played_samples()
  local song = renoise.song()
  local selected_track_idx = song.selected_track_index
  local pattern = song:pattern(song.selected_pattern_index)
  
  -- Get the pattern track for the selected track
  if selected_track_idx <= #pattern.tracks then
    local pattern_track = pattern.tracks[selected_track_idx]
    local song_track = song.tracks[selected_track_idx]
    
    -- Cache for instrument data to avoid repeated lookups
    local instrument_cache = {}
    
    local track_samples = analyze_track_samples(selected_track_idx, pattern_track, instrument_cache)
    rename_track_from_samples(song_track, track_samples)
  end
end

-- Function to rename current track to selected instrument name
function PakettiRenameCurrentTrackToSelectedInstrument()
  local song = renoise.song()
  local selected_track = song.selected_track
  
  if not selected_track then
    renoise.app():show_status("No track selected")
    return
  end
  
  if selected_track.type ~= renoise.Track.TRACK_TYPE_SEQUENCER then
    renoise.app():show_status("Can only rename sequencer tracks")
    return
  end
  
  local selected_instrument = song.selected_instrument
  if not selected_instrument then
    renoise.app():show_status("No instrument selected")
    return
  end
  
  local instrument_name = selected_instrument.name
  if not instrument_name or instrument_name == "" then
    renoise.app():show_status("Selected instrument has no name")
    return
  end
  
  local old_name = selected_track.name or ""
  selected_track.name = instrument_name
  
  if old_name == "" then
    renoise.app():show_status("Renamed track to: " .. instrument_name)
  else
    renoise.app():show_status("Renamed track from '" .. old_name .. "' to: " .. instrument_name)
  end
end

renoise.tool():add_keybinding{name="Pattern Editor:Paketti:Rename Tracks By Played Samples",invoke=function() rename_tracks_by_played_samples() end}
renoise.tool():add_keybinding{name="Global:Paketti:Rename Tracks By Played Samples",invoke=function() rename_tracks_by_played_samples() end}
renoise.tool():add_keybinding{name="Pattern Editor:Paketti:Rename Current Track to Selected Instrument Name",invoke=function() PakettiRenameCurrentTrackToSelectedInstrument() end}
renoise.tool():add_keybinding{name="Global:Paketti:Rename Current Track to Selected Instrument Name",invoke=function() PakettiRenameCurrentTrackToSelectedInstrument() end}

-----
-- Function to modify selected XY Pad parameter
function modify_selected_xy_pad_param(param_name, midi_message)
  local song=renoise.song()
  
  if not song.selected_device then
    renoise.app():show_status("No device selected, doing nothing")
    return
  end
  
  if not song.selected_device.device_path:match("*XY Pad$") then
    renoise.app():show_status("This is not an *XY Pad device, doing nothing")
    return
  end
  
  local param
  for _, parameter in ipairs(song.selected_device.parameters) do
    if parameter.name == param_name then
      param = parameter
      break
    end
  end
  
  if param then
    if midi_message:is_abs_value() then
      -- Scale absolute MIDI value to parameter range
      local scaled_value = param.value_min + ((param.value_max - param.value_min) * (midi_message.int_value / 127))
      param.value = scaled_value
    elseif midi_message:is_rel_value() then
      -- Handle relative values
      local value_range = param.value_max - param.value_min
      local relative_change = (midi_message.int_value / 127) * value_range
      local new_value = param.value + relative_change
      -- Clamp to parameter's valid range
      param.value = math.max(param.value_min, math.min(param.value_max, new_value))
    end
    renoise.app():show_status(param_name .. " of " .. song.selected_device.name .. " modified")
  else
    renoise.app():show_status("Parameter " .. param_name .. " not found")
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Selected Device *XY Pad X-Axis",invoke=function(message) modify_selected_xy_pad_param("X-Axis", message) end}
renoise.tool():add_midi_mapping{name="Paketti:Selected Device *XY Pad Y-Axis",invoke=function(message) modify_selected_xy_pad_param("Y-Axis", message) end}

-- Helper function to validate sample device chain access and get count
local function get_device_chain_info()
  local song=renoise.song()
  
  if not song.selected_instrument then
    renoise.app():show_status("No instrument selected")
    return nil
  end
  
  if not song.selected_instrument.sample_device_chains then
    renoise.app():show_status("No device chains available")
    return nil
  end
  
  local chain_count = #song.selected_instrument.sample_device_chains
  if chain_count == 0 then
    renoise.app():show_status("No device chains available")
    return nil
  end
  
  return {
    chain_count = chain_count,
    current_index = song.selected_sample and song.selected_sample.device_chain_index or 1
  }
end

-- Scaled version for single sample (0-127 maps to available chains)
local function handle_sample_chain_scaled(midi_message)
  local info = get_device_chain_info()
  if not info then return end
  
  if not renoise.song().selected_sample then
    renoise.app():show_status("No sample selected")
    return
  end
  
  local new_index
  if midi_message:is_abs_value() then
    -- Scale 0-127 to 1-chain_count
    new_index = math.floor(1 + (midi_message.int_value / 127) * (info.chain_count - 1) + 0.5)
  elseif midi_message:is_rel_value() then
    -- Relative change, scaled by chain count
    local change = math.floor((midi_message.int_value / 127) * info.chain_count + 0.5)
    new_index = math.max(1, math.min(info.chain_count, info.current_index + change))
  end
  
  if new_index then
    renoise.song().selected_sample.device_chain_index = new_index
    renoise.app():show_status(string.format("Sample Device Chain: %d/%d", new_index, info.chain_count))
  end
end

-- Direct version for single sample (each value maps to a chain if available)
local function handle_sample_chain_direct(midi_message)
  local info = get_device_chain_info()
  if not info then return end
  
  if not renoise.song().selected_sample then
    renoise.app():show_status("No sample selected")
    return
  end
  
  local new_index
  if midi_message:is_abs_value() then
    -- Direct mapping: 0->1, 1->2, etc. (capped at chain_count)
    new_index = math.min(midi_message.int_value + 1, info.chain_count)
  elseif midi_message:is_rel_value() then
    -- Relative change, one step at a time
    new_index = math.max(1, math.min(info.chain_count, info.current_index + midi_message.int_value))
  end
  
  if new_index then
    renoise.song().selected_sample.device_chain_index = new_index
    renoise.app():show_status(string.format("Sample Device Chain: %d/%d", new_index, info.chain_count))
  end
end

-- Scaled version for all samples in instrument
local function handle_instrument_chains_scaled(midi_message)
  local info = get_device_chain_info()
  if not info then return end
  
  local new_index
  if midi_message:is_abs_value() then
    -- Scale 0-127 to 1-chain_count
    new_index = math.floor(1 + (midi_message.int_value / 127) * (info.chain_count - 1) + 0.5)
  elseif midi_message:is_rel_value() then
    -- Relative change, scaled by chain count
    local change = math.floor((midi_message.int_value / 127) * info.chain_count + 0.5)
    new_index = math.max(1, math.min(info.chain_count, info.current_index + change))
  end
  
  if new_index then
    local instr = renoise.song().selected_instrument
    for i = 1, #instr.samples do
      instr.samples[i].device_chain_index = new_index
    end
    renoise.app():show_status(string.format("All Samples Device Chain: %d/%d", new_index, info.chain_count))
  end
end

-- Direct version for all samples in instrument
local function handle_instrument_chains_direct(midi_message)
  local info = get_device_chain_info()
  if not info then return end
  
  local new_index
  if midi_message:is_abs_value() then
    -- Direct mapping: 0->1, 1->2, etc. (capped at chain_count)
    new_index = math.min(midi_message.int_value + 1, info.chain_count)
  elseif midi_message:is_rel_value() then
    -- Relative change, one step at a time
    new_index = math.max(1, math.min(info.chain_count, info.current_index + midi_message.int_value))
  end
  
  if new_index then
    local instr = renoise.song().selected_instrument
    for i = 1, #instr.samples do
      instr.samples[i].device_chain_index = new_index
    end
    renoise.app():show_status(string.format("All Samples Device Chain: %d/%d", new_index, info.chain_count))
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Device Chain (Scaled) x[Knob]", invoke = handle_sample_chain_scaled}
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Device Chain (Direct) x[Knob]", invoke = handle_sample_chain_direct}
renoise.tool():add_midi_mapping{name="Paketti:Change All Samples Device Chain (Scaled) x[Knob]", invoke = handle_instrument_chains_scaled}
renoise.tool():add_midi_mapping{name="Paketti:Change All Samples Device Chain (Direct) x[Knob]", invoke = handle_instrument_chains_direct}
-- Helper function to get total available columns for a track
local function get_track_column_count(track)
  -- Only sequencer tracks (type 1) can have note columns
  if track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
    return track.visible_note_columns + track.visible_effect_columns
  else
    -- Master (2), Send (3), and Group (4) tracks only have effect columns
    return track.visible_effect_columns
  end
end

-- Helper function to get total column count across all tracks
local function get_total_column_count()
  local total = 0
  local song=renoise.song()
  for i = 1, #song.tracks do
    total = total + get_track_column_count(song.tracks[i])
  end
  return total
end

-- Helper function to select a specific column in a track
local function select_column_in_track(track, column_index)
  -- Handle non-sequencer tracks (Master, Send, Group)
  if track.type ~= renoise.Track.TRACK_TYPE_SEQUENCER then
    -- Only try to select effect columns, and only if they exist
    if track.visible_effect_columns > 0 and column_index <= track.visible_effect_columns then
      renoise.song().selected_effect_column_index = column_index
      return true
    end
    return false
  end
  
  -- For sequencer tracks, handle both note and effect columns
  local note_columns = track.visible_note_columns
  local effect_columns = track.visible_effect_columns
  
  if column_index <= note_columns then
    renoise.song().selected_note_column_index = column_index
    return true
  elseif column_index <= (note_columns + effect_columns) then
    renoise.song().selected_effect_column_index = column_index - note_columns
    return true
  end
  return false
end

-- Main function to handle column cycling
function pakettiColumnCount(message, range)
  local song=renoise.song()
  local current_track = song.selected_track
  local current_track_index = song.selected_track_index
  
  -- Debug info about track type
  print(string.format("Track: %s (Type: %d)", current_track.name, current_track.type))
  
  -- Get total available columns based on range
  local total_columns = 0
  if range == "current" then
    total_columns = get_track_column_count(current_track)
  elseif range == "all" then
    total_columns = get_total_column_count()
  else
    return
  end
  
  -- If no columns available, show status and return
  if total_columns == 0 then
    local track_type_name = "unknown"
    if current_track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
      track_type_name = "sequencer"
    elseif current_track.type == renoise.Track.TRACK_TYPE_MASTER then
      track_type_name = "master"
    elseif current_track.type == renoise.Track.TRACK_TYPE_SEND then
      track_type_name = "send"
    elseif current_track.type == renoise.Track.TRACK_TYPE_GROUP then
      track_type_name = "group"
    end
    renoise.app():show_status(string.format("No columns available in %s (%s track)", 
      (range == "current" and "current track" or "any track"), track_type_name))
    return
  end
  
  -- Handle MIDI message
  if message:is_abs_value() then
    -- Absolute value handling (0-127)
    local target_index = math.floor((message.int_value / 127) * (total_columns - 1)) + 1
    
    if range == "current" then
      -- Select column in current track
      if select_column_in_track(current_track, target_index) then
        local track_type = current_track.type == renoise.Track.TRACK_TYPE_SEQUENCER and "sequencer" or
                          current_track.type == renoise.Track.TRACK_TYPE_MASTER and "master" or
                          current_track.type == renoise.Track.TRACK_TYPE_SEND and "send" or "group"
        renoise.app():show_status(string.format("Selected column %d/%d in current %s track", 
          target_index, total_columns, track_type))
      end
    else -- "all" range
      -- Find the target track and column
      local remaining = target_index
      for i = 1, #song.tracks do
        local track = song.tracks[i]
        local track_columns = get_track_column_count(track)
        
        if track_columns >= remaining then
          -- Found our target track and column
          song.selected_track_index = i
          if select_column_in_track(track, remaining) then
            local track_type = track.type == renoise.Track.TRACK_TYPE_SEQUENCER and "sequencer" or
                              track.type == renoise.Track.TRACK_TYPE_MASTER and "master" or
                              track.type == renoise.Track.TRACK_TYPE_SEND and "send" or "group"
            renoise.app():show_status(string.format("Selected column %d/%d (Track %d - %s)", 
              target_index, total_columns, i, track_type))
          end
          break
        end
        remaining = remaining - track_columns
      end
    end
    
  elseif message:is_rel_value() then
    -- Relative value handling (-63 to +63)
    local step = message.int_value
    
    if range == "current" then
      -- Get current column index based on track type
      local current_index = 0
      if current_track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
        if song.selected_note_column_index > 0 then
          current_index = song.selected_note_column_index
        elseif song.selected_effect_column_index > 0 then
          current_index = current_track.visible_note_columns + song.selected_effect_column_index
        end
      else
        -- For non-sequencer tracks, only consider effect columns
        if song.selected_effect_column_index > 0 then
          current_index = song.selected_effect_column_index
        end
      end
      
      -- Calculate new index
      local new_index = current_index + step
      if new_index < 1 then new_index = total_columns
      elseif new_index > total_columns then new_index = 1 end
      
      -- Select the new column
      if select_column_in_track(current_track, new_index) then
        local track_type = current_track.type == renoise.Track.TRACK_TYPE_SEQUENCER and "sequencer" or
                          current_track.type == renoise.Track.TRACK_TYPE_MASTER and "master" or
                          current_track.type == renoise.Track.TRACK_TYPE_SEND and "send" or "group"
        renoise.app():show_status(string.format("Selected column %d/%d in current %s track", 
          new_index, total_columns, track_type))
      end
      
    else -- "all" range
      -- Get current global column index
      local current_global_index = 0
      for i = 1, current_track_index - 1 do
        current_global_index = current_global_index + get_track_column_count(song.tracks[i])
      end
      
      -- Add current track's column position
      if current_track.type == renoise.Track.TRACK_TYPE_SEQUENCER then
        if song.selected_note_column_index > 0 then
          current_global_index = current_global_index + song.selected_note_column_index
        elseif song.selected_effect_column_index > 0 then
          current_global_index = current_global_index + current_track.visible_note_columns + song.selected_effect_column_index
        end
      else
        -- For non-sequencer tracks, only consider effect columns
        if song.selected_effect_column_index > 0 then
          current_global_index = current_global_index + song.selected_effect_column_index
        end
      end
      
      -- Calculate new global index
      local new_global_index = current_global_index + step
      if new_global_index < 1 then new_global_index = total_columns
      elseif new_global_index > total_columns then new_global_index = 1 end
      
      -- Find the target track and column
      local remaining = new_global_index
      for i = 1, #song.tracks do
        local track = song.tracks[i]
        local track_columns = get_track_column_count(track)
        
        if track_columns >= remaining then
          -- Found our target track and column
          song.selected_track_index = i
          if select_column_in_track(track, remaining) then
            local track_type = track.type == renoise.Track.TRACK_TYPE_SEQUENCER and "sequencer" or
                              track.type == renoise.Track.TRACK_TYPE_MASTER and "master" or
                              track.type == renoise.Track.TRACK_TYPE_SEND and "send" or "group"
            renoise.app():show_status(string.format("Selected column %d/%d (Track %d - %s)", 
              new_global_index, total_columns, i, track_type))
          end
          break
        end
        remaining = remaining - track_columns
      end
    end
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Cycle Through Selected Track Columns (Absolute) x[Knob]",invoke=function(message) pakettiColumnCount(message, "current") end}
renoise.tool():add_midi_mapping{name="Paketti:Cycle Through Selected Track Columns (Relative) x[Knob]",invoke=function(message) pakettiColumnCount(message, "current") end}
renoise.tool():add_midi_mapping{name="Paketti:Cycle Through All Track Columns (Absolute) x[Knob]",invoke=function(message) pakettiColumnCount(message, "all") end}
renoise.tool():add_midi_mapping{name="Paketti:Cycle Through All Track Columns (Relative) x[Knob]",invoke=function(message) pakettiColumnCount(message, "all") end}

-- NOTE: dudeMidi() is now defined in PakettiMidiImport.lua with full MIDI parsing
-- NOTE: MIDI file import hook registration is in PakettiImport.lua for centralized management

-----------------------------------------------------------------------
-- MIDI Automation Envelope Cycling
-----------------------------------------------------------------------

-- Function to handle MIDI knob cycling through automation envelopes
function midiAutomationEnvelopeCycling(midi_message)
  if not midi_message:is_abs_value() then
    return
  end
  
  local app_window = renoise.app().window
  local song = renoise.song()
  local track = song.selected_track
  
  -- Set active_middle_frame to 1 if not 1 or 2 (same as showAutomationHardDynamic)
  if app_window.active_middle_frame ~= 1 and app_window.active_middle_frame ~= 2 then
    app_window.active_middle_frame = 1
  end

  renoise.app().window.lower_frame_is_visible = true
  -- Switch to Automation view if not already active
  if app_window.active_lower_frame ~= renoise.ApplicationWindow.LOWER_FRAME_TRACK_AUTOMATION then
    app_window.active_lower_frame = renoise.ApplicationWindow.LOWER_FRAME_TRACK_AUTOMATION
    -- Give UI a moment to update before proceeding
    return
  end

  -- Gather all automated parameters in the current track
  local automated_parameters = {}
  local selected_track_index = song.selected_track_index

  for _, automation in ipairs(song.selected_pattern.tracks[selected_track_index].automation) do
    table.insert(automated_parameters, automation.dest_parameter)
  end

  -- If no automation envelopes exist, show status and return
  if #automated_parameters == 0 then
    renoise.app():show_status("No automation envelopes found in current track")
    return
  end
  
  -- Map MIDI value (0-127) to automation envelope index (1 to #automated_parameters)
  local envelope_index = math.floor((midi_message.int_value / 127) * (#automated_parameters - 0.01)) + 1
  envelope_index = math.min(envelope_index, #automated_parameters)
  
  -- Select the automation parameter at the calculated index
  song.selected_automation_parameter = automated_parameters[envelope_index]
  
  -- Show status with current selection
  local param_name = automated_parameters[envelope_index].name or "Unknown"
  renoise.app():show_status(string.format("Automation: %s (%d/%d)", param_name, envelope_index, #automated_parameters))
end

-- Function to handle relative MIDI knob cycling through automation envelopes
function midiAutomationEnvelopeCyclingRelative(midi_message)
  local app_window = renoise.app().window
  local song = renoise.song()
  local track = song.selected_track
  
  -- Set active_middle_frame to 1 if not 1 or 2 (same as showAutomationHardDynamic)
  if app_window.active_middle_frame ~= 1 and app_window.active_middle_frame ~= 2 then
    app_window.active_middle_frame = 1
  end

  renoise.app().window.lower_frame_is_visible = true
  -- Switch to Automation view if not already active
  if app_window.active_lower_frame ~= renoise.ApplicationWindow.LOWER_FRAME_TRACK_AUTOMATION then
    app_window.active_lower_frame = renoise.ApplicationWindow.LOWER_FRAME_TRACK_AUTOMATION
    -- Give UI a moment to update before proceeding
    return
  end

  -- Gather all automated parameters in the current track
  local automated_parameters = {}
  local selected_track_index = song.selected_track_index

  for _, automation in ipairs(song.selected_pattern.tracks[selected_track_index].automation) do
    table.insert(automated_parameters, automation.dest_parameter)
  end

  -- If no automation envelopes exist, show status and return
  if #automated_parameters == 0 then
    renoise.app():show_status("No automation envelopes found in current track")
    return
  end
  
  -- Find current automation parameter index
  local current_index = 1
  local current_param = song.selected_automation_parameter
  if current_param then
    for i, param in ipairs(automated_parameters) do
      if param == current_param then
        current_index = i
        break
      end
    end
  end
  
  local new_index = current_index
  
  if midi_message:is_abs_value() then
    -- Absolute mode: map 0-127 to envelope count
    new_index = math.floor((midi_message.int_value / 127) * (#automated_parameters - 0.01)) + 1
    new_index = math.min(new_index, #automated_parameters)
  elseif midi_message:is_rel_value() then
    -- Relative mode: step through envelopes
    local step = (midi_message.int_value > 63) and 1 or -1
    new_index = current_index + step
    -- Wrap around
    if new_index > #automated_parameters then new_index = 1
    elseif new_index < 1 then new_index = #automated_parameters end
  end
  
  -- Select the automation parameter at the calculated index
  song.selected_automation_parameter = automated_parameters[new_index]
  
  -- Show status with current selection
  local param_name = automated_parameters[new_index].name or "Unknown"
  renoise.app():show_status(string.format("Automation: %s (%d/%d)", param_name, new_index, #automated_parameters))
end

-- Add MIDI mappings for automation envelope cycling
renoise.tool():add_midi_mapping{name="Paketti:Cycle Through Automation Envelopes (Absolute) x[Knob]",
  invoke=function(message) 
    midiAutomationEnvelopeCycling(message) 
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Cycle Through Automation Envelopes (Absolute+Relative) x[Knob]",
  invoke=function(message) 
    midiAutomationEnvelopeCyclingRelative(message) 
  end
}

-----------------------------------------------------------------------
-- Standalone Sampling & Pattern Writing Implementation
-----------------------------------------------------------------------

-- Sample recording position tracking
local paketti_recording_start_track = nil
local paketti_recording_start_pattern = nil
local paketti_recording_start_line = nil
local paketti_note_already_placed = false
  
-- Core sampling functions
function paketti_start_sample_recording()
  local song = renoise.song()
  
  print("DEBUG: Start function called, current recording state:", song.transport.sample_recording)
  
  if song.transport.sample_recording then
    print("Sampling already active, ignoring start request")
    return
  end

  -- Capture the current position when recording starts
  paketti_recording_start_track = song.selected_track_index
  paketti_recording_start_pattern = song.selected_pattern_index
  paketti_recording_start_line = song.selected_line_index
  paketti_note_already_placed = false
  
  print(string.format("Recording start position captured: Track %d, Pattern %d, Line %d", 
    paketti_recording_start_track, paketti_recording_start_pattern, paketti_recording_start_line))
  
  renoise.app().window.sample_record_dialog_is_visible = true
  
  -- Check prerequisites
  print("DEBUG: Selected instrument index:", song.selected_instrument_index)
  print("DEBUG: Instrument exists:", song.selected_instrument ~= nil)
  if song.selected_instrument then
    print("DEBUG: Instrument has samples:", #song.selected_instrument.samples)
    if #song.selected_instrument.samples > 0 then
      local sample = song.selected_instrument.samples[song.selected_sample_index]
      if sample and sample.sample_buffer.has_sample_data then
        print("DEBUG: Selected sample has data, creating new sample")
        song.selected_instrument:insert_sample_at(song.selected_sample_index + 1)
        song.selected_sample_index = song.selected_sample_index + 1
      else
        print("DEBUG: Selected sample is empty, can record into it")
      end
    else
      print("DEBUG: No samples, will create one")
    end
  end
  
  -- Disable sync and start recording (sync is Renoise 3.5+; no-op on older)
  pakettiSampleRecordingSyncSet(false)

  print("DEBUG: About to start sample recording")
  pakettiSampleRecordingStart()
  print("DEBUG: Started sample recording")
  renoise.app().window.active_middle_frame = renoise.app().window.active_middle_frame
  print("DEBUG: After start, recording state is now:", pakettiSampleRecordingIsActive())
  
  renoise.app():show_status("Sampling started")
  print("Sampling started")
end

function paketti_stop_sample_recording()
  local song = renoise.song()
  
  print("DEBUG: Stop function called, recording state:", pakettiSampleRecordingIsActive())

  -- Stop recording if it's still active.
  -- Both checks matter, and neither is redundant:
  --   IsActive()    - Renoise says audio is being captured right now (3.5+),
  --                   or our shadow flag on older versions.
  --   WasStarted()  - we asked for a recording and have not stopped it yet.
  -- We need WasStarted() because transport.sample_recording LAGS behind the
  -- start call, so a fast stop would otherwise see false and skip the stop,
  -- leaving the recorder running. We need IsActive() so we still stop a
  -- recording that was started outside Paketti.
  -- And we must not stop blindly: on pre-3.5 the "stop" fallback is the
  -- deprecated TOGGLE, so stopping when not recording would START a recording.
  if pakettiSampleRecordingIsActive() or pakettiSampleRecordingWasStarted() then
    pakettiSampleRecordingStop()
    print("Sampling stopped")
  else
    print("Sampling was already stopped")
  end
  
  -- Always try to place note if we have a captured position
  if paketti_recording_start_track and paketti_recording_start_pattern and paketti_recording_start_line then
    print("DEBUG: Have captured position, placing note")
    paketti_place_recording_note()
    paketti_note_already_placed = true
    renoise.app():show_status("Sampling stopped and trigger placed")
  else
    print("DEBUG: No captured position available")
    renoise.app():show_status("Sampling stopped (no position captured)")
  end
end

function paketti_place_recording_note()
  local song = renoise.song()
  local current_track_index = song.selected_track_index
  local target_track_index = paketti_recording_start_track
  local target_pattern_index = paketti_recording_start_pattern
  local target_line_index = paketti_recording_start_line
  
  print(string.format("Placing note at recorded position: Track %d, Pattern %d, Line %d", 
    target_track_index, target_pattern_index, target_line_index))
  
  -- Determine target track based on recording start track type
  local start_track = song.tracks[target_track_index]
  if start_track.type ~= renoise.Track.TRACK_TYPE_SEQUENCER then
    -- If recording started on non-sequencer track, create new sequencer track
    song:insert_track_at(song.sequencer_track_count + 1)
    target_track_index = song.sequencer_track_count
    print(string.format("Created new sequencer track at index: %d", target_track_index))
  end
  
  -- Switch to target pattern and line
  song.selected_pattern_index = target_pattern_index
  song.selected_line_index = target_line_index
  song.selected_track_index = target_track_index
  
  -- Get the target line and first note column
  local pattern = song:pattern(target_pattern_index)
  local track = pattern:track(target_track_index)
  local line = track:line(target_line_index)
  local note_column = line:note_column(1)
  
  -- Make sure note column is visible
  song.tracks[target_track_index].visible_note_columns = math.max(1, song.tracks[target_track_index].visible_note_columns)
  
  -- Always place C-4 note + 0G01 command
  note_column.note_value = 48 -- C-4
  note_column.instrument_value = song.selected_instrument_index
  
  -- Place 0G01 command in effect column
  song.tracks[target_track_index].visible_effect_columns = math.max(1, song.tracks[target_track_index].visible_effect_columns)
  local effect_column = line:effect_column(1)
  effect_column.number_string = "0G"
  effect_column.amount_string = "01"
  
  print(string.format("Placed C-4 + 0G01 at Track %d, Line %d", target_track_index, target_line_index))
end

function paketti_toggle_sample_recording()
  print("DEBUG: Toggle function entry")
  
  local success, error_msg = pcall(function()
    local song = renoise.song()
    
    print("DEBUG: Toggle called, recording state:", song.transport.sample_recording)
    
    if song.transport.sample_recording then
      print("DEBUG: Calling stop function")
      paketti_stop_sample_recording()
    else
      print("DEBUG: Calling start function")
      paketti_start_sample_recording()
    end
  end)
  
  if not success then
    print("ERROR in toggle function:", error_msg)
    renoise.app():show_status("Error in sampling toggle: " .. tostring(error_msg))
  end
  
  -- Safety check: if we're exiting and recording is still active, force stop and place note
  local song = renoise.song()
  if pakettiSampleRecordingIsActive() or pakettiSampleRecordingWasStarted() then
    print("DEBUG: Safety check - recording still active at function exit, forcing stop")
    pakettiSampleRecordingStop()
    
    -- Only place note if we haven't already done it
    if not paketti_note_already_placed and paketti_recording_start_track and paketti_recording_start_pattern and paketti_recording_start_line then
      print("DEBUG: Safety check - placing note that wasn't placed yet")
      paketti_place_recording_note()
      renoise.app():show_status("Sampling force-stopped and trigger placed")
    else
      print("DEBUG: Safety check - note already placed or no position captured")
    end
  end
  
  print("DEBUG: Toggle function exit")
end

function paketti_handle_sample_recording_knob(midi_message)
  if midi_message:is_abs_value() then
    local song = renoise.song()
    local value = midi_message.int_value
    
    if value >= 64 then
      -- High values (64-127) start recording
      if not song.transport.sample_recording then
        paketti_start_sample_recording()
      end
    else
      -- Low values (0-63) stop recording
      if song.transport.sample_recording then
        paketti_stop_sample_recording()
      end
    end
  end
end

renoise.tool():add_midi_mapping{name = "Paketti:Toggle Sampling & Write Trigger to Pattern x[Toggle]",invoke = function(message) if message:is_trigger() then paketti_toggle_sample_recording() end end}
renoise.tool():add_midi_mapping{name = "Paketti:Sampling & Pattern Writing Control x[Knob]",invoke = function(message) paketti_handle_sample_recording_knob(message) end}
renoise.tool():add_keybinding{name = "Global:Paketti:Toggle Sampling & Write Trigger to Pattern",invoke = function() paketti_toggle_sample_recording() end}

-----------------------------------------------------------------------
-- All Tracks Repeater Management Functions
-----------------------------------------------------------------------

-- Function to toggle all Repeater devices on all tracks (deactivate/activate)
function paketti_deactivate_all_repeaters()
  local song = renoise.song()
  local repeaters_found = 0
  local repeaters_active = 0
  
  -- First pass: count total Repeaters and how many are active
  for track_index = 1, #song.tracks do
    local track = song.tracks[track_index]
    
    for device_index, device in ipairs(track.devices) do
      if device.display_name == "Repeater" then
        repeaters_found = repeaters_found + 1
        if device.is_active then
          repeaters_active = repeaters_active + 1
        end
      end
    end
  end
  
  if repeaters_found == 0 then
    renoise.app():show_status("No Repeater devices found on any track")
    return
  end
  
  -- Determine action: if any are active, deactivate all; if none are active, activate all
  local should_activate = (repeaters_active == 0)
  local repeaters_changed = 0
  
  -- Second pass: toggle the Repeaters
  for track_index = 1, #song.tracks do
    local track = song.tracks[track_index]
    
    for device_index, device in ipairs(track.devices) do
      if device.display_name == "Repeater" then
        if should_activate then
          if not device.is_active then
            device.is_active = true
            repeaters_changed = repeaters_changed + 1
          end
        else
          if device.is_active then
            device.is_active = false
            repeaters_changed = repeaters_changed + 1
          end
        end
      end
    end
  end
  
  if should_activate then
    renoise.app():show_status(string.format("Activated %d/%d Repeater devices across all tracks", 
      repeaters_changed, repeaters_found))
    print(string.format("Activated %d/%d Repeaters", repeaters_changed, repeaters_found))
  else
    renoise.app():show_status(string.format("Deactivated %d/%d Repeater devices across all tracks", 
      repeaters_changed, repeaters_found))
    print(string.format("Deactivated %d/%d Repeaters", repeaters_changed, repeaters_found))
  end
end

-- Function to delete all Repeater devices from all tracks
function paketti_delete_all_repeaters()
  local song = renoise.song()
  local repeaters_deleted = 0
  
  -- Iterate through all tracks
  for track_index = 1, #song.tracks do
    local track = song.tracks[track_index]
    
    -- Search for Repeater devices on this track (iterate backwards to handle index shifts)
    for device_index = #track.devices, 1, -1 do
      local device = track.devices[device_index]
      if device.display_name == "Repeater" then
        track:delete_device_at(device_index)
        repeaters_deleted = repeaters_deleted + 1
      end
    end
  end
  
  if repeaters_deleted == 0 then
    renoise.app():show_status("No Repeater devices found to delete")
  else
    renoise.app():show_status(string.format("Deleted %d Repeater devices from all tracks", repeaters_deleted))
  end
  
  print(string.format("Deleted %d Repeater devices from all tracks", repeaters_deleted))
end

-- MIDI mappings for Repeater management
renoise.tool():add_midi_mapping{name="Paketti:Deactivate All Repeaters on All Tracks x[Toggle]",
  invoke=function(message) 
    if message:is_trigger() then 
      paketti_deactivate_all_repeaters() 
    end 
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Delete All Repeaters from All Tracks x[Toggle]",
  invoke=function(message) 
    if message:is_trigger() then 
      paketti_delete_all_repeaters() 
    end 
  end
}

-- Keyboard shortcuts for Repeater management
renoise.tool():add_keybinding{name="Global:Paketti:Deactivate All Repeaters on All Tracks",
  invoke=function() paketti_deactivate_all_repeaters() end
}

renoise.tool():add_keybinding{name="Global:Paketti:Delete All Repeaters from All Tracks",
  invoke=function() paketti_delete_all_repeaters() end
}



-----------------------------------------------------------------------
-- Pattern Teleportation MIDI Mappings
-- 64 trigger buttons for "Play & Loop Pattern 01" through "Play & Loop Pattern 64"
-- Teleports across pattern-space while maintaining play position
-----------------------------------------------------------------------

-- Function to teleport to a specific pattern while maintaining current row position
function PakettiPlayAndLoopPattern(pattern_number)
  local song = renoise.song()
  local transport = song.transport
  
  -- Check if the pattern exists (pattern numbers 01-64 correspond to sequence positions 01-64)
  if pattern_number > #song.sequencer.pattern_sequence then
    renoise.app():show_status(string.format("Pattern %02d doesn't exist, doing nothing.", pattern_number))
    return
  end
  
  -- Get current playback position
  local current_pos = transport.playback_pos
  local current_line = current_pos.line
  
  -- Set the new sequence position (pattern number corresponds to sequence position)
  song.selected_sequence_index = pattern_number
  
  -- Set the loop range to just this pattern
  transport.loop_sequence_range = {pattern_number, pattern_number}
  
  -- Jump to the same line in the new pattern, maintaining play position
  local new_pos = renoise.SongPos(pattern_number, current_line)
  transport.playback_pos = new_pos
  
  -- Start playback if not already playing
  if not transport.playing then
    transport.playing = true
  end
  
  -- Show status message
  renoise.app():show_status(string.format("Play & Loop Pattern %02d (Row %d)", pattern_number, current_line))
end


-- Create 64 MIDI mappings for pattern teleportation
-- Check preference before creating mappings to allow disabling for faster startup
if preferences.PakettiPlayAndLoopPatternCommands.value then
  for i = 1, 64 do
    local pattern_id = string.format("%02d", i)
    local mapping_name = string.format("Paketti:Play & Loop Pattern %s", pattern_id)
    local keybinding_name_pattern = string.format("Pattern Editor:Paketti:Play & Loop Pattern %s", pattern_id)
    local keybinding_name_global = string.format("Global:Paketti:Play & Loop Pattern %s", pattern_id)
    
    renoise.tool():add_midi_mapping{name = mapping_name,invoke = function(message) if message:is_trigger() then PakettiPlayAndLoopPattern(i) end end}
    renoise.tool():add_keybinding{name = keybinding_name_pattern,invoke = function() PakettiPlayAndLoopPattern(i) end}
    renoise.tool():add_keybinding{name = keybinding_name_global,invoke = function() PakettiPlayAndLoopPattern(i) end}
  end
end

-----------------------------------------------------------------------
-- Write Effect Commands to Selection/Row with selection_in_pattern_pro
-----------------------------------------------------------------------

-- Helper function: Convert MIDI value (0-127) to hex string (00-FF range)
function PakettiMidiToHexFF(midi_value)
  return string.format("%02X", math.floor((midi_value / 127) * 255))
end

-- Helper function: Convert MIDI value (0-127) to hex string (00-7F range)
function PakettiMidiToHex7F(midi_value)
  return string.format("%02X", midi_value)
end

-- Helper function: Convert MIDI value (0-127) to single hex digit (0-F range)
function PakettiMidiToHexF(midi_value)
  return string.format("%X", math.floor((midi_value / 127) * 15))
end

-- Function to write xy effect command (two nibbles: 0-F each)
-- nibble_position: 1 for x (first nibble), 2 for y (second nibble)
function PakettiMidiWriteEffectCommandXY(effect_number, nibble_value, nibble_position)
  local song = renoise.song()
  local pattern = song:pattern(song.selected_pattern_index)
  
  -- Try to get selection using selection_in_pattern_pro
  local selection_data = selection_in_pattern_pro()
  
  if selection_data then
    -- We have a selection - write to all selected effect columns
    local effects_written = 0
    
    for _, track_info in ipairs(selection_data) do
      local track_index = track_info.track_index
      local track = song.tracks[track_index]
      
      -- Only process if there are selected effect columns
      if #track_info.effect_columns > 0 then
        -- Make sure we have enough visible effect columns
        local max_effect_col = track_info.effect_columns[#track_info.effect_columns]
        if track.visible_effect_columns < max_effect_col then
          track.visible_effect_columns = max_effect_col
        end
        
        -- Write to all selected lines
        local selection = song.selection_in_pattern
        for line_idx = selection.start_line, selection.end_line do
          local pattern_track = pattern:track(track_index)
          local line = pattern_track:line(line_idx)
          
          -- Write to all selected effect columns in this track
          for _, effect_col_idx in ipairs(track_info.effect_columns) do
            local effect_column = line.effect_columns[effect_col_idx]
            if effect_column then
              -- Read current value to preserve the other nibble
              local current_x = 0
              local current_y = 0
              if effect_column.number_string == effect_number and effect_column.amount_string ~= "" then
                local current_value = tonumber(effect_column.amount_string, 16) or 0
                current_x = math.floor(current_value / 16)
                current_y = current_value % 16
              end
              
              -- Update the appropriate nibble
              if nibble_position == 1 then
                current_x = tonumber(nibble_value, 16)
              else
                current_y = tonumber(nibble_value, 16)
              end
              
              -- Write back the combined value
              local final_value = string.format("%X%X", current_x, current_y)
              effect_column.number_string = effect_number
              effect_column.amount_string = final_value
              effects_written = effects_written + 1
            end
          end
        end
      end
    end
    
    if effects_written > 0 then
      local param_name = (nibble_position == 1) and "Param 1" or "Param 2"
      renoise.app():show_status(string.format("Wrote %s%s %s to %d effect columns in selection", 
        effect_number, nibble_value, param_name, effects_written))
    else
      renoise.app():show_status("No effect columns selected")
    end
    
  else
    -- No selection - write to current row only
    local current_track = song.selected_track
    local current_line = song.selected_line
    
    -- Determine which effect column to write to
    local target_effect_column_index = 1
    if song.selected_effect_column_index > 0 then
      target_effect_column_index = song.selected_effect_column_index
    end
    
    -- Ensure we have at least the target effect column visible
    if current_track.visible_effect_columns < target_effect_column_index then
      current_track.visible_effect_columns = target_effect_column_index
    end
    
    -- Write to the effect column
    local effect_column = current_line.effect_columns[target_effect_column_index]
    if effect_column then
      -- Read current value to preserve the other nibble
      local current_x = 0
      local current_y = 0
      if effect_column.number_string == effect_number and effect_column.amount_string ~= "" then
        local current_value = tonumber(effect_column.amount_string, 16) or 0
        current_x = math.floor(current_value / 16)
        current_y = current_value % 16
      end
      
      -- Update the appropriate nibble
      if nibble_position == 1 then
        current_x = tonumber(nibble_value, 16)
      else
        current_y = tonumber(nibble_value, 16)
      end
      
      -- Write back the combined value
      local final_value = string.format("%X%X", current_x, current_y)
      effect_column.number_string = effect_number
      effect_column.amount_string = final_value
      
      local param_name = (nibble_position == 1) and "Param 1 (x)" or "Param 2 (y)"
      renoise.app():show_status(string.format("Wrote %s%s %s to effect column %d", 
        effect_number, final_value, param_name, target_effect_column_index))
    else
      renoise.app():show_status("Failed to write effect command")
    end
  end
end

-- Function to write effect command to selection or current row
-- Uses selection_in_pattern_pro for proper selection handling
function PakettiMidiWriteEffectCommand(effect_number, hex_value)
  local song = renoise.song()
  local pattern = song:pattern(song.selected_pattern_index)
  
  -- Try to get selection using selection_in_pattern_pro
  local selection_data = selection_in_pattern_pro()
  
  if selection_data then
    -- We have a selection - write to all selected effect columns
    local effects_written = 0
    
    for _, track_info in ipairs(selection_data) do
      local track_index = track_info.track_index
      local track = song.tracks[track_index]
      
      -- Only process if there are selected effect columns
      if #track_info.effect_columns > 0 then
        -- Make sure we have enough visible effect columns
        local max_effect_col = track_info.effect_columns[#track_info.effect_columns]
        if track.visible_effect_columns < max_effect_col then
          track.visible_effect_columns = max_effect_col
        end
        
        -- Write to all selected lines
        local selection = song.selection_in_pattern
        for line_idx = selection.start_line, selection.end_line do
          local pattern_track = pattern:track(track_index)
          local line = pattern_track:line(line_idx)
          
          -- Write to all selected effect columns in this track
          for _, effect_col_idx in ipairs(track_info.effect_columns) do
            local effect_column = line.effect_columns[effect_col_idx]
            if effect_column then
              effect_column.number_string = effect_number
              effect_column.amount_string = hex_value
              effects_written = effects_written + 1
            end
          end
        end
      end
    end
    
    if effects_written > 0 then
      renoise.app():show_status(string.format("Wrote %s%s to %d effect columns in selection", 
        effect_number, hex_value, effects_written))
    else
      renoise.app():show_status("No effect columns selected")
    end
    
  else
    -- No selection - write to current row only
    local current_track = song.selected_track
    local current_line = song.selected_line
    
    -- Determine which effect column to write to
    local target_effect_column_index = 1
    if song.selected_effect_column_index > 0 then
      -- A specific effect column is selected
      target_effect_column_index = song.selected_effect_column_index
    end
    
    -- Ensure we have at least the target effect column visible
    if current_track.visible_effect_columns < target_effect_column_index then
      current_track.visible_effect_columns = target_effect_column_index
    end
    
    -- Write to the effect column
    local effect_column = current_line.effect_columns[target_effect_column_index]
    if effect_column then
      effect_column.number_string = effect_number
      effect_column.amount_string = hex_value
      renoise.app():show_status(string.format("Wrote %s%s to effect column %d", 
        effect_number, hex_value, target_effect_column_index))
    else
      renoise.app():show_status("Failed to write effect command")
    end
  end
end

-- MIDI mappings for Write 0Dxx command with both ranges
renoise.tool():add_midi_mapping{name="Paketti:Write 0Dxx Command (Selection / Row) 00-7F x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommand("0D", PakettiMidiToHex7F(message.int_value))
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Write 0Dxx Command (Selection / Row) 00-FF x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommand("0D", PakettiMidiToHexFF(message.int_value))
    end
  end
}

-- MIDI mappings for Write 0Uxx command with both ranges
renoise.tool():add_midi_mapping{name="Paketti:Write 0Uxx Command (Selection / Row) 00-7F x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommand("0U", PakettiMidiToHex7F(message.int_value))
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Write 0Uxx Command (Selection / Row) 00-FF x[Knob]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommand("0U", PakettiMidiToHexFF(message.int_value))
    end
  end
}

-- MIDI mappings for Write 0Axy command (Arpeggio - first/second note offset)
renoise.tool():add_midi_mapping{name="Paketti:Write 0Axy Command (Selection / Row) Param 1 (x) x[Slider]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommandXY("0A", PakettiMidiToHexF(message.int_value), 1)
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Write 0Axy Command (Selection / Row) Param 2 (y) x[Slider]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommandXY("0A", PakettiMidiToHexF(message.int_value), 2)
    end
  end
}

-- MIDI mappings for Write 0Vxy command (Vibrato - speed/depth)
renoise.tool():add_midi_mapping{name="Paketti:Write 0Vxy Command (Selection / Row) Param 1 (x) x[Slider]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommandXY("0V", PakettiMidiToHexF(message.int_value), 1)
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Write 0Vxy Command (Selection / Row) Param 2 (y) x[Slider]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommandXY("0V", PakettiMidiToHexF(message.int_value), 2)
    end
  end
}

-- MIDI mappings for Write 0Txy command (Tremolo - speed/depth)
renoise.tool():add_midi_mapping{name="Paketti:Write 0Txy Command (Selection / Row) Param 1 (x) x[Slider]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommandXY("0T", PakettiMidiToHexF(message.int_value), 1)
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Write 0Txy Command (Selection / Row) Param 2 (y) x[Slider]",
  invoke=function(message)
    if message:is_abs_value() then
      PakettiMidiWriteEffectCommandXY("0T", PakettiMidiToHexF(message.int_value), 2)
    end
  end
}

-----------------------------------------------------------------------
-- MIDI Aftertouch / Single Controller Effect Writer
-----------------------------------------------------------------------

-- Global state for the MIDI Effect Writer
PakettiMidiEffectWriterDialog = nil
PakettiMidiEffectWriterVB = nil
PakettiMidiEffectWriterDevice = nil
PakettiMidiEffectWriterEnabled = false
PakettiMidiEffectWriterMode = 1  -- 1 = Aftertouch, 2 = Single Controller
PakettiMidiEffectWriterCC = 1    -- CC number for Single Controller mode
PakettiMidiEffectWriterEffect = 4 -- 1=0A, 2=0V, 3=0T, 4=0D, 5=0U
PakettiMidiEffectWriterRange = 1  -- 1 = 7F (0-127), 2 = FF (0-255)
PakettiMidiEffectWriterDeviceName = ""
PakettiMidiEffectWriterLastValue = 0
PakettiMidiEffectWriterSliderValue = 0
-- For xy effects (0A, 0V, 0T)
PakettiMidiEffectWriterParamMode = 1  -- 1 = Both (XY), 2 = X only, 3 = Y only
PakettiMidiEffectWriterXValue = 0     -- Current X slider value (0-15)
PakettiMidiEffectWriterYValue = 0     -- Current Y slider value (0-15)

-- Helper function: Map MIDI value (0-127) to hex nibble (0-F)
function PakettiMidiEffectWriterMapToNibble(midi_value)
  return math.floor((midi_value / 127) * 15)
end

-- Helper function: Write full effect command (00-FF or 00-7F)
function PakettiMidiEffectWriterWrite(effect_number, value_string)
  local song = renoise.song()
  local pattern = song:pattern(song.selected_pattern_index)
  
  -- Try to get selection using selection_in_pattern_pro
  local selection_data = selection_in_pattern_pro()
  
  if selection_data then
    -- We have a selection - write to all selected effect columns
    local effects_written = 0
    
    for _, track_info in ipairs(selection_data) do
      local track_index = track_info.track_index
      local track = song.tracks[track_index]
      
      -- Only process if there are selected effect columns
      if #track_info.effect_columns > 0 then
        -- Make sure we have enough visible effect columns
        local max_effect_col = track_info.effect_columns[#track_info.effect_columns]
        if track.visible_effect_columns < max_effect_col then
          track.visible_effect_columns = max_effect_col
        end
        
        -- Write to all selected lines
        local selection = song.selection_in_pattern
        for line_idx = selection.start_line, selection.end_line do
          local pattern_track = pattern:track(track_index)
          local line = pattern_track:line(line_idx)
          
          -- Write to all selected effect columns in this track
          for _, effect_col_idx in ipairs(track_info.effect_columns) do
            local effect_column = line.effect_columns[effect_col_idx]
            if effect_column then
              effect_column.number_string = effect_number
              effect_column.amount_string = value_string
              effects_written = effects_written + 1
            end
          end
        end
      end
    end
    
    if effects_written > 0 then
      renoise.app():show_status(string.format("Wrote %s%s to %d effect columns", 
        effect_number, value_string, effects_written))
    end
    
  else
    -- No selection - write to current row only
    local current_track = song.selected_track
    local current_line = song.selected_line
    
    -- Determine which effect column to write to
    local target_effect_column_index = 1
    if song.selected_effect_column_index > 0 then
      target_effect_column_index = song.selected_effect_column_index
    end
    
    -- Ensure we have at least the target effect column visible
    if current_track.visible_effect_columns < target_effect_column_index then
      current_track.visible_effect_columns = target_effect_column_index
    end
    
    -- Get the effect column
    local effect_column = current_line.effect_columns[target_effect_column_index]
    if effect_column then
      effect_column.number_string = effect_number
      effect_column.amount_string = value_string
      renoise.app():show_status(string.format("Wrote %s%s to current row", 
        effect_number, value_string))
    end
  end
end

-- MIDI callback for Aftertouch / Controller input
function PakettiMidiEffectWriterCallback(message)
  if not PakettiMidiEffectWriterEnabled then
    return
  end
  
  local pressure_value = nil
  local status_byte = message[1]
  
  if PakettiMidiEffectWriterMode == 1 then
    -- Aftertouch mode - check for Channel Pressure (0xD0-0xDF)
    if status_byte >= 0xD0 and status_byte <= 0xDF then
      pressure_value = message[2]
    end
  elseif PakettiMidiEffectWriterMode == 2 then
    -- Single Controller mode - check for CC (0xB0-0xBF)
    if status_byte >= 0xB0 and status_byte <= 0xBF then
      local cc_number = message[2]
      if cc_number == PakettiMidiEffectWriterCC then
        pressure_value = message[3]
      end
    end
  end
  
  if pressure_value then
    -- Store last value for display
    PakettiMidiEffectWriterLastValue = pressure_value
    
    -- Get effect number string
    local effect_names = {"0A", "0V", "0T", "0D", "0U"}
    local effect_number = effect_names[PakettiMidiEffectWriterEffect]
    
    local hex_value
    
    -- Check if this is an xy effect (0A, 0V, 0T)
    if PakettiMidiEffectWriterEffect <= 3 then
      -- xy effect
      local x_val, y_val
      
      if PakettiMidiEffectWriterParamMode == 1 then
        -- Both XY - map pressure to both X and Y (same value)
        x_val = PakettiMidiEffectWriterMapToNibble(pressure_value)
        y_val = x_val
        PakettiMidiEffectWriterXValue = x_val
        PakettiMidiEffectWriterYValue = y_val
        hex_value = string.format("%X%X", x_val, y_val)
      elseif PakettiMidiEffectWriterParamMode == 2 then
        -- X only - map pressure to X, use Y slider value
        x_val = PakettiMidiEffectWriterMapToNibble(pressure_value)
        y_val = PakettiMidiEffectWriterYValue
        PakettiMidiEffectWriterXValue = x_val
        hex_value = string.format("%X%X", x_val, y_val)
      else
        -- Y only - use X slider value, map pressure to Y
        x_val = PakettiMidiEffectWriterXValue
        y_val = PakettiMidiEffectWriterMapToNibble(pressure_value)
        PakettiMidiEffectWriterYValue = y_val
        hex_value = string.format("%X%X", x_val, y_val)
      end
    else
      -- Full value effect (0D, 0U)
      if PakettiMidiEffectWriterRange == 1 then
        hex_value = string.format("%02X", pressure_value)
      else
        hex_value = string.format("%02X", math.floor((pressure_value / 127) * 255))
      end
    end
    
    -- Write to pattern
    PakettiMidiEffectWriterWrite(effect_number, hex_value)
    
    -- Update dialog display if it exists
    if PakettiMidiEffectWriterVB and PakettiMidiEffectWriterVB.views.last_value then
      PakettiMidiEffectWriterVB.views.last_value.text = string.format("Last Value: %d (0x%s)", 
        pressure_value, hex_value)
      -- Update XY sliders if visible
      if PakettiMidiEffectWriterEffect <= 3 then
        if PakettiMidiEffectWriterVB.views.x_slider then
          PakettiMidiEffectWriterVB.views.x_slider.value = PakettiMidiEffectWriterXValue
          PakettiMidiEffectWriterVB.views.x_valuebox.value = PakettiMidiEffectWriterXValue
        end
        if PakettiMidiEffectWriterVB.views.y_slider then
          PakettiMidiEffectWriterVB.views.y_slider.value = PakettiMidiEffectWriterYValue
          PakettiMidiEffectWriterVB.views.y_valuebox.value = PakettiMidiEffectWriterYValue
        end
      end
    end
  end
end

-- Manual slider write functions - ALWAYS work, no enable check
function PakettiMidiEffectWriterWriteFullValue(slider_value)
  -- Store last value for display
  PakettiMidiEffectWriterLastValue = slider_value
  PakettiMidiEffectWriterSliderValue = slider_value
  
  -- Get effect number string
  local effect_names = {"0A", "0V", "0T", "0D", "0U"}
  local effect_number = effect_names[PakettiMidiEffectWriterEffect]
  
  local hex_value
  if PakettiMidiEffectWriterRange == 1 then
    hex_value = string.format("%02X", slider_value)
  else
    hex_value = string.format("%02X", math.floor((slider_value / 127) * 255))
  end
  
  -- Write to pattern
  PakettiMidiEffectWriterWrite(effect_number, hex_value)
  
  -- Update dialog display if it exists
  if PakettiMidiEffectWriterVB and PakettiMidiEffectWriterVB.views.last_value then
    PakettiMidiEffectWriterVB.views.last_value.text = string.format("Full: %d (0x%s)", 
      slider_value, hex_value)
  end
end

function PakettiMidiEffectWriterWriteXY()
  -- Get effect number string
  local effect_names = {"0A", "0V", "0T", "0D", "0U"}
  local effect_number = effect_names[PakettiMidiEffectWriterEffect]
  
  -- Values are already integers from the slider notifiers
  local x = PakettiMidiEffectWriterXValue
  local y = PakettiMidiEffectWriterYValue
  
  local hex_value = string.format("%X%X", x, y)
  
  -- Write to pattern
  PakettiMidiEffectWriterWrite(effect_number, hex_value)
  
  -- Update dialog display if it exists
  if PakettiMidiEffectWriterVB and PakettiMidiEffectWriterVB.views.last_value then
    PakettiMidiEffectWriterVB.views.last_value.text = string.format("X:%X Y:%X (0x%s)", 
      x, y, hex_value)
  end
end

-- Update MIDI device based on settings
function PakettiMidiEffectWriterUpdateDevice()
  -- Close existing device
  if PakettiMidiEffectWriterDevice then
    if PakettiMidiEffectWriterDevice.is_open then
      PakettiMidiEffectWriterDevice:close()
    end
    PakettiMidiEffectWriterDevice = nil
  end
  
  -- Only open device if we have a valid device name
  if PakettiMidiEffectWriterDeviceName ~= "" then
    local success, err = pcall(function()
      PakettiMidiEffectWriterDevice = renoise.Midi.create_input_device(
        PakettiMidiEffectWriterDeviceName,
        PakettiMidiEffectWriterCallback
      )
    end)
    
    if not success then
      renoise.app():show_status("Failed to open MIDI device: " .. PakettiMidiEffectWriterDeviceName)
      PakettiMidiEffectWriterDevice = nil
    end
  end
end

-- Close MIDI device
function PakettiMidiEffectWriterCloseDevice()
  if PakettiMidiEffectWriterDevice then
    if PakettiMidiEffectWriterDevice.is_open then
      PakettiMidiEffectWriterDevice:close()
    end
    PakettiMidiEffectWriterDevice = nil
  end
end

-- Create the MIDI Effect Writer dialog
function PakettiMidiEffectWriterShowDialog()
  if PakettiMidiEffectWriterDialog and PakettiMidiEffectWriterDialog.visible then
    PakettiMidiEffectWriterDialog:show()
    return
  end
  
  local vb = renoise.ViewBuilder()
  PakettiMidiEffectWriterVB = vb
  
  -- Get available MIDI input devices
  local midi_devices = renoise.Midi.available_input_devices()
  local device_items = {""}
  for _, device_name in ipairs(midi_devices) do
    table.insert(device_items, device_name)
  end
  
  -- Find current device index
  local current_device_index = 1
  for i, device_name in ipairs(device_items) do
    if device_name == PakettiMidiEffectWriterDeviceName then
      current_device_index = i
      break
    end
  end
  
  local dialog_content = vb:column {
    
    vb:row {
      
      vb:checkbox {
        id = "enable_checkbox",
        value = PakettiMidiEffectWriterEnabled,
        notifier = function(value)
          PakettiMidiEffectWriterEnabled = value
          renoise.app():show_status(value and "MIDI Effect Writer Enabled" or "MIDI Effect Writer Disabled")
        end
      },
      vb:text {
        text = "Enable MIDI Effect Writer",
        font = "bold"
      }
    },
    
    vb:horizontal_aligner {
      mode = "justify",
      vb:column {
        
        vb:text {
          text = "Input Mode:",
          font = "bold"
        },
        
        vb:switch {
          id = "mode_switch",
          items = {"Aftertouch", "Single CC"},
          value = PakettiMidiEffectWriterMode,
          width = 300,
          notifier = function(value)
            PakettiMidiEffectWriterMode = value
            vb.views.cc_row.visible = (value == 2)
            PakettiMidiEffectWriterUpdateDevice()
          end
        },
        
        vb:column {
          id = "device_section",
          
          vb:text {
            text = "MIDI Input Device:",
            font = "bold"
          },
          
          vb:popup {
            id = "device_popup",
            items = device_items,
            value = current_device_index,
            width = 300,
            notifier = function(index)
              PakettiMidiEffectWriterDeviceName = device_items[index]
              PakettiMidiEffectWriterUpdateDevice()
              renoise.app():show_status("MIDI Device: " .. (PakettiMidiEffectWriterDeviceName ~= "" and PakettiMidiEffectWriterDeviceName or "None"))
            end
          }
        },
        
        vb:row {
          id = "cc_row",
          visible = (PakettiMidiEffectWriterMode == 2),
          vb:text {
            text = "CC Number:",
            width = 80
          },
          vb:valuebox {
            width=55,
            id = "cc_valuebox",
            min = 0,
            max = 127,
            value = PakettiMidiEffectWriterCC,
            notifier = function(value)
              PakettiMidiEffectWriterCC = value
            end
          }
        },
        
        
        vb:text {
          text = "Effect Column:",
          font = "bold"
        },
        
        vb:switch {
          id = "effect_switch",
          items = {"0A", "0V", "0T", "0D", "0U"},
          value = PakettiMidiEffectWriterEffect,
          width = 300,
          notifier = function(value)
            PakettiMidiEffectWriterEffect = value
            local is_xy = (value <= 3)
            vb.views.param_mode_switch.active = is_xy
            vb.views.range_switch.active = not is_xy
            vb.views.y_slider.active = is_xy
            vb.views.y_valuebox.active = is_xy
            -- Update X slider max value
            vb.views.x_slider.max = is_xy and 15 or 127
            vb.views.x_valuebox.max = is_xy and 15 or 127
            -- Reset X value if it exceeds new max
            if not is_xy and PakettiMidiEffectWriterXValue > 127 then
              PakettiMidiEffectWriterXValue = 127
              vb.views.x_slider.value = 127
              vb.views.x_valuebox.value = 127
            elseif is_xy and PakettiMidiEffectWriterXValue > 15 then
              PakettiMidiEffectWriterXValue = 15
              vb.views.x_slider.value = 15
              vb.views.x_valuebox.value = 15
            end
            renoise.app().window.active_middle_frame = renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR
          end
        },
        
        vb:column {
          id = "xy_section",
          spacing = 5,
          
          vb:text {
            text = "Control Mode (XY):",
            font = "bold"
          },
          
          vb:switch {
            id = "param_mode_switch",
            items = {"Both (XY)", "X only", "Y only"},
            value = PakettiMidiEffectWriterParamMode,
            width = 300,
            active = (PakettiMidiEffectWriterEffect <= 3),
            notifier = function(value)
              PakettiMidiEffectWriterParamMode = value
            end
          }
        },
        
        vb:column {
          id = "xy_sliders",
          
          vb:text {
            text = "Manual XY Control:",
            font = "bold"
          },
          
          vb:row {
            
            vb:text {
              text = "X",
              width = 20
            },
            vb:slider {
              id = "x_slider",
              min = 0,
              max = (PakettiMidiEffectWriterEffect <= 3) and 15 or 127,
              steps = pakettiSteps(1, 1),
              value = PakettiMidiEffectWriterXValue,
              width = 225,
              midi_mapping = "Paketti:MIDI Effect Writer:X Slider",
              notifier = function(value)
                local rounded = math.floor(value + 0.5)
                PakettiMidiEffectWriterXValue = rounded
                vb.views.x_valuebox.value = rounded
                vb.views.x_slider.value = rounded
                if PakettiMidiEffectWriterEffect <= 3 then
                  PakettiMidiEffectWriterWriteXY()
                else
                  PakettiMidiEffectWriterWriteFullValue(rounded)
                end
              end
            },
            vb:valuebox {
              width=55,
              id = "x_valuebox",
              min = 0,
              max = (PakettiMidiEffectWriterEffect <= 3) and 15 or 127,
              value = PakettiMidiEffectWriterXValue,
              notifier = function(value)
                PakettiMidiEffectWriterXValue = value
                vb.views.x_slider.value = value
                if PakettiMidiEffectWriterEffect <= 3 then
                  PakettiMidiEffectWriterWriteXY()
                else
                  PakettiMidiEffectWriterWriteFullValue(value)
                end
              end
            }
          },
          
          vb:row {
            
            vb:text {
              text = "Y",
              width = 20
            },
            vb:slider {
              id = "y_slider",
              min = 0,
              max = 15,
              steps = pakettiSteps(1, 1),
              value = PakettiMidiEffectWriterYValue,
              width = 225,
              active = (PakettiMidiEffectWriterEffect <= 3),
              midi_mapping = "Paketti:MIDI Effect Writer:Y Slider",
              notifier = function(value)
                local rounded = math.floor(value + 0.5)
                PakettiMidiEffectWriterYValue = rounded
                vb.views.y_valuebox.value = rounded
                vb.views.y_slider.value = rounded
                PakettiMidiEffectWriterWriteXY()
              end
            },
            vb:valuebox {
              width=55,
              id = "y_valuebox",
              min = 0,
              max = 15,
              value = PakettiMidiEffectWriterYValue,
              active = (PakettiMidiEffectWriterEffect <= 3),
              notifier = function(value)
                PakettiMidiEffectWriterYValue = value
                vb.views.y_slider.value = value
                PakettiMidiEffectWriterWriteXY()
              end
            }
          }
        },
        
        vb:column {
          id = "range_section",
          
        
        vb:text {
          text = "Value Range:",
          font = "bold"
        },
        
        vb:switch {
          id = "range_switch",
          items = {"00-7F (0-127)", "00-FF (0-255)"},
          value = PakettiMidiEffectWriterRange,
          width = 300,
          active = (PakettiMidiEffectWriterEffect > 3),
          notifier = function(value)
            PakettiMidiEffectWriterRange = value
          end
        }
        },
        
        vb:text {
          id = "last_value",
          text = "Last Value: --",
          font = "mono"
        },
        
        vb:horizontal_aligner {
          mode = "center",
          vb:button {
            text = "Close",
            width = 100,
            notifier = function()
              if PakettiMidiEffectWriterDialog and PakettiMidiEffectWriterDialog.visible then
                PakettiMidiEffectWriterCloseDevice()
                PakettiMidiEffectWriterDialog:close()
              end
            end
          }
        }
      }
    }
  }
  
  PakettiMidiEffectWriterDialog = renoise.app():show_custom_dialog(
    "Paketti MIDI Aftertouch / CC Effect Writer",
    dialog_content,
    my_keyhandler_func
  )
  
  -- Open MIDI device when dialog opens (if not in slider mode)
  PakettiMidiEffectWriterUpdateDevice()
  
  -- Start the dialog close watcher
  PakettiMidiEffectWriterStartCloseWatcher()
  
  renoise.app().window.active_middle_frame = renoise.ApplicationWindow.MIDDLE_FRAME_PATTERN_EDITOR
end

-- Named function for dialog close watcher (so we can check has_notifier and remove it)
local function PakettiMidiEffectWriterCloseWatcher()
  if PakettiMidiEffectWriterDialog and not PakettiMidiEffectWriterDialog.visible then
    -- Clean up the device
    PakettiMidiEffectWriterCloseDevice()
    -- Remove this notifier since dialog is now closed
    if renoise.tool().app_idle_observable:has_notifier(PakettiMidiEffectWriterCloseWatcher) then
      renoise.tool().app_idle_observable:remove_notifier(PakettiMidiEffectWriterCloseWatcher)
    end
    -- Clear the dialog reference
    PakettiMidiEffectWriterDialog = nil
  end
end

-- Start watching for dialog close (only adds if not already watching)
function PakettiMidiEffectWriterStartCloseWatcher()
  if not renoise.tool().app_idle_observable:has_notifier(PakettiMidiEffectWriterCloseWatcher) then
    renoise.tool().app_idle_observable:add_notifier(PakettiMidiEffectWriterCloseWatcher)
  end
end


renoise.tool():add_keybinding{name="Global:Paketti:MIDI Aftertouch / CC Effect Writer...",
  invoke=function() PakettiMidiEffectWriterShowDialog() end}

-- MIDI mappings for the sliders
renoise.tool():add_midi_mapping{name="Paketti:MIDI Effect Writer:X Slider",
  invoke=function(message)
    if not PakettiMidiEffectWriterVB then return end
    
    if message:is_abs_value() then
      local is_xy = (PakettiMidiEffectWriterEffect <= 3)
      local max_value = is_xy and 15 or 127
      local slider_value = math.floor((message.int_value / 127) * max_value + 0.5)
      
      -- Update the slider if it exists
      if PakettiMidiEffectWriterVB.views.x_slider then
        PakettiMidiEffectWriterVB.views.x_slider.value = slider_value
      end
    end
  end
}

renoise.tool():add_midi_mapping{name="Paketti:MIDI Effect Writer:Y Slider",
  invoke=function(message)
    if not PakettiMidiEffectWriterVB then return end
    
    if message:is_abs_value() then
      local slider_value = math.floor((message.int_value / 127) * 15 + 0.5)
      
      -- Update the slider if it exists
      if PakettiMidiEffectWriterVB.views.y_slider then
        PakettiMidiEffectWriterVB.views.y_slider.value = slider_value
      end
    end
  end
}

-----------------------------------------------------------------------
-- Pattern Sequencer Navigation MIDI Mappings
-----------------------------------------------------------------------

-- Function to navigate to next pattern sequence
function PakettiMidiPatternSequenceNext()
  local song = renoise.song()
  local current_index = song.selected_sequence_index
  local max_index = #song.sequencer.pattern_sequence
  
  if current_index < max_index then
    song.selected_sequence_index = current_index + 1
    renoise.app():show_status(string.format("Pattern Sequence: %d/%d", current_index + 1, max_index))
  else
    renoise.app():show_status("Already at last pattern sequence")
  end
end

-- Function to navigate to previous pattern sequence
function PakettiMidiPatternSequencePrevious()
  local song = renoise.song()
  local current_index = song.selected_sequence_index
  local max_index = #song.sequencer.pattern_sequence
  
  if current_index > 1 then
    song.selected_sequence_index = current_index - 1
    renoise.app():show_status(string.format("Pattern Sequence: %d/%d", current_index - 1, max_index))
  else
    renoise.app():show_status("Already at first pattern sequence")
  end
end

-- MIDI mappings for pattern sequence navigation buttons
renoise.tool():add_midi_mapping{name="Paketti:Midi Change Pattern Sequence (Next) x[Toggle]",
  invoke=function(message) 
    if message:is_trigger() then 
      PakettiMidiPatternSequenceNext() 
    end 
  end
}

renoise.tool():add_midi_mapping{name="Paketti:Midi Change Pattern Sequence (Previous) x[Toggle]",
  invoke=function(message) 
    if message:is_trigger() then 
      PakettiMidiPatternSequencePrevious() 
    end 
  end
}

-- MIDI mapping for pattern sequence knob with absolute and relative support
renoise.tool():add_midi_mapping{name="Paketti:Midi Change Pattern Sequence x[Knob]",
  invoke=function(message)
    local song = renoise.song()
    local max_index = #song.sequencer.pattern_sequence
    
    if message:is_abs_value() then
      -- Map MIDI value (0-127) to sequence index (1 to max_index)
      local new_index = math.floor((message.int_value / 127) * (max_index - 1)) + 1
      new_index = math.max(1, math.min(max_index, new_index))
      song.selected_sequence_index = new_index
      renoise.app():show_status(string.format("Pattern Sequence: %d/%d", new_index, max_index))
    elseif message:is_rel_value() then
      -- Handle relative values
      local current_index = song.selected_sequence_index
      local new_index = current_index + message.int_value
      -- Clamp between 1 and max_index
      new_index = math.max(1, math.min(max_index, new_index))
      song.selected_sequence_index = new_index
      renoise.app():show_status(string.format("Pattern Sequence: %d/%d", new_index, max_index))
    end
  end
}

-----------------------------------------------------------------------
-- Selected Sample Property Controls (Pitch, Pan, Volume)
-----------------------------------------------------------------------

-- Selected Sample Transpose (Pitch) Control - Multiple Range Options

-- Pitch Control: -64 to +64 semitones
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Pitch -64/+64 x[Knob]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      local new_value = math.floor((midi_message.int_value / 127) * 128 - 64)
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    elseif midi_message:is_rel_value() then
      local new_value = sample.transpose + midi_message.int_value
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    end
  end}

-- Pitch Control: -48 to +48 semitones
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Pitch -48/+48 x[Knob]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      local new_value = math.floor((midi_message.int_value / 127) * 96 - 48)
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    elseif midi_message:is_rel_value() then
      local new_value = sample.transpose + midi_message.int_value
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    end
  end}

-- Pitch Control: -36 to +36 semitones
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Pitch -36/+36 x[Knob]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      local new_value = math.floor((midi_message.int_value / 127) * 72 - 36)
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    elseif midi_message:is_rel_value() then
      local new_value = sample.transpose + midi_message.int_value
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    end
  end}

-- Pitch Control: -24 to +24 semitones
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Pitch -24/+24 x[Knob]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      local new_value = math.floor((midi_message.int_value / 127) * 48 - 24)
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    elseif midi_message:is_rel_value() then
      local new_value = sample.transpose + midi_message.int_value
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    end
  end}

-- Pitch Control: -12 to +12 semitones
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Pitch -12/+12 x[Knob]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      local new_value = math.floor((midi_message.int_value / 127) * 24 - 12)
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    elseif midi_message:is_rel_value() then
      local new_value = sample.transpose + midi_message.int_value
      sample.transpose = math.max(-120, math.min(120, new_value))
      renoise.app():show_status(string.format("Sample Pitch: %+d semitones", sample.transpose))
    end
  end}

-- Selected Sample Panning Control
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Pan x[Knob]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      sample.panning = midi_message.int_value / 127
      local pan_display = math.floor((sample.panning - 0.5) * 100)
      renoise.app():show_status(string.format("Sample Pan: %+d%%", pan_display))
    elseif midi_message:is_rel_value() then
      local new_value = sample.panning + (midi_message.int_value / 127)
      sample.panning = math.max(0, math.min(1, new_value))
      local pan_display = math.floor((sample.panning - 0.5) * 100)
      renoise.app():show_status(string.format("Sample Pan: %+d%%", pan_display))
    end
  end}

-- Selected Sample Volume Control
renoise.tool():add_midi_mapping{name="Paketti:Change Selected Sample Volume x[Knob]",
  invoke=function(midi_message)
    local sample = renoise.song().selected_sample
    if not sample then
      renoise.app():show_status("No sample selected")
      return
    end
    
    renoise.app().window.active_middle_frame = 5
    
    if midi_message:is_abs_value() then
      sample.volume = midi_message.int_value / 127
      local db_display = math.floor((sample.volume - 1) * 60)
      renoise.app():show_status(string.format("Sample Volume: %+d dB", db_display))
    elseif midi_message:is_rel_value() then
      local new_value = sample.volume + (midi_message.int_value / 127)
      sample.volume = math.max(0, math.min(1, new_value))
      local db_display = math.floor((sample.volume - 1) * 60)
      renoise.app():show_status(string.format("Sample Volume: %+d dB", db_display))
    end
  end}

-- Track Selection MIDI Mappings (Triggers)
-- Helper function to safely select a track by index
function pakettiMidiSelectTrack(track_index)
  local song = renoise.song()
  if track_index > #song.tracks then
    renoise.app():show_status("Track " .. string.format("%02d", track_index) .. " does not exist")
    return
  end
  song.selected_track_index = track_index
  
  -- Auto-select instrument used in the track if preference is enabled
  if preferences.PakettiSelectTrackSelectInstrument.value then
    if type(capture_ins_oct) == "function" then
      capture_ins_oct("no")
    end
  end
end

renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 01",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(1) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 02",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(2) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 03",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(3) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 04",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(4) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 05",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(5) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 06",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(6) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 07",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(7) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 08",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(8) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 09",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(9) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 10",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(10) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 11",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(11) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 12",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(12) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 13",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(13) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 14",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(14) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 15",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(15) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 16",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(16) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 17",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(17) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 18",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(18) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 19",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(19) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 20",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(20) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 21",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(21) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 22",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(22) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 23",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(23) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 24",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(24) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 25",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(25) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 26",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(26) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 27",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(27) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 28",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(28) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 29",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(29) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 30",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(30) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 31",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(31) end end}
renoise.tool():add_midi_mapping{name="Paketti:Midi Select Track 32",invoke=function(message) if message:is_trigger() then pakettiMidiSelectTrack(32) end end}

---------------------------------------------------------------------------
-- Mixer Shown Parameter MIDI Control
-- Controls parameters that have show_in_mixer=true on the selected track
---------------------------------------------------------------------------

-- Get all parameters with show_in_mixer=true from selected track
function PakettiGetMixerShownParameters()
  local params = {}
  local track = renoise.song().selected_track
  for _, device in ipairs(track.devices) do
    for _, param in ipairs(device.parameters) do
      if param.show_in_mixer then
        table.insert(params, {param = param, device_name = device.name})
      end
    end
  end
  return params
end

-- Control the Nth mixer-shown parameter
function PakettiControlMixerShownParameter(param_index, midi_message)
  local params = PakettiGetMixerShownParameters()
  if not params[param_index] then
    renoise.app():show_status("No exposed parameter " .. string.format("%02d", param_index) .. " available")
    return
  end
  local param = params[param_index].param
  local device_name = params[param_index].device_name
  
  if midi_message:is_abs_value() then
    param.value = param.value_min + ((param.value_max - param.value_min) * (midi_message.int_value / 127))
  elseif midi_message:is_rel_value() then
    local value_range = param.value_max - param.value_min
    local relative_change = (midi_message.int_value / 127) * value_range
    local new_value = math.max(param.value_min, math.min(param.value_max, param.value + relative_change))
    param.value = new_value
  end
  renoise.app():show_status(param.name .. " (" .. device_name .. "): " .. string.format("%.2f", param.value))
end

-- Create 16 MIDI mappings for controlling mixer-shown parameters (absolute)
for i = 1, 16 do
  renoise.tool():add_midi_mapping{
    name = string.format("Paketti:Control Mixer Shown Parameter %02d x[Knob]", i),
    invoke = function(midi_message)
      PakettiControlMixerShownParameter(i, midi_message)
    end
  }
end

-- Create 16 MIDI mappings for controlling mixer-shown parameters (relative/encoder)
for i = 1, 16 do
  renoise.tool():add_midi_mapping{
    name = string.format("Paketti:Control Mixer Shown Parameter %02d (Relative) x[Knob]", i),
    invoke = function(midi_message)
      PakettiControlMixerShownParameter(i, midi_message)
    end
  }
end
