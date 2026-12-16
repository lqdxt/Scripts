--// [EXECUTOR FUNCTIONS] \\--
local cclosure = (type(syn) == "table" and syn.newcclosure) or (type(syn_newcclosure) == "function" and syn_newcclosure) or (type(newcclosure) == "function") and newcclosure or function(f) return f end
local clonefunc = (type(cloneref) == "function" and cloneref) or (type(clonereference) == "function") and clonereference or function(i) return i end
local sethiddenfunc = (type(sethiddenstack) == "function" and sethiddenstack) or (type(setstackhidden) == "function") and setstackhidden or function(...) end
local hookmetafunc = (type(hookmetamethod) == "function" and hookmetamethod) or (type(hook_meta_method) == "function") and hook_meta_method or nil
local hookfunc = (type(hookfunction) == "function" and hookfunction) or (type(replacefunction) == "function") and replacefunction or (type(hookfunc) == "function" and hookfunc) or (type(replacefunc) == "function") and replacefunc or (type(detourfunction) == "function" and detourfunction) or (type(detour_function) == "function") and detour_function or nil
local getconstsfunc = (type(getconstants) == "function" and getconstants) or (type(debug) == "table" and type(debug.getconstants) == "function") and debug.getconstants or nil
local genv = (type(getgenv) == "function" and getgenv()) or (type(getfenv) == "function") and getfenv() or _G
local getconsfunc = (type(getconnections) == "function") and getconnections or nil

local SRC = {}

local GetService = function(name: string): any
 if SRC[name] then return SRC[name] end
 local ok, svc = pcall(game.GetService, game, name)
 if ok then
  SRC[name] = svc
  return svc
 end
 return nil
end

-- check
if not hookmetafunc then error("hookmetamethod is required") end
if not hookfunc then error("hookfunction is required") end

-- this
local SPOOFED = setmetatable({}, { __mode = "k" })

local SpoofAdd = function(f)
 if type(f) == "function" then SPOOFED[f] = true end
end

local SpoofHook = function(orig, wrapper, live_getter)
 local hooked = hookfunc(orig, wrapper)
 SpoofAdd(orig)
 if hooked ~= orig then SpoofAdd(hooked) end
 if live_getter then
  local ok, live = pcall(live_getter)
  if ok then SpoofAdd(live) end
 end
 return hooked
end

-- defaults
local def = {
 Adonis = true,
 RemoteAntiCheat = false,
 HideClientLogs = false,
 GC_Spoof = true,
 GC_Variance = 250,
 MemorySpoof = true,
 HideRatio = 40,
 ShuffleAssets = true,
 HideFocus = true,
 EnvSpoof = true,
 Aggressive = false,
 Mimic = {
  Enabled = false,
  MinSamples = 5,
  IntervalVariance = 0.25,
  PayloadVariance = 0.90,
  IntervalTolerance = 1.5,
  MaxMocks = 0,
 },
}

local Lull = {
 ProtectGui = nil,
 Options = {},
}

--// [SPOOFER & BYPASSER] \\--
local SpoofBypass = function(ProtectGui: Instance?, Options: {[string]: boolean | number}?): ()
 if ProtectGui == nil then ProtectGui = Lull.ProtectGui end
 if Options == nil then Options = Lull.Options end
 Options = Options or {}

 local function merge_opts(Options, def)
  local opt = {}
  for k, default in pairs(def) do
   local u = Options[k]
   if type(default) == "table" then
    opt[k] = merge_opts(type(u) == "table" and u or {}, default)
   elseif u == nil then
    opt[k] = default
   elseif type(default) == "number" then
    u = tonumber(u)
    opt[k] = (u and u >= 0) and u or default
   else
    opt[k] = u and true or false
   end
  end
  return opt
 end

 local opt = merge_opts(Options, def)

 repeat
  task.wait()
 until game:IsLoaded()

 local namecall_handlers = {}
 local function __namecall(fn)
  namecall_handlers[#namecall_handlers + 1] = fn
 end

 local original_nm
 original_nm = hookmetafunc(game, "__namecall", cclosure(function(self, ...)
  if not checkcaller() then
   local m = getnamecallmethod()
   for i = 1, #namecall_handlers do
    local packed = namecall_handlers[i](self, m, original_nm, ...)
    if packed then
     return table.unpack(packed, 1, packed.n)
    end
   end
  end
  return original_nm(self, ...)
 end))

 -- Adonis Bypass
 if opt.Adonis then
  local df = function() return end
  local hooked_detected, hooked_kill, hooked_disconnect, hooked_index, hooked_send = {}, {}, {}, {}, {}
  local got_anti, got_client, got_kill, got_remote = false, false, false, false
  local scanning = false

  local function safe_hook(set, f, wrapper)
   if type(f) ~= "function" or set[f] then return nil end
   set[f] = true
   local ok, h = pcall(hookfunc, f, wrapper)
   if ok and type(h) == "function" and h ~= f then set[h] = true end
   return (ok and type(h) == "function") and h or nil
  end

  __namecall(function(self, m, orig, ...)
   if m == "Kick" or m == "kick" then
    return table.pack()
   end
   return nil
  end)

  task.spawn(function()
   pcall(function()
    local players = GetService("Players")
    local lp = players and players.LocalPlayer
    if lp then
     pcall(function()
      local k = lp.Kick
      if type(k) == "function" then pcall(hookfunc, k, cclosure(function() return end)) end
     end)
     pcall(function()
      local k = lp.kick
      if type(k) == "function" then pcall(hookfunc, k, cclosure(function() return end)) end
     end)
    end
   end)
  end)

  local function scan_once()
   if scanning then return end
   scanning = true
   pcall(function()
    local i = 0
    for _, v in getgc(true) do
     i = i + 1
     if i % 20000 == 0 then task.wait() end
     if got_anti and got_client and got_kill and got_remote then break end
     if type(v) ~= "table" then continue end
     local tbl = v

     local d = rawget(tbl, "Detected")
     if type(d) == "function" then
      if type(rawget(tbl, "AddDetector")) == "function" or rawget(tbl, "Detectors") ~= nil then
       got_anti = true
       safe_hook(hooked_detected, d, cclosure(function() return true end))
      end
     end

     if type(rawget(tbl, "Handlers")) == "table"
      and type(rawget(tbl, "Modules")) == "table"
      and type(rawget(tbl, "Deps")) == "table" then
      got_client = true
      local disc = rawget(tbl, "Disconnect")
      if type(disc) == "function" then
       safe_hook(hooked_disconnect, disc, cclosure(function() return end))
      end
      local mt = getmetatable(tbl)
      if type(mt) == "table" then
       local idx = rawget(mt, "__index")
       if type(idx) == "function" then
        if not hooked_index[idx] then
         local trampoline
         local wrapper = cclosure(function(self, key, ...)
          if not checkcaller() and (key == "Kill" or key == "kill") then
           return df
          end
          if trampoline then return trampoline(self, key, ...) end
         end)
         trampoline = safe_hook(hooked_index, idx, wrapper)
         if not trampoline then trampoline = idx end
        end
        if not got_kill then
         local ok2, kf = pcall(idx, tbl, "Kill")
         if ok2 and type(kf) == "function" then
          got_kill = true
          safe_hook(hooked_kill, kf, cclosure(function() return end))
         end
        end
       end
      end
     end

     local snd = rawget(tbl, "Send")
     if type(snd) == "function" and type(rawget(tbl, "Get")) == "function"
      and not hooked_send[snd] then
      got_remote = true
      local trampoline
      local wrapper = cclosure(function(a, b, ...)
       local method, rest
       if a == tbl then
        method = b
        rest = table.pack(...)
       else
        method = a
        rest = table.pack(b, ...)
       end
       if not checkcaller() then
        if type(method) == "string" then
         local lm = string.lower(method)
         if lm == "logerror" or lm == "report" or lm == "detected" or lm == "anticheat"
          or lm == "ban" or lm == "kick" or lm == "crash" then
          return
         end
        end
        for j = 1, rest.n do
         local s = rest[j]
         if type(s) == "string" then
          local ls = string.lower(s)
          if ls:find("exploit", 1, true) or ls:find("tamper", 1, true)
           or ls:find("noclip", 1, true) or ls:find("cheat", 1, true)
           or ls:find("detected", 1, true) or ls:find("violat", 1, true)
           or ls:find("bypass", 1, true) then
           return
          end
         end
        end
       end
       if trampoline then return trampoline(a, b, ...) end
      end)
      trampoline = safe_hook(hooked_send, snd, wrapper)
      if not trampoline then trampoline = snd end
     end
    end
   end)
   scanning = false
  end

  task.spawn(function()
   for attempt = 1, 5 do
    if got_anti and got_client and got_kill and got_remote then break end
    scan_once()
    if got_anti and got_client and got_kill and got_remote then break end
    task.wait(attempt == 1 and 0.25 or 1)
   end
  end)

  task.spawn(function()
   pcall(function()
    local rd = getrenv().debug
    if type(rd) ~= "table" or type(rd.info) ~= "function" then return end
    if rd.__acs_info_hooked then return end
    rd.__acs_info_hooked = true
    local orig
    local function spoofed_info(f, opts, ...)
     if not checkcaller() and type(f) == "function"
      and (hooked_detected[f] or hooked_kill[f] or hooked_disconnect[f]) then
      if opts == nil then return "=[C]" end
      if type(opts) == "string" then
       local out, n = {}, 0
       for i = 1, #opts do
        local c = string.sub(opts, i, i)
        if c == "s" then n = n + 1; out[n] = "=[C]"
        elseif c == "S" then n = n + 3; out[n - 2], out[n - 1], out[n] = "=[C]", "[C]", "C"
        elseif c == "l" then n = n + 3; out[n - 2], out[n - 1], out[n] = -1, -1, -1
        elseif c == "n" then n = n + 2; out[n - 1], out[n] = nil, ""
        elseif c == "a" then n = n + 2; out[n - 1], out[n] = 0, false
        elseif c == "u" then n = n + 3; out[n - 2], out[n - 1], out[n] = 0, 0, false
        elseif c == "f" then n = n + 1; out[n] = f
        elseif c == "L" then n = n + 2; out[n - 1], out[n] = {}, {}
        elseif c == "r" then n = n + 1; out[n] = "C"
        end
       end
       return table.unpack(out, 1, n)
      end
      if type(opts) == "table" then
       local out = {}
       if opts.S or opts.source then out.source, out.short_src, out.what = "=[C]", "[C]", "C" end
       if opts.l or opts.line then out.currentline, out.linedefined, out.lastlinedefined = -1, -1, -1 end
       if opts.n or opts.name then out.name, out.namewhat = nil, "" end
       if opts.a or opts.arity then out.nparams, out.isvararg = 0, false end
       if opts.u then out.nups, out.nparams, out.isvararg = 0, 0, false end
       if opts.f or opts.func then out.func = f end
       if opts.L or opts.lines then out.lines, out.activelines = {}, {} end
       if opts.r or opts.what then out.what = "C" end
       return out
      end
      return "=[C]"
     end
     if orig then return orig(f, opts, ...) end
    end
    orig = hookfunc(rd.info, cclosure(spoofed_info))
   end)
  end)
 end

 -- Remote Anticheat Bypass
 if opt.RemoteAntiCheat then
  task.spawn(function()
   local flagged = {}

   local STRONG = {
    "exploit", "cheat", "hack", "noclip", "tamper",
    "bypass", "violat", "unauthor", "suspicious", "detected",
   }

   local VERBS = { "remov", "delet", "modif" }
   local TARGETS = {
    "game component", "component", "humanoid",
    "script", "map", "value", "part", "body",
   }

   local function has_any(s, list)
    for i = 1, #list do
     if s:find(list[i], 1, true) then return true end
    end
    return false
   end

   local function is_report_payload(v)
    if type(v) ~= "string" then return false end
    local lv = string.lower(v)
    if has_any(lv, STRONG) then return true end
    if has_any(lv, VERBS) and has_any(lv, TARGETS) then return true end
    return false
   end

   __namecall(function(self, m, orig, ...)
    if typeof(self) ~= "Instance" then return nil end
    if m ~= "FireServer" and m ~= "InvokeServer" then return nil end

    local args = table.pack(...)
    if args.n < 1 then return nil end

    local v = args[1]

    if args.n == 1 and v == 1 then
     flagged[self] = true
     return nil
    end
    if v == 2 then
     if args.n == 1 or flagged[self] then
      return table.pack()
     end
    end

    if is_report_payload(v) then
     return table.pack()
    end

    return nil
   end)
  end)
 end

 -- Hide Client Logs
 if opt.HideClientLogs then
  task.spawn(function()
   pcall(function()
    local ls = GetService("LogService")
    if not ls then return end

    local sc = GetService("ScriptContext")
    local sc_err = sc and sc.Error

    local RAW_NAMES = {
     "getrawmetatable", "setrawmetatable",
     "hookfunction", "hookmetamethod",
     "newcclosure", "newlclosure",
     "getgenv", "getrenv", "getsenv", "getmenv", "gettenv",
     "getgc", "getnilinstances", "getinstances", "getloadedmodules",
     "getconnections", "firesignal",
     "firetouchinterest", "fireclickdetector", "fireproximityprompt",
     "sethiddenproperty", "gethiddenproperty",
     "setsimulationradius", "getsimulationradius",
     "getthreadidentity", "setthreadidentity",
     "getidentity", "setidentity",
     "checkcaller",
     "islclosure", "iscclosure", "isexecutorclosure",
     "setclipboard", "setrbxclipboard",
     "identifyexecutor", "getexecutorname",
     "decompile", "getscriptbytecode", "getscriptclosure",
     "http_request", "httpget", "httpgetasync",
     "queue_on_teleport", "queueonteleport",
     "saveinstance", "saveplace",
     "cleardrawings", "drawing.new",
     "cache.invalidate", "cache.replace", "cache.iscached",
     "cloneref", "clonefunction", "compareinstances",
     "getstack", "setstack",
     "getupvalue", "setupvalue", "getupvalues",
     "getproto", "getprotos", "setproto",
     "getconstants", "getconstant", "setconstant",
     "getregistry", "getreg",
     "gethui",
     "current identity is", "gui made by kujo",
     "tetanus reloaded hooked", "reviz admin",
     "infinite yield is already loaded", "infinite yield is already",
     "iy_debug", "returning json", "shattervast",
     "failed to parse json", "failed to load",
     "meshcontentprovider failed to process",
     "unknown 'active' animation:", "http=",
     "unc environment check", "kill by avexus",
     "depricated & drop support on",
     "hookmt", "lollodev5123 was here",
    }

    local function esc(s)
     return (string.lower(s):gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%1"))
    end
    local pats = table.create(#RAW_NAMES)
    for i = 1, #RAW_NAMES do
     pats[i] = esc(RAW_NAMES[i])
    end
    local EXPLOIT_PATTERN = table.concat(pats, "|")

    local function is_exploit_log(msg)
     if type(msg) ~= "string" or #msg < 4 then return false end
     return string.lower(msg):find(EXPLOIT_PATTERN) ~= nil
    end

    local ours, queue, qmax = {}, {}, 1000
    local function track(msg)
     if type(msg) == "string" and #msg > 0 and not ours[msg] then
      ours[msg] = true
      queue[#queue + 1] = msg
      while #queue > qmax do
       local old = table.remove(queue, 1)
       ours[old] = nil
      end
     end
    end

    if type(genv.print) == "function" then
     local np
     np = SpoofHook(genv.print, cclosure(function(...)
      if checkcaller() then
       local n = select("#", ...)
       for i = 1, n do track(tostring((select(i, ...)))) end
      end
      return np(...)
     end))
    end
    if type(genv.warn) == "function" then
     local nw
     nw = SpoofHook(genv.warn, cclosure(function(...)
      if checkcaller() then
       local n = select("#", ...)
       for i = 1, n do track(tostring((select(i, ...)))) end
      end
      return nw(...)
     end))
    end
    if type(genv.error) == "function" then
     local ne
     ne = SpoofHook(genv.error, cclosure(function(msg, ...)
      if checkcaller() then track(tostring(msg)) end
      return ne(msg, ...)
     end))
    end

    local function isours(m)
     if type(m) ~= "string" then return false end
     if ours[m] then return true end
     for i = 1, #queue do
      if m:find(queue[i], 1, true) then return true end
     end
     return false
    end

    local function should_filter(m)
     return isours(m) or is_exploit_log(m)
    end

    local function filter(t)
     if type(t) ~= "table" then return t end
     local out, n = {}, 0
     for i = 1, #t do
      local e = t[i]
      if not (type(e) == "table" and should_filter(e.message)) then
       n = n + 1
       out[n] = e
      end
     end
     return out
    end

    local msgout = ls.MessageOut

    pcall(function()
     if not getconsfunc then return end
     local seen = {}
     for _, conn in ipairs(getconsfunc(msgout)) do
      local f = conn.Function
      if type(f) == "function" and not seen[f] then
       seen[f] = true
       local nh
       nh = SpoofHook(f, cclosure(function(msg, ...)
        if should_filter(msg) then return end
        return nh(msg, ...)
       end))
      end
     end
    end)

    pcall(function()
     if not sc_err then return end
     if not getconsfunc then return end
     local seen = {}
     for _, conn in ipairs(getconsfunc(sc_err)) do
      local f = conn.Function
      if type(f) == "function" and not seen[f] then
       seen[f] = true
       local nh
       nh = SpoofHook(f, cclosure(function(msg, trace, script)
        if is_exploit_log(msg) or is_exploit_log(trace) or is_exploit_log(script) then
         return
        end
        return nh(msg, trace, script)
       end))
      end
     end
    end)

    if type(ls.GetLogHistory) == "function" then
     local glh
     glh = SpoofHook(ls.GetLogHistory, cclosure(function(self, ...)
      if checkcaller() then return glh(self, ...) end
      return filter(glh(self, ...))
     end))
    end

    __namecall(function(self, m, orig, ...)
     if self == ls and (m == "GetLogHistory" or m == "getloghistory") then
      return table.pack(filter(orig(self, ...)))
     end
     if self == msgout then
      if m == "Connect" or m == "connect" or m == "Once" or m == "once" then
       local cb = ...
       if type(cb) == "function" then
        return table.pack(orig(self, cclosure(function(msg, ...)
         if should_filter(msg) then return end
         return cb(msg, ...)
        end), select(2, ...)))
       end
      elseif m == "Wait" or m == "wait" then
       while true do
        local packed = table.pack(orig(self, ...))
        if not should_filter(packed[1]) then
         return packed
        end
       end
      end
     end
     if self == sc_err then
      if m == "Connect" or m == "connect" or m == "Once" or m == "once" then
       local cb = ...
       if type(cb) == "function" then
        return table.pack(orig(self, cclosure(function(msg, trace, script)
         if is_exploit_log(msg) or is_exploit_log(trace) or is_exploit_log(script) then
          return
         end
         return cb(msg, trace, script)
        end), select(2, ...)))
       end
      elseif m == "Wait" or m == "wait" then
       while true do
        local packed = table.pack(orig(self, ...))
        local hit = false
        for i = 1, packed.n do
         if is_exploit_log(packed[i]) then hit = true; break end
        end
        if not hit then return packed end
       end
      end
     end
     return nil
    end)
   end)
  end)
 end

 -- GC Spoofer
 if opt.GC_Spoof then
  task.spawn(function()
   local rs = clonefunc(GetService("RunService"))
   local floor = math.floor
   local hidden_scale = math.clamp((opt.HideRatio or 40) / 100, 0.1, 1.0)

   local mxm, stable = 0, 0
   while task.wait() do
    local c = gcinfo()
    if c >= mxm then mxm = c; stable = 0
    else stable += 1; if stable >= 10 then break end end
   end
   task.wait(0.5)

   local renv = getrenv()
   local real_gcinfo = renv.gcinfo
   local real_collect = renv.collectgarbage

   local wobble_amp = math.max((opt.GC_Variance or 250) * 0.3, 4)
   local wobble_phase, wobble = 0, 0

   local frame_counter = 0

   local o1, o2
   local o1_ready = false
   local last_real = real_gcinfo()

   local cached_spoof = nil
   local cached_spoof_frame = -1

   local function real_value()
    if o1_ready and o1 then return o1() end
    return last_real
   end

   local function spoof_int()
    if frame_counter ~= cached_spoof_frame then
     cached_spoof_frame = frame_counter
     cached_spoof = floor(real_value() * hidden_scale + wobble)
    end
    return cached_spoof
   end

   rs.Stepped:Connect(function()
    frame_counter += 1
    if not o1_ready or not o1 then return end
    local real_now = o1()
    local delta = real_now - last_real
    last_real = real_now
    wobble_phase += (delta > 0) and 0.12 or 0.06
    if wobble_phase > math.pi * 2 then wobble_phase -= math.pi * 2 end
    local tri = 1 - math.abs((wobble_phase / math.pi) % 2 - 1) * 2
    wobble = tri * wobble_amp
   end)

   o1 = SpoofHook(real_gcinfo, cclosure(function(...)
    if not checkcaller() then
     return spoof_int()
    end
    if o1_ready and o1 then return o1(...) end
    return last_real
   end))
   o1_ready = (o1 ~= nil)

   o2 = SpoofHook(real_collect, cclosure(function(arg, ...)
    if not checkcaller() and arg == "count" then
     return spoof_int()
    end
    if not o2 then return 0 end
    local s, r = pcall(o2, arg, ...)
    return s and r or 0
   end))
  end)
 end

 -- Memory Spoofer
 if opt.MemorySpoof then
  task.spawn(function()
   local sts = clonefunc(GetService("Stats"))
   local hidden_scale = math.clamp((opt.HideRatio or 40) / 100, 0.1, 1.0)

   local function tracking_on()
    local ok, v = pcall(function() return sts.MemoryTrackingEnabled end)
    if ok and v == false then return false end
    return true
   end

   local orig_total = sts.GetTotalMemoryUsageMb
   local orig_tag = sts.GetMemoryUsageMbForTag
   local orig_all = sts.GetMemoryUsageMbAllCategories

   local o_total, o_tag, o_all

   local function scale_num(real)
    if type(real) ~= "number" or real <= 0 then return real end
    return real * hidden_scale
   end

   local function scale_table(real)
    if type(real) ~= "table" then return real end
    local spoofed = {}
    for i, v in ipairs(real) do
     spoofed[i] = (type(v) == "number") and (v * hidden_scale) or v
    end
    return spoofed
   end

   o_total = SpoofHook(orig_total, cclosure(function(self, ...)
    if not checkcaller() then
     if not tracking_on() then return 0 end
     return scale_num(o_total(self, ...))
    end
    return o_total(self, ...)
   end))

   o_tag = SpoofHook(orig_tag, cclosure(function(self, tag, ...)
    if not checkcaller() then
     if not tracking_on() then return 0 end
     return scale_num(o_tag(self, tag, ...))
    end
    return o_tag(self, tag, ...)
   end))

   o_all = SpoofHook(orig_all, cclosure(function(self, ...)
    if not checkcaller() then
     if not tracking_on() then return {} end
     return scale_table(o_all(self, ...))
    end
    return o_all(self, ...)
   end))

   __namecall(function(self, m, orig, ...)
    if typeof(self) == "Instance" and self.ClassName == "Stats" then
     if m == "GetTotalMemoryUsageMb" or m == "getTotalMemoryUsageMb" then
      if not tracking_on() then return table.pack(0) end
      return table.pack(scale_num(o_total(self, ...)))
     elseif m == "GetMemoryUsageMbForTag" or m == "getMemoryUsageMbForTag" then
      if not tracking_on() then return table.pack(0) end
      return table.pack(scale_num(o_tag(self, ...)))
     elseif m == "GetMemoryUsageMbAllCategories" or m == "getMemoryUsageMbAllCategories" then
      if not tracking_on() then return table.pack({}) end
      return table.pack(scale_table(o_all(self, ...)))
     end
    end
    return nil
   end)
  end)
 end

 -- Shuffle Assets
 if opt.ShuffleAssets then
  task.spawn(function()
   local cnt = clonefunc(GetService("ContentProvider"))
   local cg = clonefunc(GetService("CoreGui"))
   local g = clonefunc(game)
   local rng = Random.new()

   local function is_root(x)
    return x == g or x == game
   end

   local function is_cgui(x)
    return x == cg
   end

   local function shuffle(t)
    for i = #t, 2, -1 do
     local j = rng:NextInteger(1, i)
     t[i], t[j] = t[j], t[i]
    end
    return t
   end

   local function live_game_assets()
    local out, n = {}, 0
    for _, v in ipairs(g:GetDescendants()) do
     if v:IsA("ImageLabel") and type(v.Image) == "string" and v.Image ~= "" then
      if not (v.Image:find("rbxassetid://", 1, true) and v:IsDescendantOf(cg)) then
       n += 1; out[n] = v.Image
      end
     end
    end
    return out
   end

   local function live_cg_assets()
    local out, n = {}, 0
    for _, v in ipairs(cg:GetDescendants()) do
     if v:IsA("ImageLabel") and type(v.Image) == "string" and v.Image ~= ""
      and not v.Image:find("rbxassetid://", 1, true) then
      n += 1; out[n] = v.Image
     end
    end
    return out
   end

   local function expand(passed)
    local out, n = {}, 0
    local done_game, done_cg = false, false
    for _, item in ipairs(passed) do
     if is_root(item) then
      if not done_game then
       done_game = true
       local live = live_game_assets()
       for i = 1, #live do n += 1; out[n] = live[i] end
      end
     elseif is_cgui(item) then
      if not done_cg then
       done_cg = true
       local live = live_cg_assets()
       for i = 1, #live do n += 1; out[n] = live[i] end
      end
     else
      n += 1; out[n] = item
     end
    end
    return shuffle(out)
   end

   local function needs_expand(list)
    for _, item in ipairs(list) do
     if is_root(item) or is_cgui(item) then return true end
    end
    return false
   end

   local plb
   plb = SpoofHook(cnt.PreloadAsync, cclosure(function(a, b, c)
    if not checkcaller() and typeof(a) == "Instance" and type(b) == "table"
     and needs_expand(b) then
     return plb(a, expand(b), c)
    end
    return plb(a, b, c)
   end))

   __namecall(function(self, m, orig, ...)
    if (m == "preloadAsync" or m == "PreloadAsync")
     and typeof(self) == "Instance" and self.ClassName == "ContentProvider" then
     local a = ...
     if type(a) == "table" and needs_expand(a) then
      return table.pack(orig(self, expand(a), select(2, ...)))
     end
    end
    return nil
   end)
  end)
 end

 -- Hide Focused TextBox
 if opt.HideFocus then
  task.spawn(function()
   if not ProtectGui then return end
   local idf = clonefunc(game).IsDescendantOf

   __namecall(function(self, m, orig, ...)
    if typeof(self) == "Instance"
     and m == "GetFocusedTextBox" and self.ClassName == "UserInputService" then
     local tb = orig(self, ...)
     if tb and typeof(tb) == "Instance" then
      local ok, e = pcall(idf, tb, ProtectGui)
      if not ok and (type(e) == "string" and e:find("current identity", 1, true) or tostring(e):find("current identity", 1, true)) then
       return table.pack(nil)
      end
     end
     return table.pack(tb)
    end
    return nil
   end)
  end)
 end

 -- Environment Spoofer
 if opt.EnvSpoof then
  task.spawn(function()
   local renv = getrenv()
   local rd = renv.debug
   if type(rd) ~= "table" then return end

   local CI = {
    source = "=[C]", short_src = "[C]", what = "C",
    currentline = -1, linedefined = -1, lastlinedefined = -1,
    nups = 0, nparams = 0, isvararg = true,
    name = nil, namewhat = "",
   }

   local function table_info(f, opts)
    local out = {}
    if type(opts) == "string" then
     for i = 1, #opts do
      local c = opts:sub(i, i)
      if c == "S" or c == "s" then
       out.source, out.short_src, out.what = CI.source, CI.short_src, CI.what
      elseif c == "l" then
       out.currentline, out.linedefined, out.lastlinedefined = CI.currentline, CI.linedefined, CI.lastlinedefined
      elseif c == "n" then
       out.name, out.namewhat = CI.name, CI.namewhat
      elseif c == "u" then
       out.nups, out.nparams, out.isvararg = CI.nups, CI.nparams, CI.isvararg
      elseif c == "a" then
       out.nparams, out.isvararg = CI.nparams, CI.isvararg
      elseif c == "f" then
       out.func = f
      elseif c == "L" then
       out.lines, out.activelines = {}, {}
      elseif c == "r" then
       out.what = CI.what
      end
     end
    elseif type(opts) == "table" then
     for k, v in pairs(opts) do
      if v then
       if k == "source" or k == "what" then
        out.source, out.short_src, out.what = CI.source, CI.short_src, CI.what
       elseif k == "line" then
        out.currentline, out.linedefined, out.lastlinedefined = CI.currentline, CI.linedefined, CI.lastlinedefined
       elseif k == "name" then
        out.name, out.namewhat = CI.name, CI.namewhat
       elseif k == "arity" or k == "nparams" then
        out.nparams, out.isvararg = CI.nparams, CI.isvararg
       elseif k == "nups" then
        out.nups = CI.nups
       elseif k == "func" then
        out.func = f
       elseif k == "lines" then
        out.lines, out.activelines = {}, {}
       end
      end
     end
    end
    return out
   end

   local function positional_info(f, opts)
    local rets = {}
    for i = 1, #opts do
     local c = opts:sub(i, i)
     if c == "s" or c == "S" then
      rets[#rets+1] = CI.source
      rets[#rets+1] = CI.short_src
      rets[#rets+1] = CI.what
     elseif c == "l" then
      rets[#rets+1] = CI.currentline
      rets[#rets+1] = CI.linedefined
      rets[#rets+1] = CI.lastlinedefined
     elseif c == "n" then
      rets[#rets+1] = CI.name
      rets[#rets+1] = CI.namewhat
     elseif c == "a" then
      rets[#rets+1] = CI.nparams
      rets[#rets+1] = CI.isvararg
     elseif c == "u" then
      rets[#rets+1] = CI.nups
     elseif c == "f" then
      rets[#rets+1] = f
     elseif c == "L" then
      rets[#rets+1] = {}
     elseif c == "r" then
      rets[#rets+1] = CI.what
     end
    end
    return table.unpack(rets, 1, #rets)
   end

   -- no debug.getinfo

   if type(rd.info) == "function" then
    local di = rd.info
    local hooked
    hooked = hookfunc(di, cclosure(function(f, opts, ...)
     if not checkcaller() and type(f) == "function" and SPOOFED[f] then
      if opts == nil then return positional_info(f, "s") end
      if type(opts) == "table" then return table_info(f, opts) end
      return positional_info(f, opts)
     end
     return hooked(f, opts, ...)
    end))
    SpoofAdd(di); if hooked ~= di then SpoofAdd(hooked) end
    SpoofAdd(rd.info)
   end

   if type(renv.getfenv) == "function" then
    local gf = renv.getfenv
    local hooked
    hooked = hookfunc(gf, cclosure(function(f)
     if f == nil then return hooked(2) end
     local t = type(f)
     if t == "number" then
      if f < 0 then
       error("bad argument #1 to 'getfenv' (level must be greater than or equal to 0)", 2)
      end
      return hooked(f + 1)
     elseif t == "function" then
      if SPOOFED[f] then return getrenv() end
      return hooked(f)
     else
      error("bad argument #1 to 'getfenv' (number or function expected)", 2)
     end
    end))
    SpoofAdd(gf); if hooked ~= gf then SpoofAdd(hooked) end
    SpoofAdd(renv.getfenv)
   end

   if type(renv.setfenv) == "function" then
    local sf = renv.setfenv
    local hooked
    hooked = hookfunc(sf, cclosure(function(f, env)
     if type(f) == "number" then
      if f < 0 then
       error("bad argument #1 to 'setfenv' (level must be greater than or equal to 0)", 2)
      end
      return hooked(f + 1, env)
     elseif type(f) == "function" then
      return hooked(f, env)
     else
      error("bad argument #1 to 'setfenv' (number or function expected)", 2)
     end
    end))
    SpoofAdd(sf); if hooked ~= sf then SpoofAdd(hooked) end
    SpoofAdd(renv.setfenv)
   end

   pcall(function()
    if type(renv.loadstring) == "function" then
     local hooked_ls
     hooked_ls = SpoofHook(renv.loadstring, cclosure(function(...)
      if not checkcaller() then
       error("loadstring() is not available", 2)
      end
      return hooked_ls(...)
     end))
    end
   end)

   pcall(function()
    local orig_newindex
    orig_newindex = hookmetafunc(game, "__newindex", cclosure(function(self, key, value, ...)
     if not checkcaller() and key == "RobloxLocked" and value == true then
      error("Unable to assign property RobloxLocked. Property is read only", 2)
     end
     return orig_newindex(self, key, value, ...)
    end))
   end)
  end)
 end

 -- Aggressive Mode
 if opt.Aggressive then
  task.spawn(function()
   if not getconstsfunc then
    error("getconstants is required")
   end

   local dead_sig_cache = setmetatable({}, { __mode = "k" })
   local function get_dead_signal(inst)
    local sig = dead_sig_cache[inst]
    if not sig then
     local be = Instance.new("BindableEvent")
     sig = be.Event
     pcall(function() rawset(inst, "__acs_dead_sig_hold", be) end)
     dead_sig_cache[inst] = sig
    end
    return sig
   end

   __namecall(function(self, m, orig, ...)
    if m ~= "GetPropertyChangedSignal" and m ~= "getpropertychangedsignal" then
     return nil
    end
    local prop = ...
    if prop ~= "Disabled" then return nil end
    if typeof(self) ~= "Instance" then return nil end
    if not self:IsA("LuaSourceContainer") then return nil end
    return table.pack(get_dead_signal(self))
   end)

   local scripts, seen = {}, {}
   local function add(s)
    if typeof(s) == "Instance" and not seen[s] then
     seen[s] = true
     table.insert(scripts, s)
    end
   end

   pcall(function()
    for _, v in ipairs(game:GetDescendants()) do
     if v:IsA("LuaSourceContainer") then add(v) end
    end
   end)
   pcall(function()
    for _, v in ipairs(getnilinstances()) do
     if v:IsA("LuaSourceContainer") then add(v) end
    end
   end)

   local unc = {
    "appendfile", "delfile", "delfolder", "isfile", "isfolder",
    "listfiles", "loadfile", "makefolder", "readfile", "writefile",
    "checkcaller", "checkcclosure", "checkclosure", "checklclosure",
    "clonefunction", "cloneinstance", "clonemanager", "cloneref", "compareinstances",
    "createsecurefunction", "generatebytes", "generatekey", "decompile",
    "disassemble", "getluastate", "getgamestate", "getscriptthread",
    "getcallbackvalue", "getcallbackmember", "getcallingclosure", "getcallingscript",
    "getconstant", "getconstants", "setconstant", "getproto", "getprotos", "setproto",
    "getupvalue", "getupvalues", "setupvalue", "getstack", "setstack",
    "getrawmetatable", "setrawmetatable", "getreg", "getregistry",
    "getgc", "getgenv", "getrenv", "getsenv", "gettenv", "getmenv",
    "getrenvglobal", "getrenvshared",
    "getnilinstances", "getinstances", "getloadedmodules",
    "getnamecallmethod", "setnamecallmethod",
    "getidentity", "setidentity",
    "gethwid", "getexecutorversion", "get_executor_version", "getexecutorname",
    "identifyexecutor", "getfflag", "setfflag",
    "iscclosure", "islclosure", "isourclosure", "isexecutorclosure",
    "is_executor_closure", "is_synapse_function", "isclosure",
    "isreadonly", "make_readonly", "make_writeable",
    "isrenderobj", "isscriptable", "setscriptable",
    "getrenderproperty", "setrenderproperty",
    "getsimulationradius", "setsimulationradius", "getspecialinfo",
    "getfpscap", "setfpscap",
    "getcustomasset", "getcustomassets", "getsynasset",
    "getscriptbytecode", "getscriptclosure", "getscripthash", "getscripts",
    "getrunningscripts", "getfunctionhash", "getfunctionbytecode", "dumpbytecode",
    "getpointerfrominstance", "getscriptfromthread",
    "getthread", "getthreadid", "setthread", "setthreadid",
    "getthreadcontext", "getthreadidentity", "get_thread_identity", "get_thread_context",
    "setthreadcontext", "setthreadidentity", "set_thread_identity", "set_thread_context",
    "getactors", "getallactors", "runonactor",
    "getclipboard", "setclipboard", "toclipboard", "writeclipboard", "setrbxclipboard",
    "newcclosure", "newlclosure", "hookfunction", "hookmetamethod",
    "hooksignal", "hookconnection", "restorefunction", "filtergc",
    "secure_call", "securecall", "runsecurefunction",
    "firesignal", "fireclickdetector", "fireproximityprompt",
    "fireproximityhandler", "firetouchinterest", "firetouchhandler",
    "replicatesignal",
    "cleardrawings", "cleardrawcache",
    "protectgui", "protect_gui", "unprotectgui", "unprotect_gui",
    "gethui", "gethiddenui",
    "gethiddenproperties", "gethiddenproperty",
    "sethiddenproperties", "sethiddenproperty",
    "mouse1click", "mouse1press", "mouse1release", "mouse1down", "mouse1up",
    "mouse2click", "mouse2press", "mouse2release", "mouse2down", "mouse2up",
    "mousemoveabs", "mousemoverel", "mousescroll",
    "queueonteleport", "queue_on_teleport",
    "http_request", "saveinstance", "saveplace",
    "lz4compress", "lz4decompress", "zstdcompress", "zstddecompress",
    "rconsoleclear", "rconsoleclose", "rconsoleerr", "rconsolehide",
    "rconsoleinfo", "rconsoleinput", "rconsolename", "rconsoleprint",
    "rconsolesettitle", "rconsoleshow", "rconsolewarn",
    "base64_decode", "base64_encode", "base64decode", "base64encode",
    "cache.invalidate", "cache.iscached", "cache.replace",
    "crypt.encrypt", "crypt.decrypt", "crypt.hash", "crypt.derive", "crypt.random",
    "crypt.generatekey", "crypt.base64encode", "crypt.base64decode",
    "crypt.base64.encode", "crypt.base64.decode",
    "crypt.custom.encrypt", "crypt.custom.decrypt", "crypt.custom.hash",
    "Drawing.new", "Drawing.Fonts",
    "syn.request", "syn.protect_gui", "syn.unprotect_gui", "syn.is_beta",
    "syn.crypto", "syn.secure_call", "syn.toast_notification", "syn.write_clipboard",
    "syn.queue_on_teleport", "syn.set_thread_identity", "syn.get_thread_identity",
    "fluxus.request", "fluxus.set_clipboard", "fluxus.queue_on_teleport",
    "krnl.request", "krnl.queue_on_teleport", "krnl.get_hidden_gui",
    "raknet.connect", "raknet.send", "raknet.receive",
    "debug.getconstant", "debug.getconstants", "debug.setconstant",
    "debug.getproto", "debug.getprotos", "debug.setproto",
    "debug.getstack", "debug.setstack",
   }

   local function name_in(s, name)
    local init = 1
    while true do
     local a, b = s:find(name, init, true)
     if not a then return false end
     local before = a > 1 and s:sub(a-1, a-1) or ""
     local after = b < #s and s:sub(b+1, b+1) or ""
     local bw = before ~= "" and before:match("[%w_]")
     local aw = after ~= "" and after:match("[%w_]")
     if not bw and not aw then return true end
     init = b + 1
    end
   end

   local function script_strings(s)
    local ok, consts = pcall(getconstsfunc, s)
    if ok and type(consts) == "table" then
     local out, n = {}, 0
     for i = 1, #consts do
      local v = consts[i]
      if type(v) == "string" then n += 1; out[n] = v end
     end
     return out
    end
    return nil
   end

   local function strings_have_unc(strs)
    for k = 1, #strs do
     local s = strs[k]
     for j = 1, #unc do
      if #s >= #unc[j] and name_in(s, unc[j]) then return true end
     end
    end
    return false
   end

   local function strings_have_name(strs, names)
    for k = 1, #strs do
     local s = strs[k]
     for j = 1, #names do
      if s:find(names[j], 1, true) then return true end
     end
    end
    return false
   end

   local flagged, flagnames = {}, {}
   for _, s in ipairs(scripts) do
    local strs = script_strings(s)
    if strs and strings_have_unc(strs) then
     flagged[s] = true
     flagnames[s.Name] = true
    end
   end

   local iter, changed = 0, true
   while changed and iter < 50 do
    changed = false
    iter = iter + 1
    local names = {}
    for n in pairs(flagnames) do
     if n ~= "" then table.insert(names, n) end
    end
    for _, s in ipairs(scripts) do
     if not flagged[s] and (s:IsA("LocalScript") or s:IsA("ModuleScript")) then
      local strs = script_strings(s)
      if strs and strings_have_name(strs, names) then
       flagged[s] = true
       flagnames[s.Name] = true
       changed = true
      end
     end
    end
   end

   local T1 = {
    "exploit", "noclip", "tamper", "aimbot", "autofarm",
    "killaura", "kill aura", "wallhack", "wall hack",
    "triggerbot", "trigger bot", "godmode", "god mode",
    "speedhack", "speed hack", "flyhack", "fly hack",
   }
   local T2 = {
    "cheat", "hack", "violat", "unauthor", "suspicious",
    "malicious", "illegitimate", "illegal",
   }
   local T3 = {
    "detected", "detecting", "detection", "alert", "flag",
    "flagged", "banned", "banning", "reject", "blacklist",
    "watchlist", "blocklist",
   }
   local REPORT_METHODS = {
    "FireServer", "InvokeServer", "FireAllClients",
   }
   local DETECT_PROPS = {
    "WalkSpeed", "HipHeight", "JumpPower",
    "HumanoidStateType", "GetState",
   }

   local function hit_tier(lowered, words)
    local n = 0
    for i = 1, #lowered do
     local s = lowered[i]
     for j = 1, #words do
      if s:find(words[j], 1, true) then n = n + 1; break end
     end
    end
    return n
   end

   local function classify(consts)
    local lowered, ln = {}, 0
    for i = 1, #consts do
     local v = consts[i]
     if type(v) == "string" and #v > 0 then
      ln = ln + 1; lowered[ln] = string.lower(v)
     end
    end

    local t1 = hit_tier(lowered, T1)
    local t2 = hit_tier(lowered, T2)
    local t3 = hit_tier(lowered, T3)

    local distinct = 0
    for i = 1, #lowered do
     local s = lowered[i]
     local hit = false
     for j = 1, #T1 do if s:find(T1[j], 1, true) then hit = true; break end end
     if not hit then for j = 1, #T2 do if s:find(T2[j], 1, true) then hit = true; break end end end
     if not hit then for j = 1, #T3 do if s:find(T3[j], 1, true) then hit = true; break end end end
     if hit then distinct = distinct + 1 end
    end

    local has_fire = false
    for i = 1, #consts do
     local v = consts[i]
     if type(v) == "string" then
      for j = 1, #REPORT_METHODS do
       if v:find(REPORT_METHODS[j], 1, true) then has_fire = true; break end
      end
     end
     if has_fire then break end
    end

    local prop_score = 0
    for i = 1, #consts do
     local v = consts[i]
     if type(v) == "string" then
      for j = 1, #DETECT_PROPS do
       if v == DETECT_PROPS[j] then
        prop_score = prop_score + 1
        if prop_score >= 4 then break end
       end
      end
     end
     if prop_score >= 4 then break end
    end

    local score = t1 * 3 + t2 * 2 + t3 * 1 + prop_score
    if has_fire then score = score + 3 end

    return {
     score = score,
     t1 = t1, t2 = t2, t3 = t3,
     distinct = distinct,
     has_fire = has_fire,
     has_violation = (t1 + t2 + t3) > 0,
    }
   end

   local function is_executor_closure(f)
    local ok, src = pcall(function() return debug.info(f, "s") end)
    if not ok or type(src) ~= "string" then return false end
    if src:find("%[string ") then return true end
    if src == "=[C]" then return true end
    return false
   end

   local function should_hook(cls)
    if not cls.has_violation then return false end
    if cls.score >= 8 then return true end
    if cls.t1 > 0 and cls.has_fire and cls.score >= 6 then return true end
    if cls.distinct >= 3 and cls.has_fire and cls.score >= 5 then return true end
    return false
   end

   local hooked_reporters = {}

   local function neutralize(f)
    if hooked_reporters[f] then return false end
    if is_executor_closure(f) then return false end

    local ok, consts = pcall(getconstsfunc, f)
    if not ok or type(consts) ~= "table" then return false end

    local cls = classify(consts)
    if not should_hook(cls) then return false end

    local hok, hooked = pcall(hookfunc, f, function() return end)
    if not hok then return false end

    hooked_reporters[f] = true
    SpoofAdd(f)
    if hooked and hooked ~= f then
     hooked_reporters[hooked] = true
     SpoofAdd(hooked)
    end
    return true
   end

   local function sweep_reporters()
    local n = 0
    local ok, gc = pcall(getgc, true)
    if not ok or type(gc) ~= "table" then return n end
    for _, f in pairs(gc) do
     if type(f) == "function" and not hooked_reporters[f] then
      if neutralize(f) then n = n + 1 end
     end
    end
    return n
   end

   pcall(sweep_reporters)

   task.spawn(function()
    local rs = GetService("RunService")
    if not rs then return end
    while true do
     task.wait(10)
     pcall(sweep_reporters)
    end
   end)

   if next(flagged) ~= nil then

    local original_idx
    pcall(function()
     original_idx = hookmetamethod(game, "__index", cclosure(function(self, key)
      if key == "Disabled" and not checkcaller()
       and typeof(self) == "Instance" and flagged[self] then
       return false
      end
      return original_idx(self, key)
     end))
    end)

    for s in pairs(flagged) do
     if typeof(s) == "Instance" and s:IsA("LocalScript") then
      pcall(function() s.Disabled = true end)
     end
    end
   end
  end)
 end

 -- Mimic Heartbeat
 if opt.Mimic.Enabled then
  task.spawn(function()
   local rs = clonefunc(GetService("RunService"))
   if not rs then return end
   local clock = os.clock

   local MIN_SAMPLES = math.max(2, opt.Mimic.MinSamples)
   local INTERVAL_VAR_MAX = opt.Mimic.IntervalVariance
   local PAYLOAD_VAR_MIN = opt.Mimic.PayloadVariance
   local TOLERANCE = math.max(1, opt.Mimic.IntervalTolerance)
   local MAX_MOCKS = opt.Mimic.MaxMocks
   local MAX_SAMPLES = 64
   local PRUNE_AFTER = 60
   local MAX_DC_DEPTH = 8
   local MAX_LEAF_DEPTH = 6

   local interval_scratch = table.create(MAX_SAMPLES)
   local tracked = {}

   local function signature(n, ...)
    local parts = table.create(n)
    for i = 1, n do
     local v = select(i, ...)
     local t = typeof(v)
     if t == "table" then
      local ks = {}
      for k in pairs(v) do ks[#ks + 1] = tostring(k) end
      table.sort(ks)
      parts[i] = "t{" .. table.concat(ks, ",") .. "}"
     elseif t == "Instance" then
      parts[i] = "I:" .. v.ClassName
     elseif t == "string" then
      parts[i] = "s"
     elseif t == "number" then
      parts[i] = "n"
     elseif t == "boolean" then
      parts[i] = "b"
     elseif v == nil then
      parts[i] = "nil"
     else
      parts[i] = t
     end
    end
    return table.concat(parts, "|")
   end

   local function deepcopy(v, seen, depth)
    if type(v) ~= "table" then return v end
    depth = depth or 0
    if depth >= MAX_DC_DEPTH then return v end
    seen = seen or {}
    if seen[v] then return seen[v] end
    local c = {}
    seen[v] = c
    for k, val in pairs(v) do
     c[deepcopy(k, seen, depth + 1)] = deepcopy(val, seen, depth + 1)
    end
    local mt = getmetatable(v)
    if type(mt) == "table" then setmetatable(c, mt) end
    return c
   end

   local function encode_path(path)
    local parts = {}
    for i = 1, #path do
     local p = path[i]
     if type(p) == "number" then
      parts[i] = "n" .. p
     else
      parts[i] = "s" .. tostring(p)
     end
    end
    return table.concat(parts, "|")
   end

   local function extract_leaves(packed)
    local leaves = {}
    local function walk(v, path, depth)
     if depth > MAX_LEAF_DEPTH then return end
     local t = type(v)
     if t == "number" or t == "string" or t == "boolean" then
      leaves[#leaves + 1] = { path = path, value = v, kind = t }
     elseif t == "table" then
      for k, sub in pairs(v) do
       local np = table.clone(path)
       np[#np + 1] = k
       walk(sub, np, depth + 1)
      end
     end
    end
    for i = 1, packed.n do
     walk(packed[i], { i }, 0)
    end
    return leaves
   end

   local function get_at_path(root, path)
    local cur = root[path[1]]
    for i = 2, #path do
     if cur == nil then return nil end
     cur = cur[path[i]]
    end
    return cur
   end

   local function set_at_path(root, path, v)
    if #path == 1 then
     root[path[1]] = v
     return
    end
    local cur = root[path[1]]
    if cur == nil then return end
    for i = 2, #path - 1 do
     cur = cur[path[i]]
     if cur == nil then return end
    end
    cur[path[#path]] = v
   end

   local function classify_leaf(points)
    local n = #points
    if n < 2 then return { kind = "opaque" } end

    local v0 = points[1].v

    if type(v0) ~= "number" then
     for i = 2, n do
      if points[i].v ~= v0 then return { kind = "opaque" } end
     end
     return { kind = "const", value = v0 }
    end

    local all_same = true
    for i = 2, n do
     if points[i].v ~= v0 then all_same = false; break end
    end
    if all_same then
     return { kind = "const", value = v0 }
    end

    local rate_sum = 0
    local rate_n = 0
    local rates = {}
    local rate_ok = true
    for i = 2, n do
     local dt = points[i].t - points[i - 1].t
     if dt <= 0 then rate_ok = false; break end
     local r = (points[i].v - points[i - 1].v) / dt
     rates[#rates + 1] = r
     rate_sum = rate_sum + r
     rate_n = rate_n + 1
    end
    if rate_ok and rate_n >= 2 then
     local mean = rate_sum / rate_n
     if math.abs(mean) > 1e-9 then
      local dev = 0
      for i = 1, #rates do
       local d = rates[i] - mean
       dev = dev + d * d
      end
      local std = math.sqrt(dev / #rates)
      if std / math.abs(mean) < 0.05 then
       return { kind = "time", rate = mean }
      end
     end
    end

    local delta_sum = 0
    local deltas = {}
    for i = 2, n do
     local d = points[i].v - points[i - 1].v
     deltas[#deltas + 1] = d
     delta_sum = delta_sum + d
    end
    local mean_d = delta_sum / #deltas
    if math.abs(mean_d) > 1e-9 then
     local dev = 0
     for i = 1, #deltas do
      local d = deltas[i] - mean_d
      dev = dev + d * d
     end
     local std_d = math.sqrt(dev / #deltas)
     if std_d / math.abs(mean_d) < 0.05 then
      return { kind = "beat", delta = mean_d }
     end
    end

    return { kind = "opaque" }
   end

   local function compute_leaf_stats(samples)
    if #samples < 2 then return nil end

    local by_path = {}
    local path_meta = {}
    local leaf_count = nil

    for _, sample in ipairs(samples) do
     local lc = #sample.leaves
     if leaf_count == nil then
      leaf_count = lc
     elseif leaf_count ~= lc then
      return nil
     end
     for _, leaf in ipairs(sample.leaves) do
      local pk = encode_path(leaf.path)
      local arr = by_path[pk]
      if not arr then
       arr = {}
       by_path[pk] = arr
       path_meta[pk] = leaf.path
      end
      arr[#arr + 1] = { t = sample.t, v = leaf.value }
     end
    end

    local stats = {}
    for pk, points in pairs(by_path) do
     if #points < MIN_SAMPLES - 1 then return nil end
     local stat = classify_leaf(points)
     if stat.kind == "opaque" then return nil end
     stat.path = path_meta[pk]
     stats[pk] = stat
    end
    return stats
   end

   local function record(self, method, n, ...)
    local now = clock()
    local entry = tracked[self]
    if not entry then
     entry = {
      method = method,
      samples = {},
      sig_counts = {},
      sig_args = {},
      sig_last_time = {},
      sig_last_mock = {},
      last_real = now,
      next_due = nil,
      mock_total = 0,
      is_heartbeat = false,
      is_mimickable = false,
      expected_interval = 0,
      dominant_sig = nil,
      leaf_stats = {},
      stopped = false,
      version = 0,
      last_eval_version = -1,
     }
     tracked[self] = entry
    end

    entry.last_real = now
    entry.next_due = nil
    entry.stopped = false
    entry.version = entry.version + 1

    local packed = table.pack(...)
    local sig = signature(n, ...)
    local leaves = extract_leaves(packed)

    entry.sig_args[sig] = deepcopy(packed)
    entry.sig_last_time[sig] = now
    entry.sig_last_mock[sig] = entry.mock_total
    entry.sig_counts[sig] = (entry.sig_counts[sig] or 0) + 1

    local s = entry.samples
    s[#s + 1] = { t = now, sig = sig, leaves = leaves }

    while #s > MAX_SAMPLES do
     local old = table.remove(s, 1)
     local c = entry.sig_counts[old.sig]
     if c then
      c = c - 1
      if c <= 0 then
       entry.sig_counts[old.sig] = nil
       entry.sig_args[old.sig] = nil
       entry.sig_last_time[old.sig] = nil
       entry.sig_last_mock[old.sig] = nil
      else
       entry.sig_counts[old.sig] = c
      end
     end
    end
   end

   local function eval(entry)
    local s = entry.samples
    local ni = #s - 1
    if ni < MIN_SAMPLES - 1 then
     entry.is_heartbeat = false
     entry.is_mimickable = false
     return
    end

    local sum = 0
    for i = 1, ni do
     local dt = s[i + 1].t - s[i].t
     interval_scratch[i] = dt
     sum = sum + dt
    end
    local mean = sum / ni
    if mean <= 0 then
     entry.is_heartbeat = false
     entry.is_mimickable = false
     return
    end
    local dev = 0
    for i = 1, ni do
     local d = interval_scratch[i] - mean
     dev = dev + d * d
    end
    local std = math.sqrt(dev / ni)
    if std / mean > INTERVAL_VAR_MAX then
     entry.is_heartbeat = false
     entry.is_mimickable = false
     return
    end

    local total, maxc, maxsig = 0, 0, nil
    for sig, c in pairs(entry.sig_counts) do
     total = total + c
     if c > maxc then maxc, maxsig = c, sig end
    end
    if total == 0 or not maxsig or maxc / total < PAYLOAD_VAR_MIN then
     entry.is_heartbeat = false
     entry.is_mimickable = false
     return
    end

    local dominant_samples = {}
    for _, sample in ipairs(s) do
     if sample.sig == maxsig then
      dominant_samples[#dominant_samples + 1] = sample
     end
    end

    local leaf_stats = compute_leaf_stats(dominant_samples)

    entry.is_heartbeat = true
    entry.expected_interval = mean
    entry.dominant_sig = maxsig

    if leaf_stats then
     entry.is_mimickable = true
     entry.leaf_stats = leaf_stats
    else
     entry.is_mimickable = false
     entry.leaf_stats = {}
    end
   end

   local function is_alive(inst)
    local ok, parent = pcall(function() return inst.Parent end)
    return ok and parent ~= nil
   end

   local function try_mock(inst, entry)
    if entry.stopped then return false end
    if MAX_MOCKS > 0 and entry.mock_total >= MAX_MOCKS then
     entry.stopped = true
     return false
    end
    if not is_alive(inst) then
     entry.stopped = true
     return false
    end

    local sig = entry.dominant_sig
    local anchor = entry.sig_args[sig]
    local ref_time = entry.sig_last_time[sig]
    local ref_mock = entry.sig_last_mock[sig]
    if not anchor or not ref_time then
     entry.stopped = true
     return false
    end

    local now = clock()
    local ok = pcall(function()
     local copied = table.create(anchor.n)
     for i = 1, anchor.n do copied[i] = deepcopy(anchor[i]) end

     for pk, stat in pairs(entry.leaf_stats) do
      if stat.kind ~= "const" then
       local ref_v = get_at_path(anchor, stat.path)
       if type(ref_v) == "number" then
        local new_v
        if stat.kind == "time" then
         new_v = ref_v + stat.rate * (now - ref_time)
        elseif stat.kind == "beat" then
         new_v = ref_v + stat.delta * (entry.mock_total - ref_mock)
        else
         new_v = ref_v
        end
        set_at_path(copied, stat.path, new_v)
       end
      end
     end

     if entry.method == "FireServer" then
      inst:FireServer(table.unpack(copied, 1, anchor.n))
     else
      task.spawn(function()
       if not entry.stopped and is_alive(inst) then
        inst:InvokeServer(table.unpack(copied, 1, anchor.n))
       end
      end)
     end
    end)

    if ok then
     entry.mock_total = entry.mock_total + 1
     return true
    end
    entry.stopped = true
    return false
   end

   __namecall(function(self, m, orig, ...)
    if typeof(self) == "Instance" and (m == "FireServer" or m == "InvokeServer") then
     local ok, cn = pcall(function() return self.ClassName end)
     if ok and (cn == "RemoteEvent" or cn == "RemoteFunction") then
      pcall(record, self, m, select("#", ...), ...)
     end
    end
    return nil
   end)

   local last_prune = clock()
   while true do
    rs.Heartbeat:Wait()
    local now = clock()

    for _, entry in pairs(tracked) do
     if entry.version ~= entry.last_eval_version then
      eval(entry)
      entry.last_eval_version = entry.version
     end
    end

    for inst, entry in pairs(tracked) do
     if entry.is_heartbeat and entry.is_mimickable and not entry.stopped
      and entry.expected_interval > 0 then
      local interval = entry.expected_interval
      local last_real = entry.last_real

      if now - last_real < interval * TOLERANCE then
       entry.next_due = nil
      else
       if not entry.next_due then
        entry.next_due = last_real + interval
       end
       if now >= entry.next_due then
        if try_mock(inst, entry) then
         entry.next_due = now + interval
        else
         entry.next_due = nil
        end
       end
      end
     end
    end

    if now - last_prune > PRUNE_AFTER then
     last_prune = now
     for inst, entry in pairs(tracked) do
      if not is_alive(inst) and (now - entry.last_real) > PRUNE_AFTER then
       tracked[inst] = nil
      end
     end
    end
   end
  end)
 end
end

-- fancy 2nd option after loadstring
--[[
loadstring(game:HttpGet("https://raw.githubusercontent.com/lqdxt/Scripts/main/Lull.lua"))()

local Lull = require("lull")
Lull.Options = {...}
Lull.ProtectGui = MyTextbox
Lull()
]]
task.spawn(function()
 local MINE = setmetatable({}, { __mode = "k" })

 local function collect_matches()
  local out = {}
  local function push(fn) out[#out + 1] = fn end
  push(function() return require end)
  push(function() return rawget(_G, "require") end)
  if type(getgenv) == "function" then
   push(function() return getgenv().require end)
  end
  return out
 end

 local _orig_require = nil
 for _, getter in ipairs(collect_matches()) do
  local ok, r = pcall(getter)
  if ok and type(r) == "function" and not MINE[r] then
   _orig_require = r
   break
  end
 end

 if type(_orig_require) == "function" then
  local Lull_require
  Lull_require = function(target)
   if type(target) == "string" and string.lower(target) == "lull" then
    return Lull
   end
   return _orig_require(target)
  end
  MINE[Lull_require] = true

  local installed = {}
  local function install(env)
   if type(env) ~= "table" or installed[env] then return end
   installed[env] = true
   pcall(function() rawset(env, "require", Lull_require) end)
  end

  pcall(function() install(_G) end)
  if type(getgenv) == "function" then
   pcall(function() install(getgenv()) end)
  end
  if type(getfenv) == "function" then
   for level = 1, 8 do
    local ok, env = pcall(getfenv, level)
    if ok and type(env) == "table" then
     install(env)
    end
   end
  end
  pcall(function() require = Lull_require end)
 end
end)

-- final touch: hide trace
if sethiddenfunc then
 pcall(sethiddenfunc, Lull, true)
end

setmetatable(Lull, {
 __call = function(_, ProtectGui, Options)
  return SpoofBypass(ProtectGui, Options)
 end,
})

return Lull
