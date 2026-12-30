-- Wonder Weapons Anywhere: adds the Sundergat to the loadout's wonder weapons.
-- The game only has the Blundergat as a loadout gun (the Sundergat is a Blundergat
-- with two other parts), and a class can only store a real gun. So the row is the
-- hidden rifle sat_dm_tasman dressed up as the Sundergat; the match script
-- zm_wonder_anywhere.gsc swaps it for the real gun when you spawn.
do
  local CARRIER, BASE, NAME = "sat_dm_tasman", "sat_ww_mantis", "Sundergat"
  local CARRIER_LOOT, BASE_LOOT = 138772, 102433
  local unpack = unpack or table.unpack
  local function pack(...) return { n = select("#", ...), ... } end

  local function activate()
    local K = rawget(_G, "KRONOS")
    if type(K) ~= "table" or type(K.H) ~= "function" or type(rawget(_G, "Engine")) ~= "table" then return false end
    local old = rawget(_G, "__waSundergatV1")
    if type(old) == "table" then old.install(); return true end
    local H = K.H
    local S = { wrapped = setmetatable({}, { __mode = "k" }) }
    rawset(_G, "__waSundergatV1", S)
    local function log(s) if type(K.log) == "function" then pcall(K.log, "wonder anywhere: " .. tostring(s)) end end
    local function get(t, k)
      if t == nil then return nil end
      local ok, v = pcall(function() return t[k] end)
      if ok then return v end
    end

    local BUNDLE_FN, PREFIX = H("f06093d047200548"), H("31705bf9ed477170", 3)
    local LOCALIZE = H("aed84c33ec5f01ea")
    local REF, LOOT_ID, TITLE = H("89e9c01960f4c582"), H("8028887f70bf5eba"), H("c4bcadba8e631b86")
    local HIDE = H("8aed63dfe5400760")
    local LOOT_IMG, LOOT_NAME, ROW_IMG = H("ffa7ac7cb1a8d0c6"), H("176a0a7173b6d911"), H("88ec23607b53add1")

    -- Only the main menus are changed: in a match the rifle keeps its own name.
    local function menus()
      local fn = get(Engine, "InFrontend") or get(Engine, H("112586a3f4fb490e"))
      if type(fn) ~= "function" then return false end
      local ok, v = pcall(fn)
      return ok and v == true
    end
    local function isCarrier(b)
      local r = get(b, REF)
      return r ~= nil and tostring(r) == CARRIER
    end

    -- Put f(original) in place of owner[key], once per function.
    local function wrap(owner, key, make)
      local cur = get(owner, key)
      if type(cur) ~= "function" or S.wrapped[cur] then return end
      S.keys = S.keys or {}
      S.keys[owner] = S.keys[owner] or {}
      if S.keys[owner][key] then return end
      S.keys[owner][key] = true
      local f = make(cur)
      S.wrapped[f] = true
      owner[key] = f
    end

    local function dress(orig, b)
      local ok, base = pcall(orig, PREFIX .. BASE)
      if not ok or type(base) ~= "table" then return b end
      if S.dressed and S.base == base then return S.dressed end
      local own = { [REF] = get(b, REF), [LOOT_ID] = get(b, LOOT_ID), [TITLE] = NAME, [HIDE] = false }
      S.base = base
      S.dressed = setmetatable(own, { __index = base })
      if not S.logged then S.logged = true; log("Sundergat loadout entry ready") end
      return S.dressed
    end

    local function wrapRow(orig, change)
      return function(...)
        local g, m = orig(...), (...)
        if type(g) ~= "function" then return g end
        return function(c, ...)
          local r = pack(g(c, ...))
          if menus() then
            local ok, id = pcall(function() return m:GetValue(c) end)
            if ok and tonumber(id) == CARRIER_LOOT then
              local okV, v = pcall(change)
              if okV and v ~= nil then return v end
            end
          end
          return unpack(r, 1, r.n)
        end
      end
    end

    function S.install()
      if S.busy then return end
      S.busy = true
      local ok, err = pcall(function()
        wrap(Engine, BUNDLE_FN, function(orig)
          return function(...)
            local r = pack(orig(...))
            if type(r[1]) == "table" and isCarrier(r[1]) and menus() then return dress(orig, r[1]) end
            return unpack(r, 1, r.n)
          end
        end)
        wrap(Engine, LOCALIZE, function(orig)
          return function(key, ...)
            if key == NAME then return NAME end
            return orig(key, ...)
          end
        end)
        local LOOT, WEAPON = rawget(_G, "LOOT"), rawget(_G, "WEAPON")
        wrap(LOOT, LOOT_IMG, function(orig)
          return function(id, ...)
            if tonumber(id) == CARRIER_LOOT and menus() then id = BASE_LOOT end
            return orig(id, ...)
          end
        end)
        wrap(LOOT, LOOT_NAME, function(orig) return wrapRow(orig, function() return NAME end) end)
        wrap(WEAPON, ROW_IMG, function(orig)
          return wrapRow(orig, function() return LOOT[LOOT_IMG](BASE_LOOT) end)
        end)
        -- Carry Forward Unleashed drops the hidden rifle from every list: put our row back after the Blundergat.
        wrap(rawget(_G, "__mwcfCategoriesV1"), "regroup", function(orig)
          return function(list, ...)
            local row
            if type(list) == "table" and menus() then
              for _, e in ipairs(list) do
                local b = get(e, "bundleData")
                if b ~= nil and isCarrier(b) and get(b, TITLE) == NAME then row = e end
              end
            end
            local r = pack(orig(list, ...))
            if row then
              local at
              for i, e in ipairs(list) do
                local ref = get(get(e, "bundleData"), REF)
                if e == row then at = nil; break end
                if ref ~= nil and tostring(ref) == BASE then at = i + 1 end
              end
              if at then table.insert(list, at, row) end
            end
            return unpack(r, 1, r.n)
          end
        end)
      end)
      S.busy = false
      if not ok and S.err ~= tostring(err) then S.err = tostring(err); log("install: " .. S.err) end
    end

    S.install()
    return true
  end

  -- The menu tables appear over time, so look again after every file the menus load.
  if rawget(_G, "__waSundergatBoot") then activate(); return end
  rawset(_G, "__waSundergatBoot", true)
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
