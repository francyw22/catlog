-- Reconstrucción legible del programa del adjunto MoonVeil 2.0.21.
-- Nombres locales reconstruidos; no es una copia literal del texto original.
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local LocalPlayer = Players.LocalPlayer

pcall(function()
    for _, child in pairs(CoreGui:GetChildren()) do
        if child:IsA("ScreenGui") then
            child:Destroy()
        end
    end
end)

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AntiExit"
screenGui.Parent = CoreGui
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.ResetOnSpawn = false
screenGui.DisplayOrder = 999

local frame = Instance.new("Frame", screenGui)
frame.Size = UDim2.new(1, 0, 1, 0)
frame.BackgroundTransparency = 1
frame.ZIndex = 999

UserInputService.InputBegan:Connect(function(input, gameProcessed)
    if input.KeyCode == Enum.KeyCode.Escape then
        return
    end
end)

pcall(function()
    LocalPlayer.Kick = function()
        print("[AntiExit] Kick bloqueado")
    end
end)

pcall(function()
    game:GetService("TeleportService"):SetTeleportGuiEnabled(false)
end)

RunService.Heartbeat:Connect(function()
    if not screenGui.Parent then
        screenGui.Parent = CoreGui
    end
    if not screenGui.Enabled then
        screenGui.Enabled = true
    end
end)
