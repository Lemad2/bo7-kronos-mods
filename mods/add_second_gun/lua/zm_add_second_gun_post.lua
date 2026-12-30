-- Two Primaries: the loadout's Melee slot offers every weapon class, wonder weapons first.
-- WEAPON[019d6f7e1141f969] sets up the row of class tabs; the Melee slot gets one with only the melee tab.
-- WEAPON[651a6c4adce94d00] fills the list for the chosen tab.
do
  local unpack = unpack or table.unpack
  local function pack(...) return { n = select("#", ...), ... } end
  local KNIFE, RIFLE = "sat_me_knife", "sat_ar_kiwi"
  -- One gun of each class: its bundle says what the class is called.
  local CLASSES = {
    { "sat_ww_mantis", "Wonder Weapons" }, { RIFLE, "Assault Rifles" }, { "sat_sm_hyena", "SMGs" },
    { "sat_sh_akita", "Shotguns" }, { "sat_lm_hades", "LMGs" }, { "sat_dm_kara", "Marksman Rifles" },
    { "sat_sn_aden", "Sniper Rifles" }, { "sat_pi_alcor", "Pistols" }, { "sat_la_fang", "Launchers" },
    { "sat_sl_crossbow", "Special" },
  }

  local function activate()
    local K = rawget(_G, "KRONOS")
    if type(K) ~= "table" or type(K.H) ~= "function" or type(rawget(_G, "Engine")) ~= "table" then return false end
    local old = rawget(_G, "__twoPrimariesV1")
    if type(old) == "table" then old.install(); return true end
    local H = K.H
    local S = { once = setmetatable({}, { __mode = "k" }), grids = setmetatable({}, { __mode = "k" }), added = {}, said = {} }
    rawset(_G, "__twoPrimariesV1", S)
    local function log(s) if type(K.log) == "function" then pcall(K.log, "two primaries: " .. tostring(s)) end end
    local function say(key, s) if not S.said[key] then S.said[key] = true; log(s) end end
    local function get(t, k)
      if t == nil then return nil end
      local ok, v = pcall(function() return t[k] end)
      if ok then return v end
    end
    -- Hashes are stored with or without their top bit; try both.
    local function alt(h) return string.format("%x", (tonumber(h:sub(1, 1), 16) + 8) % 16) .. h:sub(2) end
    local function fld(t, h)
      local v = get(t, H(h))
      if v ~= nil then return v, H(h) end
      local k = H(alt(h))
      return get(t, k), k
    end
    local function same(a, b) return a ~= nil and b ~= nil and (a == b or tostring(a) == tostring(b)) end
    local function source()
      local n = rawget(_G, "_DataSources")
      for _, h in ipairs({ "08a94a07b5502cf8", "41cbd901b87fabb6", "75e2f4190ce482de", "0c58f68f1b37dd22" }) do n = fld(n, h) end
      return n
    end
    local function selected(c)
      local m = fld(source(), "778b25789ce193d4")
      local f = get(m, "GetValue")
      if type(f) == "function" then return f(m, c) end
    end

    -- A tab keeps its class in one field, a gun's bundle in another.
    local CLASS, LABEL, GUN_CLASS = "1d49626c84a5882c", "39f7fcec8fcb623d", "556143152458180a"
    local function hash(s)
      local f = get(rawget(_G, "CLUA"), "PushXHash")
      if type(f) == "function" then return f(s) end
    end
    -- "xhash: #x<kind><up to 16 digits>": the digits without the kind and the top bit, and the kind
    local function digits(v)
      if type(v) == "string" then v = hash(v) end
      local kind, hex = tostring(v):match("#x(%x)(%x+)")
      if not kind then return nil end
      hex = string.rep("0", 16 - #hex) .. hex
      return string.format("%x", tonumber(hex:sub(1, 1), 16) % 8) .. hex:sub(2), tonumber(kind, 16), hex
    end
    local function sameClass(a, b)
      if a == nil or b == nil then return false end
      if same(a, b) then return true end
      local x, y = digits(a), digits(b)
      return x ~= nil and x == y
    end
    -- The class of a gun, in the same form (text or hash) as the ids of the game's tabs.
    local function classOf(ref, like)
      local b = get(Engine, H("f06093d047200548"))(H("31705bf9ed477170", 3) .. ref)
      local id = type(b) == "table" and fld(b, GUN_CLASS) or nil
      if type(id) == "string" and type(like) ~= "string" then id = hash(id) end
      if id ~= nil and type(like) ~= "string" then
        local _, want = digits(like)
        local _, have, hex = digits(id)
        if want and have and want ~= have then
          local ok, v = pcall(H, hex, want)
          if ok and sameClass(v, id) then id = v end
        end
      end
      return id
    end
    local function find(list, id)
      for _, t in ipairs(list) do if sameClass(fld(t, CLASS), id) then return t end end
    end

    -- native = the tabs of the slot being edited; returns a longer copy for the Melee slot, else nil
    local function extend(c, native)
      if type(native) ~= "table" or native[1] == nil then return nil end
      local like = fld(native[1], CLASS)
      local ids = {}
      for i, t in ipairs(native) do ids[i] = tostring(fld(t, CLASS)) .. " " .. tostring(fld(t, LABEL)) end
      say("native " .. #native, "tabs from the game: " .. table.concat(ids, ", ") .. "; knife " .. tostring(classOf(KNIFE, like)) .. ", rifle " .. tostring(classOf(RIFLE, like)))
      if find(native, classOf(RIFLE, like)) then return nil end
      local melee = find(native, classOf(KNIFE, like)) or find(native, "weapon_melee") or find(native, "weapon_melee2")
      if not melee then return nil end
      local list, mine = {}, {}
      for i, t in ipairs(native) do list[i] = t end
      local _, idKey = fld(melee, CLASS)
      local _, labelKey = fld(melee, LABEL)
      for _, e in ipairs(CLASSES) do
        local ok, id = pcall(classOf, e[1], like)
        if ok and id ~= nil and not find(list, id) then
          local tab = { [idKey] = id, [labelKey] = e[2] }
          list[#list + 1], mine[#mine + 1] = tab, tab
        end
      end
      S.added[c] = mine
      -- Carry Forward Unleashed's Favorites only looks in the tabs it knows
      local fav = rawget(_G, "__mwcfFavoritesV1")
      local known = type(fav) == "table" and type(fav.nativeTabs) == "table" and fav.nativeTabs[c]
      if type(known) == "table" then
        for _, t in ipairs(mine) do if not find(known, fld(t, CLASS)) then known[#known + 1] = t end end
      end
      local n = fld(source(), "21ac7d105ed3ea02")
      local set = get(n, "SetValue")
      if type(set) == "function" then set(n, c, #list) end
      say("tabs", "melee slot: " .. #native .. " tab(s) from the game, " .. #mine .. " added")
      return list
    end

    local function guns(menu)
      local n = 0
      for _, r in ipairs(get(menu, "_currentWeapons") or {}) do if get(r, "bundleData") ~= nil then n = n + 1 end end
      return n
    end
    -- If the game leaves an added tab empty, let Favorites build it as if every gun of that class were a favorite.
    local function fill(menu, c, tab)
      local fav = rawget(_G, "__mwcfFavoritesV1")
      if type(fav) ~= "table" or type(fav.buildFavorites) ~= "function" or type(fav.nativeTabs) ~= "table" then return end
      local tabs, saved, ready = fav.nativeTabs[c], fav.saved, fav.ready
      fav.nativeTabs[c], fav.saved, fav.ready = { tab }, setmetatable({}, { __index = function() return true end }), true
      local ok, err = pcall(fav.buildFavorites, menu, c)
      fav.nativeTabs[c], fav.saved, fav.ready = tabs, saved, ready
      if not ok then log("fill: " .. tostring(err)) end
    end

    local function hook(owner, h, make)
      local cur, key = fld(owner, h)
      if type(cur) ~= "function" then return end
      S.once[owner] = S.once[owner] or {}
      if S.once[owner][h] then return end
      S.once[owner][h] = true
      owner[key] = make(cur)
      log("hooked " .. h)
    end

    function S.install()
      if S.busy then return end
      S.busy = true
      local ok, err = pcall(function()
        local W = rawget(_G, "WEAPON")
        if type(W) ~= "table" then return end
        hook(W, "019d6f7e1141f969", function(orig)
          return function(grid, ...)
            local r = pack(orig(grid, ...))
            local getter, key = fld(grid, "75d2afc57ab57213")
            if type(getter) == "function" and S.grids[grid] ~= getter then
              local f = function(c, ...)
                local g = pack(getter(c, ...))
                S.added[c] = nil
                local good, list = pcall(extend, c, g[1])
                if not good then say("tabs failed", "tabs: " .. tostring(list)) elseif list then g[1] = list end
                return unpack(g, 1, g.n)
              end
              grid[key], S.grids[grid] = f, f
            end
            return unpack(r, 1, r.n)
          end
        end)
        hook(W, "651a6c4adce94d00", function(orig)
          return function(menu, c, ...)
            local r = pack(orig(menu, c, ...))
            local good, e = pcall(function()
              local id = selected(c)
              local tab = S.added[c] and find(S.added[c], id)
              if not tab then return end
              local n = guns(menu)
              if n == 0 then fill(menu, c, tab) end
              say("list " .. tostring(id), "slot " .. tostring(get(menu, "_weaponSlot")) .. ", " .. tostring(fld(tab, LABEL)) ..
                ": " .. n .. " guns from the game, " .. guns(menu) .. " shown")
            end)
            if not good then say("list failed", "list: " .. tostring(e)) end
            return unpack(r, 1, r.n)
          end
        end)
      end)
      S.busy = false
      if not ok then say("install", "install: " .. tostring(err)) end
    end
    S.install()
    log("loaded")
    return true
  end

  -- The menu tables appear over time, so look again after every file the menus load.
  if rawget(_G, "__twoPrimariesBoot") then activate(); return end
  rawset(_G, "__twoPrimariesBoot", true)
  for _, name in ipairs({ "require", "requireUnlessHotload", "requirexhash" }) do
    local orig = rawget(_G, name)
    if type(orig) == "function" then
      rawset(_G, name, function(...)
        local r = pack(orig(...))
        pcall(activate)
        return unpack(r, 1, r.n)
      end)
    end
  end
  pcall(activate)
end
