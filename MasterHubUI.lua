--[[
    ============================================================
    masterHub UI  |  Plan C (UI kosong + akses global + kontrol tab)
    ============================================================
    UI ini hanya TAMPILAN. Sidebar kosong, semua tab dibuat oleh
    script lain lewat objek global:  getgenv().masterHub

    CONTOH PEMAKAIAN DARI SCRIPT LAIN:
        local hub = getgenv().masterHub
        hub:WaitReady()                          -- tunggu UI siap
        local tab = hub.Window:AddTab("Dashboard")
        local sec = tab:AddSection("Overview", "Live Stream", true)
        sec:AddServerCard()
        sec:AddToggle("Auto Collect", false, function(v) print(v) end)

    API WINDOW:
        Window:AddTab(nama)        -> Tab (kalau nama sudah ada, tab lama dikembalikan)
        Window:GetTab(nama)        -> Tab / nil
        Window:AddGroup(nama)      -> label grup di sidebar (urutan mengikuti pemanggilan)
        Window:RemoveTab(nama)     -> true / false
        Window:SelectTab(nama/tab)
        Window:Notify(teks)
        Window:Toggle(true/false)  -- tampil / sembunyi
        Window:SetTitle(teks) / Window:SetSubtitle(teks)
        Window:Destroy()

    API TAB:
        Tab:AddSection(judul, subjudul, terbukaAwal) -> Section
        Tab:Clear()                -- kosongkan isi tab

    API SECTION:
        AddLabel, AddButton, AddButtonRow, AddToggle,
        AddStatGrid, AddServerCard

    Kontrol: drag header/logo, resize lewat grip kanan bawah,
    tombol floating M, RightShift (PC) untuk buka/tutup.
]]

------------------------------------------------------------------
-- SERVICES
------------------------------------------------------------------
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local StatsService = game:GetService("Stats")
local MarketplaceService = game:GetService("MarketplaceService")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer

------------------------------------------------------------------
-- THEME
------------------------------------------------------------------
local Theme = {
    Background = Color3.fromRGB(10, 10, 12),
    Sidebar    = Color3.fromRGB(14, 14, 17),
    Card       = Color3.fromRGB(18, 18, 22),
    CardInner  = Color3.fromRGB(11, 11, 14),
    Stroke     = Color3.fromRGB(40, 40, 48),
    Selected   = Color3.fromRGB(30, 30, 36),
    Hover      = Color3.fromRGB(24, 24, 29),
    Text       = Color3.fromRGB(240, 240, 245),
    SubText    = Color3.fromRGB(150, 150, 166),
    Accent     = Color3.fromRGB(129, 140, 248),
    Green      = Color3.fromRGB(74, 222, 128),
    Blue       = Color3.fromRGB(56, 189, 248),
    Purple     = Color3.fromRGB(192, 132, 252),
    Gray       = Color3.fromRGB(148, 163, 184),
}

------------------------------------------------------------------
-- HELPER
------------------------------------------------------------------
local function New(class, props, children)
    local obj = Instance.new(class)
    local parent
    for k, v in pairs(props or {}) do
        if k == "Parent" then parent = v else obj[k] = v end
    end
    for _, child in ipairs(children or {}) do child.Parent = obj end
    if parent then obj.Parent = parent end
    return obj
end

local function Corner(r) return New("UICorner", {CornerRadius = UDim.new(0, r)}) end
local function Stroke(color, thick)
    return New("UIStroke", {Color = color or Theme.Stroke, Thickness = thick or 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border})
end
local function Pad(l, t, r, b)
    return New("UIPadding", {
        PaddingLeft = UDim.new(0, l), PaddingTop = UDim.new(0, t),
        PaddingRight = UDim.new(0, r), PaddingBottom = UDim.new(0, b),
    })
end

local function Tween(obj, props, time)
    TweenService:Create(obj, TweenInfo.new(time or 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
end

local function IsPointer(input)
    return input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch
end

local function IsMove(input)
    return input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch
end

local function GetGuiParent()
    local ok, result = pcall(function()
        if gethui then return gethui() end
        return CoreGui
    end)
    if ok and result then return result end
    return LocalPlayer:WaitForChild("PlayerGui")
end

------------------------------------------------------------------
-- LIBRARY
------------------------------------------------------------------
local Library = {}

function Library:CreateWindow(cfg)
    cfg = cfg or {}
    local Name = cfg.Name or "masterHub"
    local Title = cfg.Title or "masterHub"
    local Subtitle = cfg.Subtitle or ""

    local Window = {Tabs = {}, CurrentTab = nil}
    local Connections = {}
    local function Track(conn) table.insert(Connections, conn) return conn end

    -- hapus UI lama kalau script dijalankan ulang
    local guiParent = GetGuiParent()
    local old = guiParent:FindFirstChild(Name)
    if old then old:Destroy() end

    local Gui = New("ScreenGui", {
        Name = Name, ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
    })
    pcall(function() if syn and syn.protect_gui then syn.protect_gui(Gui) end end)
    Gui.Parent = guiParent
    Window.Gui = Gui

    --------------------------------------------------------------
    -- UKURAN OTOMATIS (menyesuaikan layar HP / PC)
    --------------------------------------------------------------
    local cam = workspace.CurrentCamera
    local vp = cam and cam.ViewportSize or Vector2.new(800, 400)
    local W = math.clamp(math.floor(vp.X * 0.85), 420, 760)
    local H = math.clamp(math.floor(vp.Y * 0.85), 260, 520)
    local SidebarW = math.clamp(math.floor(W * 0.27), 120, 200)

    --------------------------------------------------------------
    -- DRAG HELPER
    --------------------------------------------------------------
    local function MakeDraggable(handle, target)
        local state = {Moved = false}
        local dragging, startMouse, startPos = false, nil, nil
        Track(handle.InputBegan:Connect(function(input)
            if IsPointer(input) then
                dragging = true
                state.Moved = false
                startMouse = input.Position
                startPos = target.Position
                local c
                c = input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        dragging = false
                        c:Disconnect()
                    end
                end)
            end
        end))
        Track(UIS.InputChanged:Connect(function(input)
            if dragging and IsMove(input) then
                local d = input.Position - startMouse
                if d.Magnitude > 6 then state.Moved = true end
                target.Position = UDim2.new(
                    startPos.X.Scale, startPos.X.Offset + d.X,
                    startPos.Y.Scale, startPos.Y.Offset + d.Y)
            end
        end))
        return state
    end

    --------------------------------------------------------------
    -- MAIN FRAME
    --------------------------------------------------------------
    local Main = New("Frame", {
        Name = "Main", AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0), Size = UDim2.new(0, W, 0, H),
        BackgroundColor3 = Theme.Background, ClipsDescendants = true, Parent = Gui,
    }, {Corner(12), Stroke()})
    Window.Main = Main

    ----------------------------- SIDEBAR -------------------------
    local Sidebar = New("Frame", {
        Name = "Sidebar", Size = UDim2.new(0, SidebarW, 1, 0),
        BackgroundColor3 = Theme.Sidebar, BorderSizePixel = 0, Parent = Main,
    })
    New("Frame", { -- garis pemisah
        Size = UDim2.new(0, 1, 1, 0), Position = UDim2.new(1, -1, 0, 0),
        BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0, Parent = Sidebar,
    })

    local Logo = New("Frame", {
        Size = UDim2.new(1, 0, 0, 52), BackgroundTransparency = 1, Parent = Sidebar,
    })
    New("TextLabel", {
        Size = UDim2.new(0, 30, 0, 30), Position = UDim2.new(0, 12, 0, 10),
        BackgroundColor3 = Theme.Accent, Text = "M", TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold, TextSize = 16, Parent = Logo,
    }, {Corner(8)})
    local TitleLabel = New("TextLabel", {
        Size = UDim2.new(1, -56, 0, 18), Position = UDim2.new(0, 50, 0, 8),
        BackgroundTransparency = 1, Text = Title, TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold, TextSize = 15, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = Logo,
    })
    local SubtitleLabel = New("TextLabel", {
        Size = UDim2.new(1, -56, 0, 14), Position = UDim2.new(0, 50, 0, 27),
        BackgroundTransparency = 1, Text = Subtitle, TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = Logo,
    })

    local SearchBox = New("Frame", {
        Size = UDim2.new(1, -16, 0, 32), Position = UDim2.new(0, 8, 0, 56),
        BackgroundColor3 = Theme.CardInner, Parent = Sidebar,
    }, {Corner(8), Stroke()})
    New("TextLabel", {
        Size = UDim2.new(0, 24, 1, 0), Position = UDim2.new(0, 6, 0, 0),
        BackgroundTransparency = 1, Text = "🔍", TextSize = 13, TextColor3 = Theme.SubText, Parent = SearchBox,
    })
    local SearchInput = New("TextBox", {
        Size = UDim2.new(1, -36, 1, 0), Position = UDim2.new(0, 30, 0, 0),
        BackgroundTransparency = 1, Text = "", PlaceholderText = "Search section or...",
        PlaceholderColor3 = Theme.SubText, TextColor3 = Theme.Text, Font = Enum.Font.Gotham,
        TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left, ClearTextOnFocus = false, Parent = SearchBox,
    })

    local TabList = New("ScrollingFrame", {
        Size = UDim2.new(1, -12, 1, -(96 + 64)), Position = UDim2.new(0, 6, 0, 96),
        BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 0,
        AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(0, 0, 0, 0), Parent = Sidebar,
    }, {New("UIListLayout", {Padding = UDim.new(0, 2), SortOrder = Enum.SortOrder.LayoutOrder})})

    -- kartu profil pemain
    local Profile = New("Frame", {
        Size = UDim2.new(1, -12, 0, 54), Position = UDim2.new(0, 6, 1, -58),
        BackgroundTransparency = 1, Parent = Sidebar,
    })
    New("Frame", {
        Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 0, -2),
        BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0, Parent = Profile,
    })
    local Avatar = New("ImageLabel", {
        Size = UDim2.new(0, 38, 0, 38), Position = UDim2.new(0, 4, 0.5, -19),
        BackgroundColor3 = Theme.Card, Parent = Profile,
    }, {Corner(19)})
    New("Frame", {
        Size = UDim2.new(0, 10, 0, 10), Position = UDim2.new(0, 34, 0.5, 8),
        BackgroundColor3 = Theme.Green, Parent = Profile,
    }, {Corner(5), Stroke(Theme.Sidebar, 2)})
    New("TextLabel", {
        Size = UDim2.new(1, -52, 0, 14), Position = UDim2.new(0, 50, 0, 8),
        BackgroundTransparency = 1, Text = string.upper(LocalPlayer.DisplayName), TextColor3 = Theme.Text,
        Font = Enum.Font.GothamBold, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = Profile,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -52, 0, 12), Position = UDim2.new(0, 50, 0, 22),
        BackgroundTransparency = 1, Text = "@" .. LocalPlayer.Name, TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = Profile,
    })
    New("TextLabel", {
        Size = UDim2.new(1, -52, 0, 12), Position = UDim2.new(0, 50, 0, 35),
        BackgroundTransparency = 1, Text = "ID " .. tostring(LocalPlayer.UserId), TextColor3 = Theme.SubText,
        Font = Enum.Font.Gotham, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd, Parent = Profile,
    })
    task.spawn(function()
        local ok, img = pcall(function()
            return Players:GetUserThumbnailAsync(LocalPlayer.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
        end)
        if ok and Avatar.Parent then Avatar.Image = img end
    end)

    ----------------------------- CONTENT -------------------------
    local Content = New("Frame", {
        Size = UDim2.new(1, -SidebarW, 1, 0), Position = UDim2.new(0, SidebarW, 0, 0),
        BackgroundTransparency = 1, Parent = Main,
    })
    local Header = New("Frame", {
        Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Parent = Content,
    })
    New("Frame", {
        Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, 0),
        BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0, Parent = Header,
    })
    local HeaderTitle = New("TextLabel", {
        Size = UDim2.new(1, -90, 1, 0), Position = UDim2.new(0, 14, 0, 0),
        BackgroundTransparency = 1, Text = "", TextColor3 = Theme.Text, Font = Enum.Font.GothamBold,
        TextSize = 17, TextXAlignment = Enum.TextXAlignment.Left, Parent = Header,
    })

    local function HeaderButton(text, xOffset)
        return New("TextButton", {
            Size = UDim2.new(0, 28, 0, 28), Position = UDim2.new(1, xOffset, 0.5, -14),
            BackgroundColor3 = Theme.Card, Text = text, TextColor3 = Theme.Text,
            Font = Enum.Font.GothamBold, TextSize = 14, AutoButtonColor = false, Parent = Header,
        }, {Corner(8), Stroke()})
    end
    local MinBtn = HeaderButton("—", -68)
    local CloseBtn = HeaderButton("✕", -34)

    local Pages = New("Frame", {
        Size = UDim2.new(1, 0, 1, -47), Position = UDim2.new(0, 0, 0, 47),
        BackgroundTransparency = 1, Parent = Content,
    })

    -- drag window lewat header & logo
    MakeDraggable(Header, Main)
    MakeDraggable(Logo, Main)

    -- grip resize (kanan bawah)
    local Grip = New("TextButton", {
        Size = UDim2.new(0, 22, 0, 22), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0),
        BackgroundTransparency = 1, Text = "◢", TextColor3 = Theme.SubText, TextSize = 12,
        Font = Enum.Font.Gotham, ZIndex = 20, Parent = Main,
    })
    do
        local resizing, startMouse, startSize = false, nil, nil
        Track(Grip.InputBegan:Connect(function(input)
            if IsPointer(input) then
                resizing = true
                startMouse = input.Position
                startSize = Main.AbsoluteSize
                local c
                c = input.Changed:Connect(function()
                    if input.UserInputState == Enum.UserInputState.End then
                        resizing = false
                        c:Disconnect()
                    end
                end)
            end
        end))
        Track(UIS.InputChanged:Connect(function(input)
            if resizing and IsMove(input) then
                local d = input.Position - startMouse
                local screen = (workspace.CurrentCamera and workspace.CurrentCamera.ViewportSize) or Vector2.new(1280, 720)
                local nw = math.clamp(startSize.X + d.X, 420, screen.X - 10)
                local nh = math.clamp(startSize.Y + d.Y, 260, screen.Y - 10)
                Main.Size = UDim2.new(0, nw, 0, nh)
            end
        end))
    end

    --------------------------------------------------------------
    -- NOTIFIKASI (toast)
    --------------------------------------------------------------
    function Window:SetTitle(text) TitleLabel.Text = tostring(text) end
    function Window:SetSubtitle(text) SubtitleLabel.Text = tostring(text) end

    function Window:Notify(text)
        local toast = New("TextLabel", {
            AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -24),
            Size = UDim2.new(0, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = Theme.Card, Text = text, TextColor3 = Theme.Text,
            Font = Enum.Font.GothamMedium, TextSize = 13, ZIndex = 50, Parent = Gui,
        }, {Corner(10), Stroke(Theme.Accent), Pad(16, 0, 16, 0)})
        task.delay(2.2, function()
            if toast.Parent then
                Tween(toast, {BackgroundTransparency = 1, TextTransparency = 1}, 0.3)
                task.wait(0.35)
                toast:Destroy()
            end
        end)
    end

    --------------------------------------------------------------
    -- TAB
    --------------------------------------------------------------
    local tabOrder = 0
    Window.TabMap = {}
    Window.Groups = {}

    local EmptyLabel = New("TextLabel", {
        Size = UDim2.new(1, -40, 0, 60), AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.new(0.5, 0, 0.5, 0), BackgroundTransparency = 1,
        Text = "Belum ada tab.\nTab ditambahkan lewat script lain.",
        TextColor3 = Theme.SubText, Font = Enum.Font.Gotham, TextSize = 13,
        TextWrapped = true, Parent = Pages,
    })
    local function UpdateEmpty() EmptyLabel.Visible = (#Window.Tabs == 0) end

    local function ApplySearch()
        local q = string.lower(SearchInput.Text)
        for _, g in ipairs(Window.Groups) do g.Label.Visible = (q == "") end
        for _, tab in ipairs(Window.Tabs) do
            local match = (q == "")
            if not match then
                for _, kw in ipairs(tab.Keywords) do
                    if string.find(kw, q, 1, true) then match = true break end
                end
            end
            tab.Button.Visible = match
        end
    end

    function Window:GetTab(name) return Window.TabMap[name] end

    -- label grup di sidebar; urutannya mengikuti urutan pemanggilan AddGroup / AddTab
    function Window:AddGroup(name)
        for _, g in ipairs(Window.Groups) do
            if g.Name == name then return g.Label end
        end
        tabOrder += 1
        local label = New("TextLabel", {
            Size = UDim2.new(1, 0, 0, 26), BackgroundTransparency = 1,
            Text = string.upper(name), TextColor3 = Theme.SubText, Font = Enum.Font.GothamBold,
            TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Bottom, LayoutOrder = tabOrder, Parent = TabList,
        }, {Pad(14, 0, 6, 4)})
        table.insert(Window.Groups, {Name = name, Label = label})
        ApplySearch()
        return label
    end

    function Window:SelectTab(tab)
        if type(tab) == "string" then tab = Window.TabMap[tab] end
        for _, t in ipairs(Window.Tabs) do
            local active = (t == tab)
            t.Page.Visible = active
            Tween(t.Button, {BackgroundTransparency = active and 0 or 1})
            Tween(t.Button, {TextColor3 = active and Theme.Text or Theme.SubText})
        end
        Window.CurrentTab = tab
        HeaderTitle.Text = tab and tab.Name or ""
    end

    function Window:RemoveTab(target)
        local tab = type(target) == "string" and Window.TabMap[target] or target
        if type(tab) ~= "table" or not tab.Page then return false end
        local idx = table.find(Window.Tabs, tab)
        if idx then table.remove(Window.Tabs, idx) end
        Window.TabMap[tab.Name] = nil
        tab.Button:Destroy()
        tab.Page:Destroy()
        if Window.CurrentTab == tab then Window:SelectTab(Window.Tabs[1]) end
        UpdateEmpty()
        return true
    end

    function Window:AddTab(name)
        if Window.TabMap[name] then return Window.TabMap[name] end
        tabOrder += 1
        local Tab = {Name = name, Keywords = {string.lower(name)}}

        Tab.Button = New("TextButton", {
            Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Theme.Selected, BackgroundTransparency = 1,
            Text = name, TextColor3 = Theme.SubText, Font = Enum.Font.GothamMedium, TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left, AutoButtonColor = false,
            LayoutOrder = tabOrder, Parent = TabList,
        }, {Corner(8), Pad(14, 0, 6, 0)})

        Tab.Page = New("ScrollingFrame", {
            Size = UDim2.new(1, 0, 1, 0), BackgroundTransparency = 1, BorderSizePixel = 0,
            ScrollBarThickness = 3, ScrollBarImageColor3 = Theme.Stroke,
            AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(0, 0, 0, 0),
            Visible = false, Parent = Pages,
        }, {
            Pad(10, 10, 10, 10),
            New("UIListLayout", {Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder}),
        })

        Track(Tab.Button.Activated:Connect(function() Window:SelectTab(Tab) end))

        ------------------------------------------------------------
        -- SECTION
        ------------------------------------------------------------
        local sectionOrder = 0

        function Tab:AddSection(title, subtitle, openByDefault)
            sectionOrder += 1
            table.insert(Tab.Keywords, string.lower(title))
            ApplySearch()

            local Section = {}
            local isOpen = openByDefault and true or false
            local elementOrder = 0
            local function nextOrder() elementOrder += 1 return elementOrder end

            local Frame = New("Frame", {
                Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = Theme.Card, LayoutOrder = sectionOrder, Parent = Tab.Page,
            }, {Corner(12), Stroke(), New("UIListLayout", {SortOrder = Enum.SortOrder.LayoutOrder})})

            local HeaderBtn = New("TextButton", {
                Size = UDim2.new(1, 0, 0, 46), BackgroundTransparency = 1, Text = "",
                AutoButtonColor = false, LayoutOrder = 1, Parent = Frame,
            })
            New("TextLabel", {
                Size = UDim2.new(0.6, -14, 1, 0), Position = UDim2.new(0, 14, 0, 0),
                BackgroundTransparency = 1, Text = title, TextColor3 = Theme.Text,
                Font = Enum.Font.GothamMedium, TextSize = 14, TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd, Parent = HeaderBtn,
            })
            New("TextLabel", {
                Size = UDim2.new(0.4, -36, 1, 0), Position = UDim2.new(0.6, 0, 0, 0),
                BackgroundTransparency = 1, Text = subtitle or "", TextColor3 = Theme.SubText,
                Font = Enum.Font.Gotham, TextSize = 11, TextXAlignment = Enum.TextXAlignment.Right,
                TextTruncate = Enum.TextTruncate.AtEnd, Parent = HeaderBtn,
            })
            local Chevron = New("TextLabel", {
                Size = UDim2.new(0, 22, 1, 0), Position = UDim2.new(1, -26, 0, 0),
                BackgroundTransparency = 1, Text = isOpen and "▴" or "▾", TextColor3 = Theme.Text,
                Font = Enum.Font.GothamBold, TextSize = 14, Parent = HeaderBtn,
            })
            local Line = New("Frame", {
                Size = UDim2.new(1, -28, 0, 1), Position = UDim2.new(0, 14, 1, -1),
                BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0, Visible = isOpen, Parent = HeaderBtn,
            })

            local Body = New("Frame", {
                Size = UDim2.new(1, 0, 0, 0), BackgroundTransparency = 1, ClipsDescendants = true,
                LayoutOrder = 2, Parent = Frame,
            })
            local BodyList = New("UIListLayout", {
                Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder, Parent = Body,
            })
            New("UIPadding", {
                PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10),
                PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 10), Parent = Body,
            })

            local function targetHeight() return BodyList.AbsoluteContentSize.Y + 20 end
            Track(BodyList:GetPropertyChangedSignal("AbsoluteContentSize"):Connect(function()
                if isOpen then Body.Size = UDim2.new(1, 0, 0, targetHeight()) end
            end))

            local function setOpen(state)
                isOpen = state
                Chevron.Text = isOpen and "▴" or "▾"
                Line.Visible = isOpen
                Tween(Body, {Size = UDim2.new(1, 0, 0, isOpen and targetHeight() or 0)}, 0.25)
            end
            Track(HeaderBtn.Activated:Connect(function() setOpen(not isOpen) end))

            ---------------- ELEMEN ----------------
            function Section:AddLabel(text)
                local lbl = New("TextLabel", {
                    Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1, Text = text, TextColor3 = Theme.SubText,
                    Font = Enum.Font.Gotham, TextSize = 13, TextWrapped = true,
                    TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder(), Parent = Body,
                })
                return {Set = function(_, t) lbl.Text = t end}
            end

            local function makeButton(parent, text, callback, size)
                local btn = New("TextButton", {
                    Size = size or UDim2.new(1, 0, 0, 34), BackgroundColor3 = Theme.CardInner,
                    Text = text, TextColor3 = Theme.Text, Font = Enum.Font.GothamMedium, TextSize = 13,
                    AutoButtonColor = false, TextTruncate = Enum.TextTruncate.AtEnd, Parent = parent,
                }, {Corner(8), Stroke()})
                Track(btn.MouseEnter:Connect(function() Tween(btn, {BackgroundColor3 = Theme.Hover}, 0.12) end))
                Track(btn.MouseLeave:Connect(function() Tween(btn, {BackgroundColor3 = Theme.CardInner}, 0.12) end))
                Track(btn.Activated:Connect(function()
                    Tween(btn, {BackgroundColor3 = Theme.Selected}, 0.08)
                    task.delay(0.12, function() if btn.Parent then Tween(btn, {BackgroundColor3 = Theme.CardInner}, 0.12) end end)
                    if callback then task.spawn(callback) end
                end))
                return btn
            end

            function Section:AddButton(text, callback)
                local btn = makeButton(Body, text, callback)
                btn.LayoutOrder = nextOrder()
                return btn
            end

            function Section:AddButtonRow(list)
                local row = New("Frame", {
                    Size = UDim2.new(1, 0, 0, 34), BackgroundTransparency = 1,
                    LayoutOrder = nextOrder(), Parent = Body,
                }, {New("UIListLayout", {
                    FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                })})
                local n = #list
                for i, item in ipairs(list) do
                    local b = makeButton(row, item.Text, item.Callback,
                        UDim2.new(1 / n, -(8 * (n - 1)) / n, 1, 0))
                    b.LayoutOrder = i
                end
                return row
            end

            function Section:AddToggle(text, default, callback)
                local state = default and true or false
                local row = New("TextButton", {
                    Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Theme.CardInner, Text = "",
                    AutoButtonColor = false, LayoutOrder = nextOrder(), Parent = Body,
                }, {Corner(8), Stroke()})
                New("TextLabel", {
                    Size = UDim2.new(1, -64, 1, 0), Position = UDim2.new(0, 12, 0, 0),
                    BackgroundTransparency = 1, Text = text, TextColor3 = Theme.Text,
                    Font = Enum.Font.GothamMedium, TextSize = 13, TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd, Parent = row,
                })
                local sw = New("Frame", {
                    Size = UDim2.new(0, 38, 0, 20), AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.new(1, -10, 0.5, 0), BackgroundColor3 = Theme.Stroke, Parent = row,
                }, {Corner(10)})
                local knob = New("Frame", {
                    Size = UDim2.new(0, 14, 0, 14), Position = UDim2.new(0, 3, 0.5, -7),
                    BackgroundColor3 = Theme.Text, Parent = sw,
                }, {Corner(7)})

                local Toggle = {}
                local function render()
                    Tween(sw, {BackgroundColor3 = state and Theme.Accent or Theme.Stroke})
                    Tween(knob, {Position = state and UDim2.new(1, -17, 0.5, -7) or UDim2.new(0, 3, 0.5, -7)})
                end
                function Toggle:Set(v, silent)
                    state = v and true or false
                    render()
                    if callback and not silent then task.spawn(callback, state) end
                end
                function Toggle:Get() return state end
                Track(row.Activated:Connect(function() Toggle:Set(not state) end))
                render()
                return Toggle
            end

            -- kartu statistik 2 kolom (Balance, Plants, Eggs, Pet Inventory)
            function Section:AddStatGrid(stats)
                local grid = New("Frame", {
                    Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1, LayoutOrder = nextOrder(), Parent = Body,
                }, {New("UIGridLayout", {
                    CellSize = UDim2.new(0.5, -4, 0, 72), CellPadding = UDim2.new(0, 8, 0, 8),
                    SortOrder = Enum.SortOrder.LayoutOrder,
                })})
                local handles = {}
                for i, s in ipairs(stats) do
                    local card = New("Frame", {
                        BackgroundColor3 = Theme.CardInner, LayoutOrder = i, Parent = grid,
                    }, {Corner(10), Stroke()})
                    New("TextLabel", {
                        Size = UDim2.new(1, -30, 0, 16), Position = UDim2.new(0, 12, 0, 8),
                        BackgroundTransparency = 1, Text = s.Title, TextColor3 = Theme.SubText,
                        Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
                    })
                    New("Frame", {
                        Size = UDim2.new(0, 8, 0, 8), Position = UDim2.new(1, -18, 0, 12),
                        BackgroundColor3 = s.Dot or Theme.Purple, Parent = card,
                    }, {Corner(4)})
                    local value = New("TextLabel", {
                        Size = UDim2.new(1, -20, 0, 24), Position = UDim2.new(0, 12, 0, 25),
                        BackgroundTransparency = 1, Text = s.Value, TextColor3 = Theme.Text,
                        Font = Enum.Font.GothamBold, TextSize = 19, TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
                    })
                    local sub = New("TextLabel", {
                        Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 12, 0, 51),
                        BackgroundTransparency = 1, Text = s.Sub or "", TextColor3 = Theme.SubText,
                        Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                        TextTruncate = Enum.TextTruncate.AtEnd, Parent = card,
                    })
                    handles[s.Key or i] = {
                        Set = function(_, v, subText)
                            value.Text = v
                            if subText then sub.Text = subText end
                        end,
                    }
                end
                return handles
            end

            -- kartu info game & server (live: server count, FPS, ping)
            function Section:AddServerCard()
                local Card = New("Frame", {
                    Size = UDim2.new(1, 0, 0, 130), BackgroundColor3 = Theme.CardInner,
                    LayoutOrder = nextOrder(), Parent = Body,
                }, {Corner(10), Stroke()})

                New("ImageLabel", {
                    Size = UDim2.new(0, 54, 0, 54), Position = UDim2.new(0, 12, 0, 12),
                    BackgroundColor3 = Theme.Card,
                    Image = "rbxthumb://type=GameIcon&id=" .. tostring(game.GameId) .. "&w=150&h=150",
                    Parent = Card,
                }, {Corner(10)})
                New("TextLabel", {
                    Size = UDim2.new(1, -90, 0, 14), Position = UDim2.new(0, 78, 0, 12),
                    BackgroundTransparency = 1, Text = "ACTIVE EXPERIENCE & SERVER", TextColor3 = Theme.Accent,
                    Font = Enum.Font.GothamBold, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, Parent = Card,
                })
                local NameLabel = New("TextLabel", {
                    Size = UDim2.new(1, -90, 0, 22), Position = UDim2.new(0, 78, 0, 28),
                    BackgroundTransparency = 1, Text = "Loading...", TextColor3 = Theme.Text,
                    Font = Enum.Font.GothamBold, TextSize = 16, TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd, Parent = Card,
                })
                local ByLabel = New("TextLabel", {
                    Size = UDim2.new(1, -90, 0, 14), Position = UDim2.new(0, 78, 0, 52),
                    BackgroundTransparency = 1, Text = "", TextColor3 = Theme.SubText,
                    Font = Enum.Font.Gotham, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd, Parent = Card,
                })
                New("Frame", {
                    Size = UDim2.new(1, -24, 0, 1), Position = UDim2.new(0, 12, 0, 76),
                    BackgroundColor3 = Theme.Stroke, BorderSizePixel = 0, Parent = Card,
                })

                local jobId = game.JobId ~= "" and game.JobId or "N/A"
                New("TextLabel", {
                    Size = UDim2.new(0.5, -14, 0, 16), Position = UDim2.new(0, 12, 0, 84),
                    BackgroundTransparency = 1, Text = "Place: " .. tostring(game.PlaceId),
                    TextColor3 = Theme.SubText, Font = Enum.Font.Gotham, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = Card,
                })
                New("TextLabel", {
                    Size = UDim2.new(0.5, -14, 0, 16), Position = UDim2.new(0.5, 0, 0, 84),
                    BackgroundTransparency = 1, Text = "JobId: " .. string.sub(jobId, 1, 8) .. "...",
                    TextColor3 = Theme.SubText, Font = Enum.Font.Gotham, TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, Parent = Card,
                })
                local ServerLabel = New("TextLabel", {
                    Size = UDim2.new(0.5, -14, 0, 16), Position = UDim2.new(0, 12, 0, 106),
                    BackgroundTransparency = 1, Text = "Server: -", TextColor3 = Theme.Blue,
                    Font = Enum.Font.GothamMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd, Parent = Card,
                })
                New("Frame", {
                    Size = UDim2.new(0, 7, 0, 7), Position = UDim2.new(0.5, 0, 0, 111),
                    BackgroundColor3 = Theme.Green, Parent = Card,
                }, {Corner(4)})
                local PerfLabel = New("TextLabel", {
                    Size = UDim2.new(0.5, -22, 0, 16), Position = UDim2.new(0.5, 14, 0, 106),
                    BackgroundTransparency = 1, Text = "-- FPS · --ms", TextColor3 = Theme.Text,
                    Font = Enum.Font.GothamMedium, TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left,
                    TextTruncate = Enum.TextTruncate.AtEnd, Parent = Card,
                })

                -- info game (nama, pembuat, executor)
                local executor = "Unknown"
                pcall(function()
                    if identifyexecutor then executor = tostring((identifyexecutor())) end
                end)
                task.spawn(function()
                    local ok, info = pcall(function() return MarketplaceService:GetProductInfo(game.PlaceId) end)
                    if Card.Parent then
                        if ok and info then
                            NameLabel.Text = info.Name or "Unknown"
                            local creator = info.Creator and info.Creator.Name or "Unknown"
                            ByLabel.Text = "By " .. creator .. " · Executor: " .. executor
                        else
                            NameLabel.Text = "Unknown Experience"
                            ByLabel.Text = "Executor: " .. executor
                        end
                    end
                end)

                -- loop live: FPS, ping, jumlah pemain
                local frames = 0
                Track(RunService.RenderStepped:Connect(function() frames += 1 end))
                task.spawn(function()
                    while Gui.Parent and Card.Parent do
                        local fps = frames
                        frames = 0
                        local ping = 0
                        pcall(function()
                            ping = math.floor(StatsService.Network.ServerStatsItem["Data Ping"]:GetValue())
                        end)
                        PerfLabel.Text = fps .. " FPS · " .. ping .. "ms"
                        ServerLabel.Text = string.format("Server: %d/%d (v%d)",
                            #Players:GetPlayers(), Players.MaxPlayers, game.PlaceVersion)
                        task.wait(1)
                    end
                end)
                return Card
            end

            if isOpen then
                task.defer(function() Body.Size = UDim2.new(1, 0, 0, targetHeight()) end)
            end
            return Section
        end

        function Tab:Clear()
            for _, child in ipairs(Tab.Page:GetChildren()) do
                if child:IsA("GuiObject") then child:Destroy() end
            end
            Tab.Keywords = {string.lower(name)}
            sectionOrder = 0
            ApplySearch()
        end

        table.insert(Window.Tabs, Tab)
        Window.TabMap[name] = Tab
        if #Window.Tabs == 1 then Window:SelectTab(Tab) end
        UpdateEmpty()
        ApplySearch()
        return Tab
    end

    --------------------------------------------------------------
    -- SEARCH SIDEBAR (cari nama tab atau judul section)
    --------------------------------------------------------------
    Track(SearchInput:GetPropertyChangedSignal("Text"):Connect(ApplySearch))

    --------------------------------------------------------------
    -- TOMBOL FLOATING + TOGGLE UI
    --------------------------------------------------------------
    local Float = New("TextButton", {
        Name = "FloatButton", Size = UDim2.new(0, 46, 0, 46), Position = UDim2.new(0, 14, 0.4, 0),
        BackgroundColor3 = Theme.Accent, Text = "M", TextColor3 = Color3.new(1, 1, 1),
        Font = Enum.Font.GothamBold, TextSize = 20, AutoButtonColor = false, ZIndex = 30, Parent = Gui,
    }, {Corner(23), Stroke(Color3.new(1, 1, 1), 1)})
    local floatState = MakeDraggable(Float, Float)

    function Window:Toggle(visible)
        if visible == nil then visible = not Main.Visible end
        Main.Visible = visible
    end

    Track(Float.Activated:Connect(function()
        if not floatState.Moved then Window:Toggle() end
    end))
    Track(UIS.InputBegan:Connect(function(input, processed)
        if not processed and input.KeyCode == Enum.KeyCode.RightShift then Window:Toggle() end
    end))
    Track(MinBtn.Activated:Connect(function() Window:Toggle(false) end))

    function Window:Destroy()
        for _, c in ipairs(Connections) do pcall(function() c:Disconnect() end) end
        Gui:Destroy()
    end
    Track(CloseBtn.Activated:Connect(function() Window:Destroy() end))

    return Window
end

------------------------------------------------------------------
-- BUAT WINDOW KOSONG + DAFTARKAN KE GLOBAL
------------------------------------------------------------------
local env = (getgenv and getgenv()) or _G

-- kalau script dijalankan ulang, hapus UI lama dulu
if env.masterHub and env.masterHub.Window then
    pcall(function() env.masterHub.Window:Destroy() end)
end

local Window = Library:CreateWindow({
    Name = "masterHub",
    Title = "masterHub",
    Subtitle = "Grow A Garden - ...",
})

local hub = {
    Library = Library,
    Window = Window,
    Tabs = Window.TabMap, -- tab yang sudah dibuat, diakses lewat nama
    Ready = false,
}

-- tunggu UI siap; mengembalikan true kalau siap sebelum timeout (detik)
function hub:WaitReady(timeout)
    local waited = 0
    while not self.Ready and waited < (timeout or 30) do
        task.wait(0.1)
        waited += 0.1
    end
    return self.Ready
end

-- saat UI ditutup, tandai tidak siap dan bersihkan global
local baseDestroy = Window.Destroy
function Window:Destroy()
    hub.Ready = false
    if env.masterHub == hub then env.masterHub = nil end
    baseDestroy(self)
end

env.masterHub = hub
hub.Ready = true
Window:Notify("masterHub siap")

return hub
