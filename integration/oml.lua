-- The running compositor owns the mappings. Closing the editor leaves them in place.
local root = os.getenv("HOME") .. "/.config/omarchy-mouse-lab/"
local registry = require("hypr.oml-capture")
local hub, in_remote = {}, false
local function read_profiles()
  local ok, data = pcall(dofile, root .. "lab.lua")
  if ok and type(data) == "table" then return data end
end
local profiles = read_profiles() or {}
-- Optional migration of the original prototype's system keycodes.
local legacy = {}
local file = io.open(root .. "legacy-keys", "r")
if file then
  file:close()
  legacy = {pro={192,191,193},g304={157,156,210},a7={195,194,196}}
end

function hub.wheel(remote, changed)
  in_remote = remote
  for id,p in pairs(profiles) do
    if not changed or changed==id then
      for _,name in ipairs(p.names) do
        hl.device({name=name, natural_scroll=p.natural ~= (remote and p.hop),
          sensitivity=0, accel_profile=p.profile, scroll_points="1 0 1", scroll_factor=p.scroll})
      end
    end
  end
end

-- Only membership or a change to native passthrough needs a new set of Hyprland binds.
function hub.refresh()
  local next_profiles = read_profiles()
  if not next_profiles then return "invalid" end
  for id,prev in pairs(profiles) do
    local next_p = next_profiles[id]
    if not next_p or table.concat(prev.names,"\0")~=table.concat(next_p.names,"\0") then return "reload" end
    for n=1,3 do
      if (prev.buttons[n]==false)~=(next_p.buttons[n]==false) then return "reload" end
    end
  end
  for id in pairs(next_profiles) do if not profiles[id] then return "reload" end end
  local old = profiles
  profiles = next_profiles
  for id,p in pairs(profiles) do
    local prev=old[id]
    if p.profile~=prev.profile or p.natural~=prev.natural or p.hop~=prev.hop or p.scroll~=prev.scroll then
      hub.wheel(in_remote,id)
    end
  end
  return "oml-ok"
end
local function play(combo,mac)
  local dispatch=registry[registry.token(combo)]
  local key=combo:match("[^+]+$")
  local mods=combo:sub(1,#combo-#key):gsub("%+"," "):gsub(" $","")
  if mac and (combo=="SUPER+C" or combo=="SUPER+V" or combo=="SUPER+X" or combo=="SUPER+A") then
    mods="ALT"
  elseif dispatch then
    if type(dispatch)=="function" then dispatch() else hl.dispatch(dispatch) end
    return
  end
  local function send(state)
    hl.dispatch(hl.dsp.send_key_state({mods=mods,key=key,state=state}))
  end
  send("down")
  hl.timer(function() send("up") end,{timeout=38,type="oneshot"})
end
local running=false
local function run(seq,mac)
  if running or #seq==0 then return end
  local index=1
  local function step()
    local item=seq[index]
    local ok,err=pcall(play,item[1],mac)
    if not ok then running=false;print("Omarchy Mouse Lab: "..tostring(err));return end
    index=index+1
    if seq[index] then
      hl.timer(step,{timeout=math.max(65,item[2]),type="oneshot"})
    else running=false end
  end
  running=true
  step()
end

local buttons = {"mouse:276","mouse:275","mouse:274"}
local function install(id, i, key, filter, mac)
  local label = "Omarchy Mouse Lab " .. id .. " " .. ({"G5","G4","G3"})[i]
  local pending
  hl.bind(key,function()
    local seq=profiles[id].buttons[i]
    pending=nil
    if #seq==1 and seq[1][1]=="F8" then pending=seq
    else run(seq,mac) end
  end,{description=label,dont_inhibit=true,device=filter})
  hl.bind(key,function()
    local seq=pending
    pending=nil
    if seq then run(seq,mac) end
  end,{description=label.." release",release=true,dont_inhibit=true,device=filter})
end

function hub.bind(mac)
  for id,p in pairs(profiles) do
    for i,key in ipairs(buttons) do
      if p.buttons[i]~=false then
        install(id,i,key,{inclusive=true,list=p.names},mac)
        if legacy[id] then install(id,i,"code:"..legacy[id][i],{inclusive=true,list=p.names},mac) end
      end
    end
  end
end

function hub.start()
  hub.bind(false)
  local function focus(window)
    local hop = window~=nil and window.class=="hoptodesk"
    if hop~=in_remote then hub.wheel(hop) end
  end
  hub.wheel(false)
  hl.on("window.active",focus)
  focus(hl.get_active_window())
end
return hub
