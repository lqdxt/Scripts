local SRC = {}

--- spoof cache just in case...
local GetService = function(name: string): any
 if SRC[name] then return SRC[name] end
 local ok, svc = pcall(game.GetService, game, name)
 if ok then
  SRC[name] = svc
  return svc
 end
 return nil
end

--// [EXECUTOR FUNCTIONS] \\--
local cclosure = (type(syn) == "table" and syn.newcclosure) or (type(syn_newcclosure) == "function" and syn_newcclosure) or (type(newcclosure) == "function" and newcclosure) or function(f) return f end
local clonefunc = (type(cloneref) == "function" and cloneref) or (type(clonereference) == "function" and clonereference) or function(i) return i end
local sethiddenfunc = (type(sethiddenstack) == "function" and sethiddenstack) or (type(setstackhidden) == "function" and setstackhidden) or function(...) end
local hookmetafunc = (type(hookmetamethod) == "function" and hookmetamethod) or (type(hook_meta_method) == "function" and hook_meta_method) or nil
local hookfunc = (type(hookfunction) == "function" and hookfunction) or (type(replacefunction) == "function" and replacefunction) or (type(hookfunc) == "function" and hookfunc) or (type(replacefunc) == "function" and replacefunc) or (type(detourfunction) == "function" and detourfunction) or (type(detour_function) == "function" and detour_function) or nil
local decompilefunc = (type(decompile) == "function") and decompile or nil
local genv = (type(getgenv) == "function") and getgenv() or _G
local getconsfunc = (type(getconnections) == "function") and getconnections or nil

-- check
if not hookmetafunc then error("hookmetamethod is required") end
if not hookfunc then error("hookfunction is required") end

local def = {
 adonis = true,
 hide_client_logs = false,
 gc_spoof = true,
 gc_variance = 250,
 memory_spoof = true,
 hide_ratio = 40,
 shuffle_assets = true,
 hide_focus = true,
 anti_gc = true,
 aggressive = false
}

--[[
 protect_target: optional. it protects your gui
 options: tweak it as you'd like
]]
--// [SPOOFER & BYPASSER] \\--
local AnticheatBypass = function(protect_target: Instance, options: {[string]: boolean | number}?): ()
 options = options or {}

 local opt = {}
 for k, default in def do
  local u = options[k]
  if u == nil then
   opt[k] = default
  elseif type(default) == "number" then
   u = tonumber(u)
   opt[k] = (u and u >= 0) and math.floor(u) or default
  else
   opt[k] = u and true or false
  end
 end

 repeat
  task.wait()
 until game:IsLoaded()

 -- Adonis Bypass
 if opt.adonis then
  task.spawn(function()
   local x, y
   for _, v in getgc(true) do
    if type(v) == "table" then
     local a = rawget(v, "Detected")
     local b = rawget(v, "Kill") or rawget(v, "Kick")
     if typeof(a) == "function" and not x then
      x = a
      hookfunc(x, cclosure(function()
       return true
      end))
     end
     if rawget(v, "Variables") and rawget(v, "Process") and typeof(b) == "function" and not y then
      y = b
      hookfunc(y, cclosure(function()
       return
      end))
     end
    end
   end
   local rd = getrenv().debug
   if rd and rd.info then
    local o
    o = hookfunc(rd.info, cclosure(function(...)
     local a = ...
     if x and a == x then
      return coroutine.yield(coroutine.running())
     end
     return o(...)
    end))
   end
  end)
 end

 -- Hide Client Logs
 if opt.hide_client_logs then
  task.spawn(function()
   pcall(function()
    local ls = GetService("LogService")
    if not ls then return end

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
     np = hookfunc(genv.print, cclosure(function(...)
      if checkcaller() then
       local n = select("#", ...)
       for i = 1, n do track(tostring((select(i, ...)))) end
      end
      return np(...)
     end))
    end
    if type(genv.warn) == "function" then
     local nw
     nw = hookfunc(genv.warn, cclosure(function(...)
      if checkcaller() then
       local n = select("#", ...)
       for i = 1, n do track(tostring((select(i, ...)))) end
      end
      return nw(...)
     end))
    end
    if type(genv.error) == "function" then
     local ne
     ne = hookfunc(genv.error, cclosure(function(msg, ...)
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

    local function filter(t)
     if type(t) ~= "table" then return t end
     local out, n = {}, 0
     for i = 1, #t do
      local e = t[i]
      if not (type(e) == "table" and isours(e.message)) then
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
       nh = hookfunc(f, cclosure(function(msg, ...)
        if isours(msg) then return end
        return nh(msg, ...)
       end))
      end
     end
    end)

    local glm
    glm = hookmetafunc(game, "__namecall", cclosure(function(self, ...)
     local m = getnamecallmethod()
     if not checkcaller() then
      if self == ls and (m == "GetLogHistory" or m == "getloghistory") then
       return filter(glm(self, ...))
      end
      if self == msgout then
       if m == "Connect" or m == "connect" or m == "Once" or m == "once" then
        local cb = ...
        if type(cb) == "function" then
         return glm(self, cclosure(function(msg, ...)
          if isours(msg) then return end
          return cb(msg, ...)
         end), select(2, ...))
        end
       elseif m == "Wait" or m == "wait" then
        while true do
         local packed = table.pack(glm(self, ...))
         if not isours(packed[1]) then
          return table.unpack(packed, 1, packed.n)
         end
        end
       end
      end
     end
     return glm(self, ...)
    end))

    if type(ls.GetLogHistory) == "function" then
     local glh
     glh = hookfunc(ls.GetLogHistory, cclosure(function(self, ...)
      if checkcaller() then return glh(self, ...) end
      return filter(glh(self, ...))
     end))
    end
   end)
  end)
 end

 -- GC Spoofer
 if opt.gc_spoof then
  task.spawn(function()
   local rs = clonefunc(GetService("RunService"))
   local rng = Random.new()
   local floor = math.floor
   local hidden_scale = math.clamp((opt.hide_ratio or 40) / 100, 0.1, 1.0)

   local mxm, stable = 0, 0
   while task.wait() do
    local c = gcinfo()
    if c >= mxm then mxm = c; stable = 0
    else stable += 1; if stable >= 10 then break end end
   end
   task.wait(0.5)

   local real_gcinfo = getrenv().gcinfo
   local real_collect = getrenv().collectgarbage

   local wobble_amp = math.max((opt.gc_variance or 250) * 0.3, 4)
   local wobble_phase, wobble = 0, 0

   local frame_counter = 0
   local last_frac_frame = -1
   local cached_frac = rng:NextNumber(0.0001, 0.9999)

   local function current_frac()
    if frame_counter ~= last_frac_frame then
     last_frac_frame = frame_counter
     cached_frac = rng:NextNumber(0.0001, 0.9999)
    end
    return cached_frac
   end

   local o1, o2

   local function spoof_int()
    return floor(o1() * hidden_scale + wobble)
   end

   local last_real = real_gcinfo()
   rs.Stepped:Connect(function()
    frame_counter += 1
    local real_now = o1()
    local delta = real_now - last_real
    last_real = real_now
    wobble_phase += (delta > 0) and 0.12 or 0.06
    if wobble_phase > math.pi * 2 then wobble_phase -= math.pi * 2 end
    local tri = 1 - math.abs((wobble_phase / math.pi) % 2 - 1) * 2
    wobble = tri * wobble_amp
   end)

   o1 = hookfunc(real_gcinfo, cclosure(function(...)
    if not checkcaller() then
     return spoof_int()
    end
    return o1(...)
   end))

   o2 = hookfunc(real_collect, cclosure(function(arg, ...)
    if not checkcaller() and arg == "count" then
     return spoof_int() + current_frac()
    end
    local s, r = pcall(o2, arg, ...)
    return s and r or 0
   end))
  end)
 end

 -- Memory Spoofer
 if opt.memory_spoof then
  task.spawn(function()
   local sts = clonefunc(GetService("Stats"))
   local hidden_scale = math.clamp((opt.hide_ratio or 40) / 100, 0.1, 1.0)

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

   o_total = hookfunc(orig_total, cclosure(function(self, ...)
    if not checkcaller() then
     if not tracking_on() then return 0 end
     return scale_num(o_total(self, ...))
    end
    return o_total(self, ...)
   end))

   o_tag = hookfunc(orig_tag, cclosure(function(self, tag, ...)
    if not checkcaller() then
     if not tracking_on() then return 0 end
     return scale_num(o_tag(self, tag, ...))
    end
    return o_tag(self, tag, ...)
   end))

   o_all = hookfunc(orig_all, cclosure(function(self, ...)
    if not checkcaller() then
     if not tracking_on() then return {} end
     return scale_table(o_all(self, ...))
    end
    return o_all(self, ...)
   end))

   local mbp
   mbp = hookmetafunc(game, "__namecall", cclosure(function(self, ...)
    local m = getnamecallmethod()
    if not checkcaller() and typeof(self) == "Instance" and self.ClassName == "Stats" then
     if m == "GetTotalMemoryUsageMb" or m == "getTotalMemoryUsageMb" then
      if not tracking_on() then return 0 end
      return scale_num(o_total(self, ...))
     elseif m == "GetMemoryUsageMbForTag" or m == "getMemoryUsageMbForTag" then
      if not tracking_on() then return 0 end
      return scale_num(o_tag(self, ...))
     elseif m == "GetMemoryUsageMbAllCategories" or m == "getMemoryUsageMbAllCategories" then
      if not tracking_on() then return {} end
      return scale_table(o_all(self, ...))
     end
    end
    return mbp(self, ...)
   end))
  end)
 end

 -- Shuffle Assets
 if opt.shuffle_assets then
  task.spawn(function()
   local cnt = clonefunc(GetService("ContentProvider"))
   local cg = clonefunc(GetService("CoreGui"))
   local cgt = {}
   task.spawn(function()
    cnt:PreloadAsync({cg}, function(id)
     if not id:find("rbxassetid://") then table.insert(cgt, id) end
    end)
   end)

   local cloned = clonefunc(game)
   local gt = {}
   for _, v in cloned:GetDescendants() do
    if v:IsA("ImageLabel") and not (v.Image:find("rbxassetid://") and v:IsDescendantOf(cg)) then
     table.insert(gt, v.Image)
    end
   end

   local rng = Random.new()
   local function shuffle(t)
    for i = #t, 2, -1 do
     local j = rng:NextInteger(1, i)
     t[i], t[j] = t[j], t[i]
    end
    return t
   end

   local cpb
   cpb = hookmetafunc(game, "__namecall", cclosure(function(self, n, ...)
    local m = getnamecallmethod()
    if not checkcaller() and (m == "preloadAsync" or m == "PreloadAsync")
     and self.ClassName == "ContentProvider" and n then
     if table.find(n, cg) then
      return cpb(self, shuffle(cgt), ...)
     end
     if table.find(n, cloned) then
      return cpb(self, shuffle(gt), ...)
     end
    end
    return cpb(self, n, ...)
   end))

   local plb
   plb = hookfunc(cnt.PreloadAsync, cclosure(function(a, b, c)
    if not checkcaller() and typeof(a) == "Instance"
     and typeof(b) == "table" then
     if table.find(b, cg) then
      return plb(a, shuffle(cgt), c)
     end
     if table.find(b, cloned) then
      return plb(a, shuffle(gt), c)
     end
    end
    return plb(a, b, c)
   end))
  end)
 end

 -- Hide Focused TextBox
 if opt.hide_focus then
  task.spawn(function()
   local idf = clonefunc(game).IsDescendantOf
   local tbb
   tbb = hookmetafunc(game, "__namecall", cclosure(function(self, ...)
    local m = getnamecallmethod()
    if not checkcaller() and typeof(self) == "Instance"
     and m == "GetFocusedTextBox" and self.ClassName == "UserInputService" then
     local tb = tbb(self, ...)
     if tb and typeof(tb) == "Instance" then
      if not protect_target then return tbb(self, ...) end
      local ok, e = pcall(idf, tb, protect_target)
      if not ok and (type(e) == "string" and e:find("current identity", 1, true) or tostring(e):find("current identity", 1, true)) then
       return nil
      end
     end
    end
    return tbb(self, ...)
   end))
  end)
 end

 -- Anti GC Detection
 if opt.anti_gc then
  task.spawn(function()
   local refs, times, count = setmetatable({}, {__mode = "v"}), {}, 0
   local sod
   sod = hookfunc(getrenv().newproxy, cclosure(function(...)
    local px = sod(...)
    count += 1
    refs[count], times[count] = px, tick()
    return px
   end))
   clonefunc(GetService("RunService")).Stepped:Connect(function()
    local now = tick()
    for i = count, 1, -1 do
     if refs[i] == nil or (now - (times[i] or 0)) > 60 then
      refs[i], times[i] = nil, nil
     end
    end
    while count > 0 and refs[count] == nil do count -= 1 end
   end)
  end)
 end

-- Aggressive Detection || very heavy tho
 if opt.aggressive then
  task.spawn(function()
   if not decompilefunc then error("decompiler is needed") end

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
    "appendfile", "base64", "base64_decode", "base64_encode", "base64decode", "base64encode",
    "cacheinvalidate", "cachereplace", "checkcaller", "checkcclosure",
    "checkclosure", "checklclosure", "cleardrawings", "cleardrawcache", "clonefunction",
    "cloneinstance", "clonemanager", "cloneref", "compareinstances", "createsecurefunction",
    "crypt", "generatebytes", "generatekey", "decompile",
    "delfile", "delfolder", "disassemble", "Drawing", "filtergc", "fireclickdetector",
    "fireproximityprompt", "fireproximityhandler", "firesignal", "firetouchinterest",
    "firetouchhandler", "getactor", "getactors", "getluastate", "getgamestate",
    "getallactors", "getscriptthread", "getcallbackvalue", "getcallbackmember",
    "getcallingclosure", "getcallingscript", "getclipboard", "getconnections",
    "getconstant", "getconstants", "getcustomasset", "getcustomassets", "getfpscap",
    "getgc", "getgenv", "gethiddenproperties", "gethiddenproperty", "gethui", "gethiddenui",
    "gethwid", "getidentity", "getinstances", "getloadedmodules", "getmenv", "getnamecallmethod",
    "getnilinstances", "getproto", "getprotos", "getrawmetatable", "getreg", "getregistry",
    "getrenderproperty", "getrenv", "getrenvglobal", "getrenvshared", "getrunningscripts",
    "getscriptbytecode", "getscriptclosure", "getscripthash", "getscripts", "getsenv",
    "getsimulationradius", "getspecialinfo", "getstack", "getsynasset", "gettenv",
    "getthreadcontext", "getthreadidentity", "get_thread_identity", "get_thread_context",
    "getupvalue", "getupvalues", "hookfunction", "hookmetamethod", "hooksignal", "hookconnection",
    "http_request", "identifyexecutor", "iscclosure", "isexecutorclosure",
    "is_executor_closure", "is_synapse_function", "isfile", "isfolder", "isgameactive",
    "islclosure", "isourclosure", "isrbxactive", "isreadonly", "isrenderobj", "isscriptable",
    "iswindowactive", "isclosure", "isnetworkowner", "keyclick", "keypress", "keyrelease",
    "listfiles", "loadfile", "lz4", "lz4compress", "lz4decompress",
    "makefolder", "make_readonly", "make_writeable",
    "mouse1click", "mouse1press", "mouse1release", "mouse1down", "mouse1up", "mouse2click",
    "mouse2press", "mouse2release", "mouse2down", "mouse2up", "mousemoveabs", "mousemoverel",
    "mousescroll", "newcclosure", "newlclosure", "protectgui", "protect_gui", "unprotectgui",
    "unprotect_gui", "queueonteleport", "queue_on_teleport", "rconsoleclear", "rconsoleclose",
    "rconsoleerr", "rconsolehide", "rconsoleinfo", "rconsoleinput", "rconsolename",
    "rconsoleprint", "rconsolesettitle", "rconsoleshow", "rconsolewarn", "readfile",
    "replicatesignal", "restorefunction", "runonactor", "runsecurefunction",
    "secure_call", "securecall", "saveinstance", "saveplace", "setclipboard", "setconstant",
    "setfpscap", "setgenv", "sethiddenproperties", "sethiddenproperty", "setidentity",
    "set_thread_identity", "set_thread_context", "setnamecallmethod", "setproto",
    "setrawmetatable", "setreadonly", "setrenderproperty", "setscriptable",
    "setsimulationradius", "setstack", "setthreadcontext", "setthreadidentity",
    "setupvalue", "toclipboard", "writeclipboard", "writefile",
    "getexecutorversion", "get_executor_version", "dumpstring", "getexecutorname",
    "setrbxclipboard", "iskeydown", "iskeypressed", "isleftmousedown", "isrightmousedown",
    "getfflag", "setfflag", "getthread", "getthreadid", "setthread", "setthreadid",
    "getpointerfrominstance", "getscriptfromthread", "VirtualUser", "VirtualInputManager",
    "consoleprint", "consoleclear", "consolesettitle", "consolecreate", "consoledestroy",
    "printconsole", "HttpGet", "HttpPost", "httpget", "httppost", "DeltaConnection",
    "ActorProxy", "ProtoProxy", "Regex", "LuaStateProxy",
    "getfunctionhash", "getfunctionbytecode", "dumpbytecode", "zstdcompress", "zstddecompress",
    "debug.getconstant", "debug.getconstants", "debug.getproto", "debug.getprotos",
    "debug.getstack", "debug.getupvalue", "debug.getupvalues", "debug.setconstant",
    "debug.setstack", "debug.setupvalue", "debug.getinfo", "debug.getmetatable",
    "debug.setmetatable", "debug.getfenv", "debug.setfenv", "debug.getregistry",
    "debug.profilebegin", "debug.profileend", "debug.validlevel", "debug.traceback",
    "cache.invalidate", "cache.iscached", "cache.replace",
    "crypt.encrypt", "crypt.decrypt", "crypt.hash", "crypt.derive", "crypt.random",
    "crypt.generatekey", "crypt.base64encode", "crypt.base64decode", "crypt.base64.encode",
    "crypt.base64.decode", "crypt.custom.encrypt", "crypt.custom.decrypt", "crypt.custom.hash",
    "Drawing.new", "Drawing.Fonts", "WebSocket.connect", "websocket.connect",
    "bit.bnot", "bit.band", "bit.bor", "bit.bxor", "bit.lshift", "bit.rshift", "bit.arshift",
    "bit.rol", "bit.ror", "bit.bswap", "bit.tohex", "bit.tobit", "bit32.countlz",
    "bit32.countrz", "bit32.extract", "bit32.replace", "bit32.byteswap",
    "syn", "syn.request", "syn.protect_gui", "syn.unprotect_gui", "syn.is_beta",
    "syn.crypto", "syn.secure_call", "syn.toast_notification", "syn.write_clipboard",
    "syn.queue_on_teleport", "syn.set_thread_identity", "syn.get_thread_identity",
    "fluxus", "fluxus.request", "fluxus.set_clipboard", "fluxus.queue_on_teleport",
    "krnl", "krnl.request", "krnl.queue_on_teleport", "krnl.get_hidden_gui",
    "raknet", "raknet.connect", "raknet.send", "raknet.receive",
   }

   local function extract_strings(src)
    local out = {}
    local i, n = 1, #src
    while i <= n do
     local c = src:sub(i, i)
     if c == "[" then
      local eq = src:match("^%[(=*)%[", i)
      if eq then
       local start = i + #eq + 2
       local close = "]" .. eq .. "]"
       local e = src:find(close, start, true)
       if e then
        out[#out+1] = src:sub(start, e - 1)
        i = e + #close
       else
        i = n + 1
       end
      else
       i = i + 1
      end
     elseif c == '"' or c == "'" then
      local q = c
      local j = i + 1
      local buf, bn = {}, 0
      while j <= n do
       local ch = src:sub(j, j)
       if ch == "\\" then
        local nx = src:sub(j+1, j+1)
        if nx == "z" then
         j = j + 2
         while j <= n and src:sub(j, j):match("%s") do j = j + 1 end
        elseif nx == "x" then
         local h = src:sub(j+2, j+3)
         local b = tonumber(h, 16)
         if b then bn = bn + 1; buf[bn] = string.char(b) end
         j = j + 4
        elseif nx:match("%d") then
         local num = src:sub(j+1):match("^(%d%d?%d?)")
         local b = num and tonumber(num)
         if b and b <= 255 then bn = bn + 1; buf[bn] = string.char(b) end
         j = j + 1 + #num
        elseif nx == "u" then
         local hx = src:match("^{(%x+)}", j + 2)
         if hx then
          local cp = tonumber(hx, 16)
          if cp and utf8 and utf8.char then
           local ok, s = pcall(utf8.char, cp)
           if ok then bn = bn + 1; buf[bn] = s end
          end
          local e = src:find("}", j + 2, true)
          j = e and (e + 1) or (j + 2)
         else
          j = j + 2
         end
        else
         local esc = ({n="\n",t="\t",r="\r",a="\a",b="\b",f="\f",v="\v",["\\"]="\\",['"']='"',["'"]="'"})[nx]
         bn = bn + 1
         buf[bn] = esc or nx
         j = j + 2
        end
       elseif ch == q then
        j = j + 1
        break
       elseif ch == "\n" then
        break
       else
        bn = bn + 1
        buf[bn] = ch
        j = j + 1
       end
      end
      out[#out+1] = table.concat(buf, "", 1, bn)
      i = j
     else
      i = i + 1
     end
    end
    return out
   end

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

   local function hasunc(src: string): boolean
    local strs = extract_strings(src)
    for k = 1, #strs do
     local s = strs[k]
     for j = 1, #unc do
      if #s >= #unc[j] and name_in(s, unc[j]) then return true end
     end
    end
    return false
   end

   local flagged, flagnames = {}, {}

   for _, s in ipairs(scripts) do
    local ok, src = pcall(decompilefunc, s)
    if ok and type(src) == "string" and hasunc(src) then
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
      local ok, src = pcall(decompilefunc, s)
      if ok and type(src) == "string" then
       for _, name in ipairs(names) do
        if src:find(name, 1, true) then
         flagged[s] = true
         flagnames[s.Name] = true
         changed = true
         break
        end
       end
      end
     end
    end
   end

   for s in pairs(flagged) do
    if s:IsA("LocalScript") then
     pcall(function() s.Disabled = true end)
    end
   end
  end)
 end
end

if sethiddenfunc then pcall(sethiddenfunc, AnticheatBypass, true) end
return AnticheatBypass
