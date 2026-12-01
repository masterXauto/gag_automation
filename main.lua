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
