--[[
    masterHub | tabs/dashboard.lua
    Basic Live Status untuk Dashboard.
    Dipanggil oleh main.lua dengan: func(hub, tabs["Dashboard"])
]]

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer

local REFRESH_INTERVAL = 1
local startedAt = os.clock()

local section = tab:AddSection("Live Status", "Informasi sesi dan server", true)

local scriptStatusLabel = section:AddLabel("Script Status: Checking...")
local playerLabel = section:AddLabel("Player: -")
local jobIdLabel = section:AddLabel("Server Job ID: -")
local playersLabel = section:AddLabel("Server Players: -")
local uptimeLabel = section:AddLabel("Session Uptime: 00:00:00")
local updateLabel = section:AddLabel("Last Update: -")

local function FormatUptime(seconds)
    seconds = math.max(0, math.floor(seconds))
    local hours = math.floor(seconds / 3600)
    local minutes = math.floor((seconds % 3600) / 60)
    local secs = seconds % 60
    return string.format("%02d:%02d:%02d", hours, minutes, secs)
end

local function SafeSet(label, value)
    pcall(function()
        label:Set(value)
    end)
end

local function UpdateStatus()
    local currentPlayers = #Players:GetPlayers()
    local maxPlayers = Players.MaxPlayers

    SafeSet(scriptStatusLabel, "Script Status: Online")
    SafeSet(playerLabel, "Player: " .. (LocalPlayer and LocalPlayer.Name or "Unknown"))
    SafeSet(jobIdLabel, "Server Job ID: " .. (game.JobId ~= "" and game.JobId or "Unavailable"))
    SafeSet(playersLabel, string.format("Server Players: %d / %s", currentPlayers, tostring(maxPlayers)))
    SafeSet(uptimeLabel, "Session Uptime: " .. FormatUptime(os.clock() - startedAt))
    SafeSet(updateLabel, "Last Update: " .. os.date("%H:%M:%S"))
end

-- Tampilkan data awal sebelum loop refresh dimulai.
UpdateStatus()

-- Berhenti otomatis ketika GUI masterHub sudah dihancurkan.
local gui = hub and hub.Window and hub.Window.Gui
if gui then
    task.spawn(function()
        while gui.Parent do
            task.wait(REFRESH_INTERVAL)
            if not gui.Parent then
                break
            end

            local ok, err = pcall(UpdateStatus)
            if not ok then
                warn("[masterHub] Dashboard Live Status error: " .. tostring(err))
            end
        end
    end)
end
