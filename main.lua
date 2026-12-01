--[[
    ============================================================
    masterHub  |  main.lua  (loader + daftar sidebar terpusat)
    ============================================================
    Ini satu-satunya file yang dijalankan. Tugasnya:
      1. Memuat MasterHubUI.lua dari GitHub
      2. Membuat grup dan 15 tab sidebar (semua tab kosong)
      3. Memuat file per tab (tabs/<nama>.lua) kalau file-nya ada
      4. Fitur bawaan: WalkSpeed & Infinite Jump (tab System & Utility)
      5. Scanner data (tab Garden) untuk persiapan fitur ESP
      6. ESP Eggs / Fruits / Pets (tab Garden)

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
-- 2d) ESP: EGGS, FRUITS, PETS (tab Garden)
--     Label BillboardGui dipakai ulang (pool), diperbarui tiap 0,5 detik,
--     dibatasi 25 objek terdekat per kategori agar ringan di HP.
------------------------------------------------------------------
local ESP_LIMIT = 25
local ESP_DIST_MIN, ESP_DIST_MAX, ESP_DIST_STEP = 25, 500, 25
local EGG_COLOR   = Color3.fromRGB(250, 204, 21)
local RIPE_COLOR  = Color3.fromRGB(74, 222, 128)
local GREEN_UNRIPE = Color3.fromRGB(148, 163, 184)
local PET_COLOR   = Color3.fromRGB(56, 189, 248)

local esp = {eggs = false, fruits = false, pets = false, mine = true, ripeOnly = false, dist = 120}
local espRunning = false

-- folder penampung label (di tempat yang sama dengan GUI)
local espParent = Window.Gui.Parent
local oldEsp = espParent:FindFirstChild("masterHubESP")
if oldEsp then oldEsp:Destroy() end
local espFolder = Instance.new("Folder")
espFolder.Name = "masterHubESP"
espFolder.Parent = espParent

local pool = {}
local anchorCache = setmetatable({}, {__mode = "k"})

local function NewLabel()
    local gui = Instance.new("BillboardGui")
    gui.Size = UDim2.new(0, 150, 0, 34)
    gui.StudsOffset = Vector3.new(0, 2.5, 0)
    gui.AlwaysOnTop = true
    gui.Enabled = false
    local text = Instance.new("TextLabel")
    text.Size = UDim2.new(1, 0, 1, 0)
    text.BackgroundTransparency = 1
    text.Font = Enum.Font.GothamBold
    text.TextSize = 12
    text.TextWrapped = true
    text.TextStrokeTransparency = 0.4
    text.TextColor3 = Color3.new(1, 1, 1)
    text.Parent = gui
    gui.Parent = espFolder
    return {gui = gui, text = text}
end

local function AnchorPart(inst)
    local a = anchorCache[inst]
    if a and a.Parent then return a end
    a = nil
    if inst:IsA("BasePart") then
        a = inst
    elseif inst:IsA("Model") then
        a = inst.PrimaryPart or inst:FindFirstChildWhichIsA("BasePart", true)
    end
    anchorCache[inst] = a
    return a
end

local function PosOf(inst)
    if inst:IsA("BasePart") then return inst.Position end
    if inst:IsA("Model") then return inst:GetPivot().Position end
    return nil
end

local function FormatTime(sec)
    sec = math.max(0, math.floor(sec))
    if sec >= 3600 then return string.format("%dj %dm", sec // 3600, (sec % 3600) // 60) end
    if sec >= 60 then return string.format("%dm %ds", sec // 60, sec % 60) end
    return sec .. "s"
end

local function Assign(i, entry)
    local lab = pool[i]
    if not lab then
        lab = NewLabel()
        pool[i] = lab
    end
    local anchor = AnchorPart(entry.inst)
    if not anchor then
        lab.gui.Enabled = false
        return
    end
    if lab.gui.Adornee ~= anchor then lab.gui.Adornee = anchor end
    lab.text.Text = entry.text
    lab.text.TextColor3 = entry.color
    lab.gui.Enabled = true
end

local function HideFrom(startIndex)
    for j = startIndex, #pool do pool[j].gui.Enabled = false end
end

-- farm milik pemain: slot yang punya objek ber-OWNER pemain, cadangan slot terdekat
local ownFarm, ownByOwner, ownCheckedAt = nil, false, 0
local function EspSlotPos(slot)
    local sp = slot:FindFirstChild("Spawn_Point")
    if sp and sp:IsA("BasePart") then return sp.Position end
    local ok, cf = pcall(function() return slot:GetPivot() end)
    if ok then return cf.Position end
    return nil
end

local function GetOwnFarm(origin, slots)
    local t = os.clock()
    if ownFarm and ownFarm.Parent and (ownByOwner or t - ownCheckedAt < 5) then
        return ownFarm
    end
    ownCheckedAt = t
    ownFarm, ownByOwner = nil, false
    for _, slot in ipairs(slots) do
        local imp = slot:FindFirstChild("Important")
        local obj = imp and imp:FindFirstChild("Objects_Physical")
        if obj then
            for _, o in ipairs(obj:GetChildren()) do
                if o:GetAttribute("OWNER") == LocalPlayer.Name then
                    ownFarm, ownByOwner = slot, true
                    return ownFarm
                end
            end
        end
    end
    local best = math.huge
    for _, slot in ipairs(slots) do
        local pos = EspSlotPos(slot)
        if pos then
            local d = (pos - origin).Magnitude
            if d < best then best, ownFarm = d, slot end
        end
    end
    return ownFarm
end

local function Tick()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then HideFrom(1) return end
    local origin = root.Position
    local maxD = esp.dist
    local now = workspace:GetServerTimeNow()
    local farmRoot = workspace:FindFirstChild("Farm")
    local slots = farmRoot and farmRoot:GetChildren() or {}
    local list = {}
    local byDist = function(a, b) return a.d < b.d end

    -- telur
    if esp.eggs then
        local found = {}
        for _, slot in ipairs(slots) do
            local imp = slot:FindFirstChild("Important")
            local obj = imp and imp:FindFirstChild("Objects_Physical")
            if obj then
                for _, c in ipairs(obj:GetChildren()) do
                    if c:GetAttribute("EggName") ~= nil
                        and (not esp.mine or c:GetAttribute("OWNER") == LocalPlayer.Name) then
                        local pos = PosOf(c)
                        if pos then
                            local d = (pos - origin).Magnitude
                            if d <= maxD then found[#found + 1] = {inst = c, d = d} end
                        end
                    end
                end
            end
        end
        table.sort(found, byDist)
        for i = 1, math.min(#found, ESP_LIMIT) do
            local e = found[i]
            local t = e.inst:GetAttribute("TimeToHatch")
            local status = "?"
            if type(t) == "number" then
                status = (t > 0) and ("Menetas " .. FormatTime(t)) or "Siap menetas"
            end
            list[#list + 1] = {
                inst = e.inst, color = EGG_COLOR,
                text = tostring(e.inst:GetAttribute("EggName")) .. "\n" .. status .. " · " .. math.floor(e.d) .. " st",
            }
        end
    end

    -- buah (tanaman sekali panen ikut dihitung)
    if esp.fruits then
        local useSlots = slots
        if esp.mine then
            local own = GetOwnFarm(origin, slots)
            useSlots = own and {own} or {}
        end
        local found = {}
        local function Consider(inst)
            local pos = PosOf(inst)
            if not pos then return end
            local d = (pos - origin).Magnitude
            if d > maxD then return end
            local done = inst:GetAttribute("DoneGrowTime")
            local remaining = type(done) == "number" and (done - now) or nil
            if esp.ripeOnly and remaining and remaining > 0 then return end
            found[#found + 1] = {inst = inst, d = d, remaining = remaining}
        end
        for _, slot in ipairs(useSlots) do
            local imp = slot:FindFirstChild("Important")
            local plants = imp and imp:FindFirstChild("Plants_Physical")
            if plants then
                for _, plant in ipairs(plants:GetChildren()) do
                    local fruits = plant:FindFirstChild("Fruits")
                    if fruits then
                        for _, fr in ipairs(fruits:GetChildren()) do Consider(fr) end
                    elseif not plant:FindFirstChild("Fruit_Spawn") then
                        Consider(plant)
                    end
                end
            end
        end
        table.sort(found, byDist)
        for i = 1, math.min(#found, ESP_LIMIT) do
            local e = found[i]
            local w = e.inst:FindFirstChild("Weight")
            local v = e.inst:FindFirstChild("Variant")
            local weightText = (w and w:IsA("NumberValue")) and string.format(" %.2f kg", w.Value) or ""
            local parts = {}
            if v and v:IsA("StringValue") and v.Value ~= "" and v.Value ~= "Normal" then
                parts[#parts + 1] = "[" .. v.Value .. "]"
            end
            local ripe = (e.remaining == nil) or e.remaining <= 0
            if e.remaining ~= nil then
                parts[#parts + 1] = ripe and "Matang" or ("Matang " .. FormatTime(e.remaining))
            end
            parts[#parts + 1] = math.floor(e.d) .. " st"
            list[#list + 1] = {
                inst = e.inst, color = ripe and RIPE_COLOR or GREEN_UNRIPE,
                text = e.inst.Name .. weightText .. "\n" .. table.concat(parts, " · "),
            }
        end
    end

    -- pet
    if esp.pets then
        local pp = workspace:FindFirstChild("PetsPhysical")
        local found = {}
        if pp then
            for _, mover in ipairs(pp:GetChildren()) do
                local owner = mover:GetAttribute("OWNER")
                if not esp.mine or owner == LocalPlayer.Name then
                    local pos = PosOf(mover)
                    if pos then
                        local d = (pos - origin).Magnitude
                        if d <= maxD then found[#found + 1] = {inst = mover, d = d, owner = owner} end
                    end
                end
            end
        end
        table.sort(found, byDist)
        for i = 1, math.min(#found, ESP_LIMIT) do
            local e = found[i]
            list[#list + 1] = {
                inst = e.inst, color = PET_COLOR,
                text = "Pet\n" .. tostring(e.owner or "?") .. " · " .. math.floor(e.d) .. " st",
            }
        end
    end

    local used = 0
    for _, entry in ipairs(list) do
        used += 1
        Assign(used, entry)
    end
    HideFrom(used + 1)
end

local function StartEspLoop()
    if espRunning then return end
    espRunning = true
    task.spawn(function()
        while espRunning and (esp.eggs or esp.fruits or esp.pets) and espFolder.Parent do
            local ok, err = pcall(Tick)
            if not ok then warn("[masterHub] ESP error: " .. tostring(err)) end
            task.wait(0.5)
        end
        espRunning = false
        HideFrom(1)
    end)
end

-- UI
local espSec = tabs["Garden"]:AddSection("ESP", "Eggs, Fruits & Pets", true)
espSec:AddToggle("ESP Eggs", false, function(on)
    esp.eggs = on
    if on then StartEspLoop() end
end)
espSec:AddToggle("ESP Fruits", false, function(on)
    esp.fruits = on
    if on then StartEspLoop() end
end)
espSec:AddToggle("ESP Pets", false, function(on)
    esp.pets = on
    if on then StartEspLoop() end
end)
espSec:AddToggle("Hanya milik saya", true, function(on)
    esp.mine = on
    ownCheckedAt = 0
end)
espSec:AddToggle("Buah: hanya yang matang", false, function(on)
    esp.ripeOnly = on
end)

local distLabel = espSec:AddLabel("")
local function UpdateDistLabel()
    distLabel:Set("Jarak maksimum: " .. esp.dist .. " studs")
end
UpdateDistLabel()
espSec:AddButtonRow({
    {Text = "Jarak -" .. ESP_DIST_STEP, Callback = function()
        esp.dist = math.max(ESP_DIST_MIN, esp.dist - ESP_DIST_STEP)
        UpdateDistLabel()
    end},
    {Text = "Jarak +" .. ESP_DIST_STEP, Callback = function()
        esp.dist = math.min(ESP_DIST_MAX, esp.dist + ESP_DIST_STEP)
        UpdateDistLabel()
    end},
})

-- saat UI ditutup: hentikan ESP dan hapus semua label
local baseDestroyEsp = Window.Destroy
function Window:Destroy()
    espRunning = false
    esp.eggs, esp.fruits, esp.pets = false, false, false
    if espFolder then espFolder:Destroy() end
    baseDestroyEsp(self)
end

------------------------------------------------------------------
-- 2c) SCANNER DATA (tab Garden) - persiapan fitur ESP
--     Menyalin daftar objek game ke clipboard supaya bisa ditempel ke chat.
------------------------------------------------------------------
local NEARBY_RADIUS = 60      -- jarak (studs) untuk "Scan Sekitar"
local MAX_CHARS = 14000       -- batas panjang hasil agar mudah ditempel
local KEYWORDS = {"egg", "pet", "fruit", "plant", "crop", "seed", "harvest"}

-- true kalau objek bagian dari karakter pemain (diabaikan)
local function IsPlayerCharacterPart(inst)
    local cur = inst
    while cur and cur ~= workspace do
        if cur:IsA("Model") and Players:GetPlayerFromCharacter(cur) then return true end
        cur = cur.Parent
    end
    return false
end

local function AttrText(inst)
    local ok, attrs = pcall(function() return inst:GetAttributes() end)
    if not ok or next(attrs) == nil then return "" end
    local parts = {}
    for k, v in pairs(attrs) do
        if #parts >= 8 then parts[#parts + 1] = "..." break end
        parts[#parts + 1] = k .. "=" .. string.sub(tostring(v), 1, 24)
    end
    return " attrs{" .. table.concat(parts, ", ") .. "}"
end

local function ChildText(inst)
    local kids = inst:GetChildren()
    if #kids == 0 then return "" end
    local parts = {}
    for i = 1, math.min(#kids, 6) do
        local kid = kids[i]
        local text = kid.Name .. ":" .. kid.ClassName
        if kid:IsA("ValueBase") then text = text .. "=" .. string.sub(tostring(kid.Value), 1, 24) end
        parts[i] = text
    end
    return " kids(" .. #kids .. ")[" .. table.concat(parts, ", ") .. (#kids > 6 and ", ..." or "") .. "]"
end

local function Describe(inst)
    return inst:GetFullName() .. " [" .. inst.ClassName .. "]" .. AttrText(inst) .. ChildText(inst)
end

-- scan 1: struktur Workspace + pencarian kata kunci (egg, pet, fruit, dst)
local function ScanStructure()
    local out = {
        "== masterHub SCAN STRUKTUR ==",
        "PlaceId: " .. tostring(game.PlaceId),
        "",
        "-- Workspace (2 tingkat) --",
    }
    for _, child in ipairs(workspace:GetChildren()) do
        if not child:IsA("Terrain") and not child:IsA("Camera") and not Players:GetPlayerFromCharacter(child) then
            local kids = child:GetChildren()
            out[#out + 1] = child.Name .. " [" .. child.ClassName .. "] kids=" .. #kids
            for i = 1, math.min(#kids, 12) do
                out[#out + 1] = "    " .. kids[i].Name .. " [" .. kids[i].ClassName .. "] kids=" .. #kids[i]:GetChildren()
            end
            if #kids > 12 then out[#out + 1] = "    ... +" .. (#kids - 12) .. " lagi" end
        end
    end

    local matches = {}
    for _, kw in ipairs(KEYWORDS) do matches[kw] = {count = 0, samples = {}, names = {}, parents = {}} end

    local n = 0
    for _, inst in ipairs(workspace:GetDescendants()) do
        n += 1
        if n % 1500 == 0 then task.wait() end
        if inst:IsA("Model") or inst:IsA("BasePart") or inst:IsA("Folder") then
            local lname = string.lower(inst.Name)
            for _, kw in ipairs(KEYWORDS) do
                if string.find(lname, kw, 1, true) and not IsPlayerCharacterPart(inst) then
                    local m = matches[kw]
                    m.count += 1
                    if #m.samples < 10 and not m.names[inst.Name] then
                        m.names[inst.Name] = true
                        m.samples[#m.samples + 1] = Describe(inst)
                    end
                    local pn = inst.Parent and inst.Parent:GetFullName() or "?"
                    m.parents[pn] = (m.parents[pn] or 0) + 1
                end
            end
        end
    end

    out[#out + 1] = ""
    out[#out + 1] = "-- Pencarian kata kunci (total objek Workspace: " .. n .. ") --"
    for _, kw in ipairs(KEYWORDS) do
        local m = matches[kw]
        out[#out + 1] = ""
        out[#out + 1] = '"' .. kw .. '": ' .. m.count .. " cocok"
        if m.count > 0 then
            local plist = {}
            for pn, c in pairs(m.parents) do plist[#plist + 1] = {pn = pn, c = c} end
            table.sort(plist, function(a, b) return a.c > b.c end)
            for i = 1, math.min(#plist, 8) do
                out[#out + 1] = "  lokasi: " .. plist[i].pn .. " (x" .. plist[i].c .. ")"
            end
            for _, line in ipairs(m.samples) do out[#out + 1] = "  contoh: " .. line end
        end
    end
    return table.concat(out, "\n")
end

-- scan 2: objek di sekitar karakter (berdiri dekat telur / buah / pet)
local function ScanNearby()
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    if not root then return nil end
    local origin = root.Position

    local found = {}
    local n = 0
    for _, inst in ipairs(workspace:GetDescendants()) do
        n += 1
        if n % 1500 == 0 then task.wait() end
        local pos
        if inst:IsA("Model") then
            local ok, cf = pcall(function() return inst:GetPivot() end)
            if ok then pos = cf.Position end
        elseif inst:IsA("BasePart") and not inst:IsA("Terrain")
            and not (inst.Parent and inst.Parent:IsA("Model")) and inst.Size.Magnitude < 150 then
            pos = inst.Position
        end
        if pos then
            local d = (pos - origin).Magnitude
            if d <= NEARBY_RADIUS and not IsPlayerCharacterPart(inst) then
                found[#found + 1] = {d = d, inst = inst}
            end
        end
    end
    table.sort(found, function(a, b) return a.d < b.d end)

    local out = {
        "== masterHub SCAN SEKITAR ==",
        "PlaceId: " .. tostring(game.PlaceId),
        "Radius: " .. NEARBY_RADIUS .. " studs | ditemukan: " .. #found .. " objek (tampil 45 terdekat)",
        "",
    }
    for i = 1, math.min(#found, 45) do
        out[#out + 1] = string.format("%.0f studs | %s", found[i].d, Describe(found[i].inst))
    end
    return table.concat(out, "\n")
end

-- scan 3: detail lengkap (pemilik farm, atribut buah/tanaman, pet, data pemain)
local function AttrFull(inst)
    local ok, attrs = pcall(function() return inst:GetAttributes() end)
    if not ok or next(attrs) == nil then return "" end
    local keys = {}
    for k in pairs(attrs) do keys[#keys + 1] = k end
    table.sort(keys)
    local parts = {}
    for _, k in ipairs(keys) do
        parts[#parts + 1] = k .. "=" .. string.sub(tostring(attrs[k]), 1, 40)
    end
    return " attrs{" .. table.concat(parts, ", ") .. "}"
end

local function ValueText(inst)
    if inst:IsA("ValueBase") then
        return "=" .. string.sub(tostring(inst.Value), 1, 40)
    end
    if inst:IsA("TextLabel") or inst:IsA("TextButton") then
        return ' text="' .. string.sub(inst.Text, 1, 40) .. '"'
    end
    return ""
end

-- cetak objek + anak-anaknya (semua atribut, nilai ValueBase)
local function Dump(out, inst, depth, maxDepth, cap)
    local pad = string.rep("  ", depth)
    local kids = inst:GetChildren()
    local tail = ""
    if depth >= maxDepth and #kids > 0 then tail = " kids(" .. #kids .. ")" end
    out[#out + 1] = pad .. inst.Name .. " [" .. inst.ClassName .. "]" .. ValueText(inst) .. AttrFull(inst) .. tail
    if depth < maxDepth then
        for i = 1, math.min(#kids, cap) do
            Dump(out, kids[i], depth + 1, maxDepth, cap)
        end
        if #kids > cap then out[#out + 1] = pad .. "  ... +" .. (#kids - cap) .. " lagi" end
    end
end

local function Try(out, title, fn)
    out[#out + 1] = ""
    out[#out + 1] = "-- " .. title .. " --"
    local ok, err = pcall(fn)
    if not ok then out[#out + 1] = "(gagal: " .. tostring(err) .. ")" end
end

local function SlotPos(slot)
    local sp = slot:FindFirstChild("Spawn_Point")
    if sp and sp:IsA("BasePart") then return sp.Position end
    local ok, cf = pcall(function() return slot:GetPivot() end)
    if ok then return cf.Position end
    return nil
end

local function ScanDetail()
    local out = {
        "== masterHub SCAN DETAIL ==",
        "PlaceId: " .. tostring(game.PlaceId),
        "Pemain: " .. LocalPlayer.Name .. " (" .. LocalPlayer.UserId .. ")",
        "os.time: " .. os.time() .. " | ServerTimeNow: " .. string.format("%.0f", workspace:GetServerTimeNow()),
    }
    local char = LocalPlayer.Character
    local root = char and char:FindFirstChild("HumanoidRootPart")
    local origin = root and root.Position
    local nearest

    Try(out, "FARM (semua slot)", function()
        local farmRoot = workspace:FindFirstChild("Farm")
        if not farmRoot then out[#out + 1] = "Workspace.Farm tidak ada" return end
        local slots = farmRoot:GetChildren()
        local best = math.huge
        for i, slot in ipairs(slots) do
            local pos = SlotPos(slot)
            local d = (pos and origin) and (pos - origin).Magnitude or -1
            if d >= 0 and d < best then
                best = d
                nearest = slot
            end
            local names = {}
            for _, k in ipairs(slot:GetChildren()) do
                if #names < 30 then names[#names + 1] = k.Name end
            end
            out[#out + 1] = string.format("Farm #%d | jarak %.0f studs |%s", i, d, AttrFull(slot))
            out[#out + 1] = "   isi: " .. table.concat(names, ", ")
        end
        nearest = nearest or slots[1]
        out[#out + 1] = "Farm terdekat: #" .. tostring(table.find(slots, nearest))
    end)

    Try(out, "OWNERTAG (penanda pemilik?)", function()
        for _, child in ipairs(workspace:GetChildren()) do
            if child.Name == "OwnerTag" then
                local okc, cf = pcall(function() return child:GetPivot() end)
                local d = (okc and origin) and (cf.Position - origin).Magnitude or -1
                out[#out + 1] = string.format("jarak %.0f studs:", d)
                Dump(out, child, 1, 4, 6)
            end
        end
    end)

    Try(out, "IMPORTANT (farm terdekat)", function()
        local imp = nearest and nearest:FindFirstChild("Important")
        if not imp then out[#out + 1] = "tidak ditemukan" return end
        Dump(out, imp, 0, 1, 20)
        local pd = imp:FindFirstChild("Plants_Data")
        if pd then
            out[#out + 1] = "[Plants_Data]"
            Dump(out, pd, 0, 2, 3)
        end
    end)

    Try(out, "TELUR (Objects_Physical farm terdekat)", function()
        local imp = nearest and nearest:FindFirstChild("Important")
        local obj = imp and imp:FindFirstChild("Objects_Physical")
        if not obj then out[#out + 1] = "tidak ditemukan" return end
        Dump(out, obj, 0, 2, 6)
    end)

    Try(out, "TANAMAN & BUAH (sampel farm terdekat)", function()
        local imp = nearest and nearest:FindFirstChild("Important")
        local plants = imp and imp:FindFirstChild("Plants_Physical")
        if not plants then out[#out + 1] = "tidak ditemukan" return end
        local all = plants:GetChildren()
        out[#out + 1] = "Jumlah tanaman: " .. #all

        local withFruits, plain, variantObj = {}, nil, nil
        local seen = {}
        for _, plant in ipairs(all) do
            local fruits = plant:FindFirstChild("Fruits")
            if fruits then
                if #withFruits < 2 and not seen[plant.Name] then
                    seen[plant.Name] = true
                    table.insert(withFruits, plant)
                end
                if not variantObj then
                    for _, fr in ipairs(fruits:GetChildren()) do
                        local v = fr:FindFirstChild("Variant")
                        if v and v:IsA("StringValue") and v.Value ~= "Normal" then
                            variantObj = fr
                            break
                        end
                    end
                end
            elseif not plain then
                plain = plant
            end
            if not variantObj then
                local v = plant:FindFirstChild("Variant")
                if v and v:IsA("StringValue") and v.Value ~= "Normal" then variantObj = plant end
            end
        end

        for _, plant in ipairs(withFruits) do
            out[#out + 1] = "[tanaman berbuah] " .. plant.Name
            Dump(out, plant, 0, 1, 14)
            local grow = plant:FindFirstChild("Grow")
            if grow then
                out[#out + 1] = "[isi Grow]"
                Dump(out, grow, 0, 1, 6)
            end
            local fruits = plant:FindFirstChild("Fruits")
            local fr = fruits and fruits:GetChildren()[1]
            if fr then
                out[#out + 1] = "[buah] " .. fr.Name
                Dump(out, fr, 0, 2, 12)
            end
        end
        if plain then
            out[#out + 1] = "[tanaman sekali panen] " .. plain.Name
            Dump(out, plain, 0, 1, 14)
        end
        if variantObj then
            out[#out + 1] = "[sampel Variant bukan Normal] " .. variantObj:GetFullName()
            Dump(out, variantObj, 0, 1, 14)
        else
            out[#out + 1] = "(belum ada buah/tanaman dengan Variant selain Normal)"
        end
    end)

    Try(out, "PET (PetsPhysical)", function()
        local pp = workspace:FindFirstChild("PetsPhysical")
        if not pp then out[#out + 1] = "tidak ada" return end
        local movers = pp:GetChildren()
        out[#out + 1] = "Jumlah PetMover: " .. #movers
        for i = 1, math.min(#movers, 8) do
            out[#out + 1] = "  " .. movers[i].Name .. AttrFull(movers[i])
        end
        if movers[1] then Dump(out, movers[1], 0, 2, 8) end
    end)

    Try(out, "BACKPACK & TOOL DIPEGANG", function()
        local bp = LocalPlayer:FindFirstChildOfClass("Backpack")
        if bp then
            out[#out + 1] = "Jumlah item Backpack: " .. #bp:GetChildren()
            Dump(out, bp, 0, 1, 12)
        end
        local held = char and char:FindFirstChildOfClass("Tool")
        if held then
            out[#out + 1] = "[tool dipegang]"
            Dump(out, held, 0, 1, 10)
        end
    end)

    Try(out, "DATA PEMAIN (LocalPlayer)", function()
        Dump(out, LocalPlayer, 0, 1, 25)
    end)

    Try(out, "REPLICATEDSTORAGE", function()
        Dump(out, game:GetService("ReplicatedStorage"), 0, 1, 45)
    end)

    return table.concat(out, "\n")
end

-- kirim hasil: clipboard -> file -> console
local function Deliver(text, label, limit)
    limit = limit or MAX_CHARS
    local total = #text
    if total > limit then
        text = string.sub(text, 1, limit) .. "\n...[dipotong, total " .. total .. " karakter]"
    end
    if setclipboard then
        setclipboard(text)
        Window:Notify(label .. " disalin (" .. #text .. " karakter)")
    elseif writefile then
        pcall(writefile, "masterHub_scan.txt", text)
        Window:Notify(label .. " disimpan ke masterHub_scan.txt")
    else
        print(text)
        Window:Notify("Hasil dicetak di console")
    end
end

local scanning = false
local function RunScan(label, fn, limit)
    if scanning then
        Window:Notify("Scan masih berjalan...")
        return
    end
    scanning = true
    Window:Notify("Memindai, mohon tunggu...")
    local ok, result = pcall(fn)
    scanning = false
    if ok and result then
        Deliver(result, label, limit)
    elseif ok then
        Window:Notify("Karakter belum siap")
    else
        warn("[masterHub] scan gagal: " .. tostring(result))
        Window:Notify("Scan gagal, lihat console")
    end
end

local scanner = tabs["Garden"]:AddSection("Scanner Data", "Untuk Membuat ESP", true)
scanner:AddLabel("Hasil scan disalin ke clipboard, lalu tempel ke chat. Scan Struktur dan Scan Detail cukup sekali. Scan Detail paling baik dijalankan di dalam farm sendiri.")
scanner:AddButtonRow({
    {Text = "Scan Sekitar",  Callback = function() RunScan("Scan Sekitar", ScanNearby) end},
    {Text = "Scan Struktur", Callback = function() RunScan("Scan Struktur", ScanStructure) end},
})
scanner:AddButton("Scan Detail (farm, buah, pet, pemilik)", function()
    RunScan("Scan Detail", ScanDetail, 24000)
end)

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
