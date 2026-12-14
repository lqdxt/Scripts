-- existing scripts use this as a loadstring already, new one renamed, return original
local g = (type(getgenv) == "function" and getgenv()) or (type(getfenv) == "function" and getfenv()) or _G
if type(g.Facade) == "function" then return g.Facade end
return loadstring(game:HttpGet("https://raw.githubusercontent.com/lqdxt/Scripts/main/Facade.lua"))()
