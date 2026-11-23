-- demo obfuscated input: IronBuddy-style loader a client would paste
-- (loadstring+HttpGet shape, char-code indirection, escaped strings,
-- remote + JSON + getgenv usage)
local v0 = {12, 34, 56}
local url = "\75\101\115\116\114\101\108\46\108\111\108\47\97\112\105"
local chunk = string.char(108, 111, 97, 100, 115, 116, 114, 105, 110, 103)
local msg = "\72\101\108\108\111\32\102\114\111\109\32\108\111\97\100\101\114"
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remote = ReplicatedStorage:WaitForChild("BuddyEvent", 5)
local http = game:GetService("HttpService")
local payload = http:JSONEncode({user = Players.LocalPlayer.Name, v = v0[1]})
if remote then
    remote:FireServer(payload)
end
local target = chunk .. "(" .. "(game:HttpGet(\"https://" .. url .. "\"))()" .. ")"
print("[loader]", msg, target)
warn("[loader] contact " .. url)
getgenv().__loader_active = true
local ok, err = pcall(function()
    return target ~= nil
end)
print("loader state", ok, err, getgenv().__loader_active)
