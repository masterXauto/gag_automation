--[[
    ============================================================
    masterHub  |  main.lua  (loader + daftar sidebar terpusat)
    ============================================================
    Ini satu-satunya file yang dijalankan. Tugasnya:
      1. Memuat MasterHubUI.lua dari GitHub
      2. Membuat grup dan 15 tab sidebar (semua tab kosong)
      3. Memuat file per tab (tabs/<nama>.lua) kalau file-nya ada
      4. Fitur bawaan: WalkSpeed & Infinite Jump (tab System & Utility)

    FILE PER TAB (opsional), contoh tabs/garden.lua:
        local hub, tab = ...
        local sec = tab:AddSection("Auto Garden", "Loops", true)
        sec:AddToggle("Auto Collect", false, function(v) print(v) end)

    Nama file = nama tab huruf kecil, spasi dan simbol jadi "_":
        Dashboard -> tabs/dashboard.lua
        Shop & Sell -> tabs/shop_sell.lua
        System & Utility -> tabs/system_utility.lua

    Tab yang file-nya belum ada tetap tampil kosong.
]]

------------------------------------------------------------------
-- PENGATURAN
------------------------------------------------------------------
local BASE = "https://raw.githubusercontent.com/masterXauto/gag_automation/refs/heads/main/"
local LOAD_TAB_FILES = true -- ubah ke false kalau belum mau mencari file tabs/

-- Daftar sidebar. Urutan dan pengelompokan cukup diubah di sini.
local SIDEBAR = {
    {Group = "Main",       Tabs = {"Dashboard", "Event"}},
    {Group = "Garden",     Tabs = {"Garden", "Ascension"}},
    {Group = "Pets",       Tabs = {"Auto Hatch", "Pet Utilities", "Auto Elephant", "Auto Leveling", "Mutation Machine"}},
    {Group = "Automation", Tabs = {"Auto Ember", "Auto Boost", "Auto Crafting"}},
    {Group = "System",     Tabs = {"Inventory", "Shop & Sell", "System & Utility"}},
}

------------------------------------------------------------------
-- HELPER
------------------------------------------------------------------
local function Fetch(path)
    local ok, res = pcall(function() return game:HttpGet(BASE .. path) end)
    if ok and type(res) == "string" and res ~= "" and not string.match(res, "^404") then
        return res
    end
    return nil
end

local function Slug(name)
    local s = string.lower(name)
    s = string.gsub(s, "[^%w]+", "_")
    s = string.gsub(s, "^_+", "")
    s = string.gsub(s, "_+$", "")
    return s
end

------------------------------------------------------------------
-- 1) MUAT UI
------------------------------------------------------------------
local env = (getgenv and getgenv()) or _G

local uiSource = Fetch("MasterHubUI.lua")
if not uiSource then
    warn("[masterHub] gagal mengunduh MasterHubUI.lua")
    return
end

local uiFunc, compileErr = loadstring(uiSource)
if not uiFunc then
    warn("[masterHub] MasterHubUI.lua error: " .. tostring(compileErr))
    return
end

local okUI, hub = pcall(uiFunc)
if not okUI then
    warn("[masterHub] gagal menjalankan UI: " .. tostring(hub))
    return
end
hub = hub or env.masterHub

if not hub or not hub:WaitReady(10) then
    warn("[masterHub] UI tidak siap")
    return
end

local Window = hub.Window

------------------------------------------------------------------
-- 2) BUAT GRUP DAN TAB (semua kosong)
------------------------------------------------------------------
local tabs = {}
for _, group in ipairs(SIDEBAR) do
    Window:AddGroup(group.Group)
    for _, name in ipairs(group.Tabs) do
        tabs[name] = Window:AddTab(name)
    end
end

------------------------------------------------------------------
-- 2b) FITUR BAWAAN: WALKSPEED & INFINITE JUMP (tab System & Utility)
------------------------------------------------------------------
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local LocalPlayer = Players.LocalPlayer

local MIN_SPEED, MAX_SPEED, SPEED_STEP = 16, 200, 10
local speedValue = 32      -- nilai awal saat WalkSpeed dinyalakan
local speedEnabled = false
local originalSpeed = 16   -- kecepatan asli karakter, dipulihkan saat dimatikan
local jumpEnabled = false
local speedConn, charConn, jumpConn

local function GetHumanoid()
    local char = LocalPlayer.Character
    return char and char:FindFirstChildOfClass("Humanoid")
end

-- pasang kecepatan baru; simpan kecepatan asli kalau belum diubah script ini
local function ApplyToHumanoid(hum)
    if hum.WalkSpeed ~= speedValue then originalSpeed = hum.WalkSpeed end
    hum.WalkSpeed = speedValue
end

-- jaga WalkSpeed tetap sesuai nilai (game kadang mengembalikannya)
local function BindHumanoid(hum)
    if speedConn then speedConn:Disconnect() end
    if speedEnabled then ApplyToHumanoid(hum) end
    speedConn = hum:GetPropertyChangedSignal("WalkSpeed"):Connect(function()
        if speedEnabled and hum.WalkSpeed ~= speedValue then
            hum.WalkSpeed = speedValue
        end
    end)
end

-- pasang ulang otomatis setiap karakter respawn
local function OnCharacter(char)
    local hum = char:WaitForChild("Humanoid", 10)
    if hum then BindHumanoid(hum) end
end
if LocalPlayer.Character then task.spawn(OnCharacter, LocalPlayer.Character) end
charConn = LocalPlayer.CharacterAdded:Connect(function(char)
    task.spawn(OnCharacter, char)
end)

-- Infinite Jump: JumpRequest aktif untuk spasi (PC) dan tombol lompat (HP)
jumpConn = UIS.JumpRequest:Connect(function()
    if not jumpEnabled then return end
    local hum = GetHumanoid()
    if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
end)

-- UI di tab System & Utility
local movement = tabs["System & Utility"]:AddSection("Movement", "WalkSpeed & Infinite Jump", true)

local speedLabel = movement:AddLabel("")
local function UpdateSpeedLabel()
    speedLabel:Set("Kecepatan: " .. speedValue .. " (default 16)")
end
UpdateSpeedLabel()

local function SetSpeed(v)
    speedValue = math.clamp(v, MIN_SPEED, MAX_SPEED)
    UpdateSpeedLabel()
    if speedEnabled then
        local hum = GetHumanoid()
        if hum then hum.WalkSpeed = speedValue end
    end
end

movement:AddToggle("WalkSpeed", false, function(on)
    speedEnabled = on
    local hum = GetHumanoid()
    if not hum then return end
    if on then
        BindHumanoid(hum) -- sekaligus memasang kecepatan
    else
        hum.WalkSpeed = originalSpeed
    end
end)

movement:AddButtonRow({
    {Text = "-" .. SPEED_STEP, Callback = function() SetSpeed(speedValue - SPEED_STEP) end},
    {Text = "Reset",           Callback = function() SetSpeed(MIN_SPEED) end},
    {Text = "+" .. SPEED_STEP, Callback = function() SetSpeed(speedValue + SPEED_STEP) end},
})

movement:AddToggle("Infinite Jump", false, function(on)
    jumpEnabled = on
end)

-- saat UI ditutup: matikan fitur, pulihkan kecepatan, putus koneksi
local baseDestroy = Window.Destroy
function Window:Destroy()
    if speedEnabled then
        local hum = GetHumanoid()
        if hum then pcall(function() hum.WalkSpeed = originalSpeed end) end
    end
    speedEnabled, jumpEnabled = false, false
    if speedConn then speedConn:Disconnect() end
    if charConn then charConn:Disconnect() end
    if jumpConn then jumpConn:Disconnect() end
    baseDestroy(self)
end

------------------------------------------------------------------
-- 3) MUAT FILE PER TAB (jika ada)
------------------------------------------------------------------
if LOAD_TAB_FILES then
    for _, group in ipairs(SIDEBAR) do
        for _, name in ipairs(group.Tabs) do
            task.spawn(function()
                local src = Fetch("tabs/" .. Slug(name) .. ".lua")
                if not src then return end -- file belum ada, tab tetap kosong

                local func, err = loadstring(src)
                if not func then
                    warn("[masterHub] tab " .. name .. " error: " .. tostring(err))
                    Window:Notify("Error memuat tab " .. name)
                    return
                end

                local okRun, runErr = pcall(func, hub, tabs[name])
                if not okRun then
                    warn("[masterHub] tab " .. name .. " gagal: " .. tostring(runErr))
                    Window:Notify("Error di tab " .. name)
                end
            end)
        end
    end
end

return hub
