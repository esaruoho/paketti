-- PakettiYamahaRefaceCS.lua
-- Paketti ⇄ Yamaha reface CS programmer + bridge to "reface CS Studio" (standalone editor).
--
-- Two paths:
--   1) Direct: Renoise sends reface CS SysEx itself (whole-voice bulk dumps, random/mutate,
--      dump request). Works with the CS's MIDI Control OFF. Per-parameter knobs live in
--      sysexizer/yamaha_reface_cs.txt (Sysexizer) and ccizer/yamaha_reface_cs.txt (CCizer).
--   2) Bridge: JSON over UDP to reface CS Studio on 127.0.0.1:9131 (patch, param, note,
--      random, mutate, lane, sample, design). The Studio owns envelopes/LFO lanes,
--      Soundmondo library, AI designer and WAV auto-sampling.
-- Protocol hardware-verified 2026-12-02. Spec + report card:
--   ~/work/reface-cs/reface-cs-studio/docs/REFACE-CS-MIDI-SPEC.md
--   ~/work/reface-cs/reface-cs-studio/cards/reface-cs-studio.feature

local REFACE_STUDIO_PORT = 9131

-- tone-block offsets (SysEx 30 00 oo) and ranges
local PakettiRefaceCSParams = {
  {id="volume",off=0x00,max=127},{id="lfoAssign",off=0x02,max=4},{id="lfoDepth",off=0x03,max=127},
  {id="lfoSpeed",off=0x04,max=127},{id="portamento",off=0x05,max=127},{id="oscType",off=0x06,max=4},
  {id="oscTexture",off=0x07,max=127},{id="oscMod",off=0x08,max=127},{id="cutoff",off=0x09,max=127},
  {id="resonance",off=0x0A,max=127},{id="egBalance",off=0x0B,max=127},{id="attack",off=0x0C,max=127},
  {id="decay",off=0x0D,max=127},{id="sustain",off=0x0E,max=127},{id="release",off=0x0F,max=127},
  {id="fxType",off=0x10,max=4},{id="fxDepth",off=0x11,max=127},{id="fxRate",off=0x12,max=127},
}

local PakettiRefaceCSPatch = {
  volume=100,lfoAssign=0,lfoDepth=0,lfoSpeed=64,portamento=0,oscType=0,oscTexture=0,oscMod=0,
  cutoff=100,resonance=20,egBalance=64,attack=0,decay=64,sustain=100,release=30,fxType=4,fxDepth=0,fxRate=64,
}

local PakettiRefaceCSOut = nil

local function PakettiRefaceCSClamp(v, lo, hi) return math.max(lo, math.min(hi, math.floor(v + 0.5))) end

local function PakettiRefaceCSOpenOutput()
  if PakettiRefaceCSOut and PakettiRefaceCSOut.is_open then return PakettiRefaceCSOut end
  for _, name in ipairs(renoise.Midi.available_output_devices()) do
    if name:lower():find("reface cs", 1, true) then
      local ok, dev = pcall(function() return renoise.Midi.create_output_device(name) end)
      if ok then PakettiRefaceCSOut = dev; return dev end
    end
  end
  renoise.app():show_status("Paketti reface CS: no 'reface CS' MIDI output found")
  return nil
end

local function PakettiRefaceCSBulkFrame(addr, data)
  local body = {0x03, addr[1], addr[2], addr[3]}
  for _, b in ipairs(data) do body[#body + 1] = b end
  local sum = 0
  for _, b in ipairs(body) do sum = sum + b end
  local msg = {0xF0, 0x43, 0x00, 0x7F, 0x1C, math.floor(#body / 128) % 128, #body % 128}
  for _, b in ipairs(body) do msg[#msg + 1] = b end
  msg[#msg + 1] = (128 - (sum % 128)) % 128
  msg[#msg + 1] = 0xF7
  return msg
end

function PakettiRefaceCSSendPatch(patch)
  local out = PakettiRefaceCSOpenOutput()
  if not out then return end
  local tone = {}
  for i = 1, 22 do tone[i] = 0 end
  tone[2] = 0x3E -- reserved byte, value the hardware reports
  for _, p in ipairs(PakettiRefaceCSParams) do tone[p.off + 1] = PakettiRefaceCSClamp(patch[p.id] or 0, 0, p.max) end
  out:send(PakettiRefaceCSBulkFrame({0x0E, 0x0F, 0x00}, {}))
  out:send(PakettiRefaceCSBulkFrame({0x30, 0x00, 0x00}, tone))
  out:send(PakettiRefaceCSBulkFrame({0x0F, 0x0F, 0x00}, {}))
end

local function PakettiRefaceCSMakePlayable(p)
  if p.cutoff < 12 then p.cutoff = 12 end
  if p.egBalance > 90 and p.cutoff < 25 and p.sustain < 20 then p.cutoff = 40 end
  if p.resonance > 110 and p.cutoff < 30 then p.resonance = 100 end
  if p.lfoAssign == 1 and p.lfoDepth > 120 then p.lfoDepth = 110 end
  return p
end

function PakettiRefaceCSRandomize()
  local p = {volume = 100}
  for _, d in ipairs(PakettiRefaceCSParams) do
    if d.id ~= "volume" then p[d.id] = math.random(0, d.max) end
  end
  if math.random() < 0.6 then p.attack = math.random(0, 30) end
  if math.random() < 0.55 then p.portamento = 0 end
  PakettiRefaceCSPatch = PakettiRefaceCSMakePlayable(p)
  PakettiRefaceCSSendPatch(PakettiRefaceCSPatch)
  renoise.app():show_status("Paketti reface CS: random voice sent")
end

function PakettiRefaceCSMutate(amount)
  amount = amount or 0.2
  local p = {}
  for k, v in pairs(PakettiRefaceCSPatch) do p[k] = v end
  for _, d in ipairs(PakettiRefaceCSParams) do
    if d.id ~= "volume" then
      if d.max == 4 then
        if math.random() < amount * 0.35 then p[d.id] = math.random(0, 4) end
      else
        local g = (math.random() + math.random() + math.random() - 1.5) * 2 -- ~gaussian
        p[d.id] = PakettiRefaceCSClamp(p[d.id] + g * amount * 48, 0, 127)
      end
    end
  end
  PakettiRefaceCSPatch = PakettiRefaceCSMakePlayable(p)
  PakettiRefaceCSSendPatch(PakettiRefaceCSPatch)
  renoise.app():show_status(string.format("Paketti reface CS: mutated %d%%", amount * 100))
end

function PakettiRefaceCSRequestDump()
  local out = PakettiRefaceCSOpenOutput()
  if out then out:send({0xF0, 0x43, 0x20, 0x7F, 0x1C, 0x03, 0x0E, 0x0F, 0x00, 0xF7}) end
end

function PakettiRefaceCSSetMidiControl(on)
  local out = PakettiRefaceCSOpenOutput()
  if out then out:send({0xF0, 0x43, 0x10, 0x7F, 0x1C, 0x03, 0x00, 0x00, 0x0E, on and 1 or 0, 0xF7}) end
  renoise.app():show_status("Paketti reface CS: MIDI Control " .. (on and "ON (CCizer works)" or "OFF"))
end

---------------------------------------------------------------- Studio bridge (UDP JSON)
local function PakettiRefaceCSJsonEscape(s) return (tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"')) end

function PakettiRefaceCSStudioSend(json)
  local client, err = renoise.Socket.create_client("127.0.0.1", REFACE_STUDIO_PORT, renoise.Socket.PROTOCOL_UDP)
  if not client then renoise.app():show_status("reface CS Studio: " .. tostring(err)); return end
  client:send(json)
  client:close()
end

function PakettiRefaceCSStudioCmd(cmd, extra)
  PakettiRefaceCSStudioSend('{"cmd":"' .. cmd .. '"' .. (extra and ("," .. extra) or "") .. '}')
end

function PakettiRefaceCSStudioSendPatch()
  local parts = {}
  for _, d in ipairs(PakettiRefaceCSParams) do parts[#parts + 1] = string.format('"%s":%d', d.id, PakettiRefaceCSPatch[d.id] or 0) end
  PakettiRefaceCSStudioCmd("patch", '"name":"Paketti","patch":{' .. table.concat(parts, ",") .. '}')
end

function PakettiRefaceCSStudioDesign()
  local vb = renoise.ViewBuilder()
  local tf = vb:textfield{width = 360, text = "warm PWM pad with slow chorus"}
  local res = renoise.app():show_custom_prompt("reface CS Studio — AI sound design", vb:column{margin = 8, vb:text{text = "Describe the sound:"}, tf}, {"Design", "Cancel"})
  if res == "Design" then PakettiRefaceCSStudioCmd("design", '"prompt":"' .. PakettiRefaceCSJsonEscape(tf.text) .. '"') end
end

-- Sends the selected pattern-editor note to the Studio (so the Studio's envelopes trigger).
function PakettiRefaceCSStudioPlaySelectedNote()
  local s = renoise.song()
  local col = s.selected_note_column
  local n = (col and col.note_value < 120) and col.note_value or 48
  PakettiRefaceCSStudioCmd("note", '"note":' .. n .. ',"vel":100,"ms":600')
end

---------------------------------------------------------------- menus / keys / MIDI
local M = "Main Menu:Tools:Paketti:MIDI:Yamaha reface CS:"
PakettiAddMenuEntry{name = M .. "Randomize Voice (SysEx)", invoke = function() PakettiRefaceCSRandomize() end}
PakettiAddMenuEntry{name = M .. "Mutate Voice 20% (SysEx)", invoke = function() PakettiRefaceCSMutate(0.2) end}
PakettiAddMenuEntry{name = M .. "Mutate Voice 50% (SysEx)", invoke = function() PakettiRefaceCSMutate(0.5) end}
PakettiAddMenuEntry{name = M .. "Request Voice Dump", invoke = function() PakettiRefaceCSRequestDump() end}
PakettiAddMenuEntry{name = M .. "MIDI Control ON (for CCizer)", invoke = function() PakettiRefaceCSSetMidiControl(true) end}
PakettiAddMenuEntry{name = M .. "MIDI Control OFF", invoke = function() PakettiRefaceCSSetMidiControl(false) end}
PakettiAddMenuEntry{name = "--" .. M .. "Studio: Send Current Voice", invoke = function() PakettiRefaceCSStudioSendPatch() end}
PakettiAddMenuEntry{name = M .. "Studio: Randomize", invoke = function() PakettiRefaceCSStudioCmd("random") end}
PakettiAddMenuEntry{name = M .. "Studio: Mutate", invoke = function() PakettiRefaceCSStudioCmd("mutate", '"amount":0.25') end}
PakettiAddMenuEntry{name = M .. "Studio: Auto-Sample Current Voice", invoke = function() PakettiRefaceCSStudioCmd("sample") end}
PakettiAddMenuEntry{name = M .. "Studio: AI Design...", invoke = function() PakettiRefaceCSStudioDesign() end}
PakettiAddMenuEntry{name = M .. "Studio: Play Selected Note", invoke = function() PakettiRefaceCSStudioPlaySelectedNote() end}

renoise.tool():add_keybinding{name = "Global:Paketti:Yamaha reface CS Randomize Voice", invoke = function() PakettiRefaceCSRandomize() end}
renoise.tool():add_keybinding{name = "Global:Paketti:Yamaha reface CS Mutate Voice", invoke = function() PakettiRefaceCSMutate(0.2) end}
renoise.tool():add_midi_mapping{name = "Paketti:Yamaha reface CS Randomize Voice", invoke = function(m) if m:is_trigger() then PakettiRefaceCSRandomize() end end}
renoise.tool():add_midi_mapping{name = "Paketti:Yamaha reface CS Mutate Voice", invoke = function(m) if m:is_trigger() then PakettiRefaceCSMutate(0.2) end end}
