-- Ultra Weapon Gums: descriptions of Hidden Power and Fully Packed.
-- Same method as the Shopping Free mod's menu file.
local STATE_NAME="ZMUltraWeaponGumsText"
local LOG_NAME="ultra weapon gums"
-- loot = the gum's loot id, key/stock = the game's own description, text = the new one.
local GUMS={
 {loot=56164,key="zm_t10_gobblegum/machine_desc_hidden_power",
  stock="Upgrade your currently held weapon to Legendary rarity.",
  text="Upgrade your currently held weapon to Ultra rarity."},
 {loot=134416,key="zm_t10_gobblegum/machine_desc_fully_packed",
  stock="Upgrade Your Current Weapon to Pack-a-Punch level III.",
  text="Upgrade Your Current Weapon to Pack-a-Punch level IV."},
}

pcall(function()
local C=rawget(_G,"CLUA")
local hashFn=rawget(_G,"xhash") or rawget(_G,"PushXHash") or (type(C)=="table" and C.PushXHash)
local hashes={}
local function H(name)
 if hashes[name]==nil then
  local ok,v=false,nil
  if type(hashFn)=="function" then ok,v=pcall(hashFn,name) end
  hashes[name]=ok and v or name
 end
 return hashes[name]
end
local unpack=unpack or table.unpack

local old=rawget(_G,STATE_NAME)
if type(old)=="table" then old.enabled=false end
local S={enabled=true,ticks=0,known={}}
rawset(_G,STATE_NAME,S)

local function log(msg)
 local K=rawget(_G,"KRONOS")
 if type(K)=="table" and type(K.log)=="function" then pcall(K.log,LOG_NAME..": "..tostring(msg)) end
end

-- The game's tables use plain or hashed keys.
local function get(object,key)
 if object==nil then return nil end
 local ok,v=pcall(function() return object[key] end)
 if ok and v~=nil then return v end
 ok,v=pcall(function() return object[H(key)] end)
 if ok then return v end
end
local function setf(tbl,name,value)
 for _,key in ipairs({name,H(name)}) do
  local ok,cur=pcall(function() return tbl[key] end)
  if ok and cur~=nil then return pcall(function() tbl[key]=value end) end
 end
 return pcall(function() tbl[name]=value end)
end
local function call(object,key,...)
 local f=get(object,key)
 if type(f)=="function" then return f(object,...) end
end
local function localize(v)
 local f=get(rawget(_G,"Engine"),"Localize")
 if type(f)~="function" then return nil end
 local ok,r=pcall(f,v)
 if ok and type(r)=="string" and r~="" then return r end
end

-- The new description when v is one of our gums' stock descriptions, else nil.
-- v can be text, a text key or a hash of one.
local function replacement(v)
 if v==nil then return nil end
 local known=S.known[tostring(v)]
 if known then return known end
 local text=(type(v)=="string" and v or localize(v)) or ""
 for _,g in ipairs(GUMS) do
  local stock=localize(g.key)
  if text==g.stock or text==g.key or (stock and stock~=g.key and text==stock) then return g.text end
 end
end

-- ---- Gum pack menu, gum stash and the splash when you take a gum ----
local function patch()
 local gums=get(rawget(_G,"GOBBLEGUM"),"gobblegums")
 if type(gums)~="table" then return end
 local count=0
 for _,entry in pairs(gums) do
  if type(entry)=="table" then
   local loot=tonumber(get(entry,"lootid"))
   for _,g in ipairs(GUMS) do
    if loot==g.loot then
     for _,field in ipairs({"description","machineprompt"}) do
      local cur=get(entry,field)
      if cur~=g.text then
       -- Remember the stock value: the machine window may receive the same one.
       if field=="machineprompt" and cur~=nil and #tostring(cur)>3 then S.known[tostring(cur)]=g.text end
       setf(entry,field,g.text)
      end
     end
     count=count+1
    end
   end
  end
 end
 if count>0 and not S.logged then S.logged=true;log("descriptions changed: "..count) end
end

-- Patch as soon as the game builds the table, before the menu copies from it.
local function hookLoader()
 if S.loaderHooked then return end
 local data=get(rawget(_G,"GOBBLEGUM"),"data")
 local f=get(data,"loadgobblegumsbundle")
 if type(f)~="function" then return end
 S.loaderHooked=setf(data,"loadgobblegumsbundle",function(...)
  local n=select("#",...)
  local r={f(unpack({...},1,n))}
  if S.enabled then pcall(patch) end
  return unpack(r,1,table.maxn and table.maxn(r) or #r)
 end)
end

-- ---- The window at the gum machine ----
-- Its description arrives through a data source, so change it on the way.
local hooked=setmetatable({},{__mode="k"})
local function hookMachine()
 local ds=rawget(_G,"_DataSources")
 for _,k in ipairs({"cg","hud","hints","interactiveObject","description"}) do ds=get(ds,k) end
 if type(ds)~="table" or hooked[ds] then return end
 local ok,orig=pcall(function() return ds.AddSubscriber end)
 if not ok or type(orig)~="function" then return end
 local function add(self,...)
  local n=select("#",...)
  local args={...}
  for i=1,n do
   if type(args[i])=="function" then
    local cb=args[i]
    args[i]=function(value,...)
     if S.enabled then
      local good,new=pcall(replacement,value)
      if good and new~=nil then value=new end
     end
     return cb(value,...)
    end
    break
   end
  end
  return orig(self,unpack(args,1,n))
 end
 if pcall(function() ds.AddSubscriber=add end) then hooked[ds]=true end
end

local function tick()
 S.ticks=S.ticks+1
 if S.ticks%30==1 then pcall(hookLoader);pcall(patch) end
 pcall(hookMachine)
end

-- ---- Timer: a hidden element that re-arms itself ----
local function ensureTimer()
 if not S.enabled then return end
 local L=rawget(_G,"LUI")
 local getRoot=get(L,"GetRoot")
 local ok,root=false,nil
 if type(getRoot)=="function" then ok,root=pcall(getRoot) end
 if not ok or not root then root=get(L,"primaryRoot") end
 if not root then return end
 local okParent,parent=pcall(call,S.timer,"getParent")
 if S.timer and okParent and parent==root then return end
 if S.timer then pcall(call,S.timer,"closeTree") end
 S.timer=nil
 pcall(function()
  local host=get(get(L,"UIElement"),"new")()
  call(host,"SetHandleMouse",false);call(host,"setFocusable",false)
  call(root,"addElement",host);S.timer=host
  local function schedule()
   if not S.enabled or S.timer~=host then return end
   local animation=call(host,"Wait",16)
   if not animation then S.timer=nil;return end
   animation.onComplete=function()
    if not S.enabled or S.timer~=host then return end
    pcall(tick)
    pcall(schedule)
   end
  end
  schedule()
 end)
end

-- The timer dies when the UI is rebuilt; any input starts it again.
pcall(function()
 local input=get(rawget(_G,"LUI"),"UIRoot")
 local original=get(input,"QueueInput")
 if type(original)~="function" then return end
 local wrapped=function(...)
  if S.enabled then pcall(ensureTimer) end
  return original(...)
 end
 input.QueueInput=wrapped;input[H("QueueInput")]=wrapped
end)
pcall(ensureTimer)
pcall(tick)
end)
