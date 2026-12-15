-- existing scripts use this as a loadstring already, new one renamed, return original
local g = (type(getgenv) == "function" and getgenv()) or (type(getfenv) == "function" and getfenv()) or _G
if type(g.Lull) == "function" then return g.Lull end
return loadstring(game:HttpGet("https://raw.githubusercontent.com/lqdxt/Scripts/main/Lull.lua"))()
