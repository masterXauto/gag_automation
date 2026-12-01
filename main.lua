--[[
    ============================================================
    masterHub  |  main.lua  (loader + daftar sidebar terpusat)
    ============================================================
    Ini satu-satunya file yang dijalankan. Tugasnya:
      1. Memuat MasterHubUI.lua dari GitHub
      2. Membuat grup dan 15 tab sidebar (semua tab kosong)
      3. Memuat file per tab (tabs/<nama>.lua) kalau file-nya ada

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
