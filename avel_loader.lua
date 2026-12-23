-- VEL_Simple.lua — AVEL build, ollie bench
-- gui: HAMUY // SCRIPT BY AVEL
-- script TIDAK nyentuh physics / humanoid / kamera — biar Evade & Roblox normal

local cfg = {
    save_file = "vel_savedpos.txt",
    esp = { max_distance = 1000 },
    raw_url = "https://raw.githubusercontent.com/RavellNVE/vel-evade/refs/heads/main/avel_loader.lua",
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local lp = Players.LocalPlayer

local state = {
    hotkeyH = false,
    esp = false,
    antilag = false,
    antiafk = false,
    unloaded = false,
}

local THEMES = {
    { name = "Default", bg = Color3.fromRGB(16,16,20), accent = Color3.fromRGB(0,200,140), text = Color3.fromRGB(230,230,235), sub = Color3.fromRGB(115,115,125), stroke = Color3.fromRGB(45,45,55), row = Color3.fromRGB(22,22,28), rowOn = Color3.fromRGB(0,195,135), rowOff = Color3.fromRGB(55,55,65), tab = Color3.fromRGB(28,28,36), tabText = Color3.fromRGB(210,210,220) },
    { name = "Green",   bg = Color3.fromRGB(10,24,16), accent = Color3.fromRGB(50,255,120), text = Color3.fromRGB(220,255,220), sub = Color3.fromRGB(100,160,110), stroke = Color3.fromRGB(30,70,40), row = Color3.fromRGB(16,34,22), rowOn = Color3.fromRGB(50,220,100), rowOff = Color3.fromRGB(40,60,45), tab = Color3.fromRGB(20,40,26), tabText = Color3.fromRGB(200,255,200) },
    { name = "Blue",    bg = Color3.fromRGB(12,16,28), accent = Color3.fromRGB(80,160,255), text = Color3.fromRGB(220,230,255), sub = Color3.fromRGB(100,120,160), stroke = Color3.fromRGB(30,45,80), row = Color3.fromRGB(18,24,40), rowOn = Color3.fromRGB(70,150,240), rowOff = Color3.fromRGB(40,50,70), tab = Color3.fromRGB(22,30,50), tabText = Color3.fromRGB(200,220,255) },
    { name = "Red",     bg = Color3.fromRGB(24,10,12), accent = Color3.fromRGB(255,70,70),  text = Color3.fromRGB(255,220,220), sub = Color3.fromRGB(160,100,100), stroke = Color3.fromRGB(80,30,30), row = Color3.fromRGB(36,14,18), rowOn = Color3.fromRGB(230,60,60), rowOff = Color3.fromRGB(70,40,45), tab = Color3.fromRGB(44,18,22), tabText = Color3.fromRGB(255,200,200) },
    { name = "Purple",  bg = Color3.fromRGB(18,10,28), accent = Color3.fromRGB(180,80,255), text = Color3.fromRGB(235,220,255), sub = Color3.fromRGB(130,100,160), stroke = Color3.fromRGB(60,30,80), row = Color3.fromRGB(26,16,40), rowOn = Color3.fromRGB(160,70,240), rowOff = Color3.fromRGB(55,40,70), tab = Color3.fromRGB(30,18,48), tabText = Color3.fromRGB(220,200,255) },
    { name = "Yellow",  bg = Color3.fromRGB(24,22,10), accent = Color3.fromRGB(255,220,60), text = Color3.fromRGB(255,250,220), sub = Color3.fromRGB(160,150,100), stroke = Color3.fromRGB(80,70,30), row = Color3.fromRGB(34,30,16), rowOn = Color3.fromRGB(230,200,50), rowOff = Color3.fromRGB(70,60,40), tab = Color3.fromRGB(40,36,18), tabText = Color3.fromRGB(255,245,200) },
}

local currentTheme = THEMES[1]
local themeRefs = { sideButtons = {}, rows = {} }

-- ================= SAVE POS + AUTO NOCLIP =================
local savedPosition = nil

local function persistSave()
    if not writefile or not savedPosition then return end
    local p = savedPosition.Position
    pcall(function() writefile(cfg.save_file, string.format("%f|%f|%f", p.X, p.Y, p.Z)) end)
end

local function loadPersisted()
    if not (isfile and readfile) then return end
    local ok, exists = pcall(isfile, cfg.save_file)
    if not ok or not exists then return end
    local ok2, content = pcall(readfile, cfg.save_file)
    if not ok2 or not content then return end
    local x, y, z = content:match("([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)")
    if x then
        savedPosition = CFrame.new(tonumber(x), tonumber(y), tonumber(z))
        print("[HAMUY] loaded saved pos from file")
    end
end

local function tempNoclip(seconds)
    local char = lp.Character
    if not char then return end
    for _, p in ipairs(char:GetDescendants()) do
        if p:IsA("BasePart") then p.CanCollide = false end
    end
    task.delay(seconds or 1.0, function()
        local c = lp.Character
        if not c then return end
        for _, p in ipairs(c:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = true end
        end
    end)
end

local function savePosition()
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    savedPosition = hrp.CFrame
    persistSave()
    print("[HAMUY] saved pos", tostring(hrp.Position))
end

local function gotoPosition()
    if not savedPosition then warn("[HAMUY] no saved pos") return end
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    hrp.CFrame = savedPosition
    tempNoclip(1.0)
    print("[HAMUY] teleported to saved pos")
end

-- ================= ESP =================
local function isDown(player)
    local char = player.Character
    if not char then return false end
    local hum = char:FindFirstChildOfClass("Humanoid")
    if not hum then return false end
    if hum.Health <= 0 then return false end
    for _, a in ipairs({"Knocked", "Downed", "Ragdoll", "IsDown", "Stunned", "Incapped"}) do
        local ok, v = pcall(function() return char:GetAttribute(a) or hum:GetAttribute(a) end)
        if ok and v == true then return true end
    end
    if hum.PlatformStand then return true end
    if hum.MaxHealth > 0 and hum.Health < hum.MaxHealth * 0.5 then return true end
    return false
end

local espConn = nil

local function updateLabel(p, bb)
    local tl = bb:FindFirstChild("HAMUY_Name")
    if not tl then return end
    local down = isDown(p)
    local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    local dist = ""
    if myHrp and hrp then
        local d = math.floor((hrp.Position - myHrp.Position).Magnitude)
        if d <= cfg.esp.max_distance then dist = string.format(" [%d]", d) end
    end
    if down then
        tl.Text = p.Name .. " [DOWN]" .. dist
        tl.TextColor3 = Color3.fromRGB(255, 60, 60)
    else
        tl.Text = p.Name .. dist
        tl.TextColor3 = Color3.fromRGB(255, 255, 255)
    end
end

local function setESP(v)
    state.esp = v
    if v then
        if espConn then return end
        espConn = RunService.RenderStepped:Connect(function()
            if state.unloaded then return end
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= lp and p.Character then
                    local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        local bb = hrp:FindFirstChild("HAMUY_ESP")
                        if not bb then
                            bb = Instance.new("BillboardGui")
                            bb.Name = "HAMUY_ESP"
                            bb.Size = UDim2.new(0, 160, 0, 34)
                            bb.Adornee = hrp
                            bb.AlwaysOnTop = true
                            bb.Parent = hrp
                            local tl = Instance.new("TextLabel")
                            tl.Name = "HAMUY_Name"
                            tl.Size = UDim2.new(1, 0, 1, 0)
                            tl.BackgroundTransparency = 1
                            tl.TextStrokeTransparency = 0
                            tl.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
                            tl.Font = Enum.Font.GothamBold
                            tl.TextSize = 13
                            tl.Text = p.Name
                            tl.TextColor3 = Color3.fromRGB(255, 255, 255)
                            tl.Parent = bb
                        end
                        updateLabel(p, bb)
                    end
                end
            end
        end)
    elseif espConn then
        espConn:Disconnect()
        espConn = nil
        for _, p in ipairs(Players:GetPlayers()) do
            local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            local bb = hrp and hrp:FindFirstChild("HAMUY_ESP")
            if bb then bb:Destroy() end
        end
    end
end

-- ================= ANTI LAG =================
local antiLagSaved = { quality = nil, effects = {}, hiddenGui = {}, highlights = {}, terrain = {} }

local function setAntiLag(v)
    state.antilag = v
    if v then
        pcall(function()
            local s = settings()
            antiLagSaved.quality = s.Rendering.QualityLevel
            s.Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        pcall(function()
            Lighting.GlobalShadows = false
            for _, d in ipairs(Lighting:GetDescendants()) do
                if d:IsA("SunRaysEffect") or d:IsA("BloomEffect") or d:IsA("BlurEffect") then
                    d.Enabled = false
                end
            end
        end)
        for _, d in ipairs(workspace:GetDescendants()) do
            if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Fire")
            or d:IsA("Sparkles") or d:IsA("PointLight") or d:IsA("SpotLight")
            or d:IsA("SurfaceLight") or d:IsA("Beam") then
                antiLagSaved.effects[d] = d.Enabled
                pcall(function() d.Enabled = false end)
            end
            if d:IsA("Highlight") then
                antiLagSaved.highlights[d] = d.Enabled
                d.Enabled = false
            end
            if d:IsA("BillboardGui") and d.Name ~= "HAMUY_ESP" then
                antiLagSaved.hiddenGui[d] = d.Enabled
                d.Enabled = false
            end
        end
        pcall(function()
            local t = workspace.Terrain
            antiLagSaved.terrain.WaterWaveSize = t.WaterWaveSize
            antiLagSaved.terrain.WaterWaveSpeed = t.WaterWaveSpeed
            antiLagSaved.terrain.WaterReflectance = t.WaterReflectance
            antiLagSaved.terrain.WaterTransparency = t.WaterTransparency
            t.WaterWaveSize = 0
            t.WaterWaveSpeed = 0
            t.WaterReflectance = 0
            t.WaterTransparency = 1
        end)
    else
        pcall(function()
            local s = settings()
            if antiLagSaved.quality then s.Rendering.QualityLevel = antiLagSaved.quality end
        end)
        pcall(function()
            Lighting.GlobalShadows = true
            for _, d in ipairs(Lighting:GetDescendants()) do
                if d:IsA("SunRaysEffect") or d:IsA("BloomEffect") or d:IsA("BlurEffect") then d.Enabled = true end
            end
        end)
        for d, saved in pairs(antiLagSaved.effects) do
            if d and d.Parent then pcall(function() d.Enabled = saved end) end
        end
        antiLagSaved.effects = {}
        for d, saved in pairs(antiLagSaved.highlights) do
            if d and d.Parent then pcall(function() d.Enabled = saved end) end
        end
        antiLagSaved.highlights = {}
        for d, saved in pairs(antiLagSaved.hiddenGui) do
            if d and d.Parent then pcall(function() d.Enabled = saved end) end
        end
        antiLagSaved.hiddenGui = {}
        pcall(function()
            local t = workspace.Terrain
            if antiLagSaved.terrain.WaterWaveSize then t.WaterWaveSize = antiLagSaved.terrain.WaterWaveSize end
            if antiLagSaved.terrain.WaterWaveSpeed then t.WaterWaveSpeed = antiLagSaved.terrain.WaterWaveSpeed end
            if antiLagSaved.terrain.WaterReflectance then t.WaterReflectance = antiLagSaved.terrain.WaterReflectance end
            if antiLagSaved.terrain.WaterTransparency then t.WaterTransparency = antiLagSaved.terrain.WaterTransparency end
        end)
    end
end

-- ================= ANTI AFK =================
local afkConn = nil
local function setAntiAFK(v)
    state.antiafk = v
    if v then
        if afkConn then return end
        pcall(function()
            local vu = game:GetService("VirtualUser")
            afkConn = lp.Idled:Connect(function()
                if state.unloaded then return end
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end)
        end)
    elseif afkConn then
        afkConn:Disconnect()
        afkConn = nil
    end
end

-- ================= DRAG =================
local function makeDraggable(target, handle)
    handle = handle or target
    local dragging, dragStart, startPos
    handle.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = target.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then dragging = false end
            end)
        end
    end)
    handle.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)
end

-- ================= THEME APPLIER =================
local function applyTheme(theme)
    currentTheme = theme
    local r = themeRefs
    if r.panel then r.panel.BackgroundColor3 = theme.bg end
    if r.panelStroke then r.panelStroke.Color = theme.stroke end
    if r.title then r.title.TextColor3 = theme.text end
    if r.sub then r.sub.TextColor3 = theme.sub end
    if r.divider then r.divider.BackgroundColor3 = theme.stroke end
    if r.closeBtn then r.closeBtn.BackgroundColor3 = theme.tab end
    if r.openBtn then r.openBtn.BackgroundColor3 = theme.bg end
    if r.openBtnStroke then r.openBtnStroke.Color = theme.accent end
    if r.hBtn then r.hBtn.BackgroundColor3 = theme.bg end
    if r.hBtnStroke then r.hBtnStroke.Color = theme.accent end
    for _, item in ipairs(r.sideButtons) do
        item.btn.BackgroundColor3 = theme.tab
        item.btn.TextColor3 = theme.tabText
        if item.ind then item.ind.BackgroundColor3 = theme.accent end
    end
    for _, item in ipairs(r.rows) do
        item.frame.BackgroundColor3 = theme.row
        item.label.TextColor3 = theme.text
        if item.sw then
            local on = item.swState and item.swState()
            item.sw.BackgroundColor3 = on and theme.rowOn or theme.rowOff
        end
    end
end

-- ================= GUI =================
local gui = Instance.new("ScreenGui")
gui.Name = "HAMUY_UI"
gui.ResetOnSpawn = false
gui.Parent = lp:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 360, 0, 260)
panel.Position = UDim2.new(0, 30, 0, 60)
panel.BackgroundColor3 = THEMES[1].bg
panel.BackgroundTransparency = 0.12
panel.BorderSizePixel = 0
panel.Parent = gui
themeRefs.panel = panel
local pc = Instance.new("UICorner") pc.CornerRadius = UDim.new(0, 8) pc.Parent = panel
local ps = Instance.new("UIStroke") ps.Color = THEMES[1].stroke ps.Thickness = 1 ps.Parent = panel
themeRefs.panelStroke = ps

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -100, 0, 26)
title.Position = UDim2.new(0, 16, 0, 8)
title.BackgroundTransparency = 1
title.Text = "HAMUY"
title.TextColor3 = THEMES[1].text
title.Font = Enum.Font.GothamMedium
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel
themeRefs.title = title

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1, -100, 0, 14)
sub.Position = UDim2.new(0, 16, 0, 26)
sub.BackgroundTransparency = 1
sub.Text = "SCRIPT BY AVEL"
sub.TextColor3 = THEMES[1].sub
sub.Font = Enum.Font.Code
sub.TextSize = 9
sub.TextXAlignment = Enum.TextXAlignment.Left
sub.Parent = panel
themeRefs.sub = sub

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 24, 0, 24)
closeBtn.Position = UDim2.new(1, -32, 0, 8)
closeBtn.BackgroundColor3 = THEMES[1].tab
closeBtn.Text = "−"
closeBtn.TextColor3 = Color3.fromRGB(220, 220, 225)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 16
closeBtn.Parent = panel
local cbc = Instance.new("UICorner") cbc.CornerRadius = UDim.new(0, 5) cbc.Parent = closeBtn
themeRefs.closeBtn = closeBtn

local unloadBtn = Instance.new("TextButton")
unloadBtn.Size = UDim2.new(0, 24, 0, 24)
unloadBtn.Position = UDim2.new(1, -62, 0, 8)
unloadBtn.BackgroundColor3 = Color3.fromRGB(60, 16, 16)
unloadBtn.Text = "×"
unloadBtn.TextColor3 = Color3.fromRGB(255, 180, 180)
unloadBtn.Font = Enum.Font.GothamBold
unloadBtn.TextSize = 18
unloadBtn.Parent = panel
local ubc = Instance.new("UICorner") ubc.CornerRadius = UDim.new(0, 5) ubc.Parent = unloadBtn

local div = Instance.new("Frame")
div.Size = UDim2.new(1, -32, 0, 1)
div.Position = UDim2.new(0, 16, 0, 44)
div.BackgroundColor3 = THEMES[1].stroke
div.BorderSizePixel = 0
div.Parent = panel
themeRefs.divider = div

local sidebar = Instance.new("Frame")
sidebar.Size = UDim2.new(0, 110, 1, -56)
sidebar.Position = UDim2.new(0, 16, 0, 52)
sidebar.BackgroundTransparency = 1
sidebar.Parent = panel

local content = Instance.new("Frame")
content.Size = UDim2.new(1, -146, 1, -56)
content.Position = UDim2.new(0, 132, 0, 52)
content.BackgroundTransparency = 1
content.Parent = panel

local hBtn = nil

local categoryData = {
    { name = "Checkpoint", items = {
        { label = "Save Pos",     kind = "button", fn = function() savePosition() end },
        { label = "Go Saved Pos", kind = "button", fn = function() gotoPosition() end },
        { label = "Hotkey H",     kind = "toggle", stateKey = "hotkeyH", on = function(v)
            state.hotkeyH = v
            if hBtn then hBtn.Visible = v end
        end },
    }},
    { name = "Visual", items = {
        { label = "ESP", kind = "toggle", stateKey = "esp", on = function(v) setESP(v) end },
    }},
    { name = "Misc", items = {
        { label = "Anti Lag", kind = "toggle", stateKey = "antilag", on = function(v) setAntiLag(v) end },
        { label = "Anti AFK", kind = "toggle", stateKey = "antiafk", on = function(v) setAntiAFK(v) end },
    }},
    { name = "Theme", items = (function()
        local out = {}
        for _, t in ipairs(THEMES) do
            table.insert(out, {
                label = "Theme: " .. t.name,
                kind = "button",
                fn = function()
                    applyTheme(t)
                    print("[HAMUY] theme:", t.name)
                end,
            })
        end
        return out
    end)() },
}

local sideButtons = {}
local rowRefs = {}

local function renderCategory(idx)
    for _, c in ipairs(content:GetChildren()) do c:Destroy() end
    rowRefs = {}
    for i, b in ipairs(sideButtons) do
        b.BackgroundTransparency = (i == idx) and 0 or 1
        local indicator = b:FindFirstChild("Indicator")
        if indicator then indicator.Visible = (i == idx) end
    end
    local cat = categoryData[idx]
    if not cat then return end
    for i, item in ipairs(cat.items) do
        local r = Instance.new("Frame")
        r.Size = UDim2.new(1, -8, 0, 28)
        r.Position = UDim2.new(0, 0, 0, (i - 1) * 31)
        r.BackgroundColor3 = currentTheme.row
        r.BackgroundTransparency = 0.25
        r.BorderSizePixel = 0
        r.Parent = content
        local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 6) rc.Parent = r

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, item.kind == "toggle" and -56 or -16, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = item.label
        lbl.TextColor3 = currentTheme.text
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = r

        local rowEntry = { frame = r, label = lbl }

        if item.kind == "toggle" then
            local sw = Instance.new("TextButton")
            sw.Size = UDim2.new(0, 34, 0, 17)
            sw.Position = UDim2.new(1, -42, 0.5, -8.5)
            sw.BackgroundColor3 = currentTheme.rowOff
            sw.Text = ""
            sw.AutoButtonColor = false
            sw.Parent = r
            local swc = Instance.new("UICorner") swc.CornerRadius = UDim.new(1, 0) swc.Parent = sw
            local knob = Instance.new("Frame")
            knob.Size = UDim2.new(0, 13, 0, 13)
            knob.Position = UDim2.new(0, 2, 0.5, -6.5)
            knob.BackgroundColor3 = Color3.fromRGB(235, 235, 240)
            knob.BorderSizePixel = 0
            knob.Parent = sw
            local kc = Instance.new("UICorner") kc.CornerRadius = UDim.new(1, 0) kc.Parent = knob
            local st = false
            local function set(v)
                st = v
                sw.BackgroundColor3 = st and currentTheme.rowOn or currentTheme.rowOff
                knob.Position = st and UDim2.new(1, -15, 0.5, -6.5) or UDim2.new(0, 2, 0.5, -6.5)
            end
            sw.MouseButton1Click:Connect(function()
                set(not st)
                if item.on then item.on(st) end
            end)
            local initial = item.default
            if item.stateKey and state[item.stateKey] ~= nil then
                initial = state[item.stateKey]
            end
            if initial then set(true) end
            rowEntry.sw = sw
            rowEntry.swState = function() return st end
        else
            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(1, 0, 1, 0)
            btn.BackgroundTransparency = 1
            btn.Text = ""
            btn.Parent = r
            btn.MouseButton1Click:Connect(function()
                if item.fn then item.fn() end
            end)
        end
        table.insert(rowRefs, rowEntry)
    end
    themeRefs.rows = rowRefs
    applyTheme(currentTheme)
end

for i, cat in ipairs(categoryData) do
    local sb = Instance.new("TextButton")
    sb.Size = UDim2.new(1, -4, 0, 30)
    sb.Position = UDim2.new(0, 0, 0, (i - 1) * 34)
    sb.BackgroundColor3 = currentTheme.tab
    sb.BackgroundTransparency = 1
    sb.Text = "    " .. cat.name
    sb.TextColor3 = currentTheme.tabText
    sb.Font = Enum.Font.Gotham
    sb.TextSize = 11
    sb.TextXAlignment = Enum.TextXAlignment.Left
    sb.Parent = sidebar
    local sbc = Instance.new("UICorner") sbc.CornerRadius = UDim.new(0, 5) sbc.Parent = sb
    local ind = Instance.new("Frame")
    ind.Name = "Indicator"
    ind.Size = UDim2.new(0, 2, 0, 16)
    ind.Position = UDim2.new(0, 2, 0.5, -8)
    ind.BackgroundColor3 = currentTheme.accent
    ind.BorderSizePixel = 0
    ind.Visible = false
    ind.Parent = sb
    sb.MouseButton1Click:Connect(function() renderCategory(i) end)
    table.insert(sideButtons, sb)
    table.insert(themeRefs.sideButtons, { btn = sb, ind = ind })
end

renderCategory(1)

local openBtn = Instance.new("TextButton")
openBtn.Size = UDim2.new(0, 44, 0, 44)
openBtn.Position = UDim2.new(0, 30, 0, 60)
openBtn.BackgroundColor3 = currentTheme.bg
openBtn.Text = "VEL"
openBtn.TextColor3 = currentTheme.accent
openBtn.Font = Enum.Font.GothamBold
openBtn.TextSize = 12
openBtn.Visible = false
openBtn.Parent = gui
local obc = Instance.new("UICorner") obc.CornerRadius = UDim.new(1, 0) obc.Parent = openBtn
local obs = Instance.new("UIStroke") obs.Color = currentTheme.accent obs.Parent = openBtn
themeRefs.openBtn = openBtn
themeRefs.openBtnStroke = obs

hBtn = Instance.new("TextButton")
hBtn.Name = "HotkeyH"
hBtn.Size = UDim2.new(0, 44, 0, 44)
hBtn.Position = UDim2.new(0, 82, 0, 60)
hBtn.BackgroundColor3 = currentTheme.bg
hBtn.Text = "H"
hBtn.TextColor3 = currentTheme.accent
hBtn.Font = Enum.Font.GothamBold
hBtn.TextSize = 16
hBtn.Active = true
hBtn.Visible = false
hBtn.Parent = gui
local hbc = Instance.new("UICorner") hbc.CornerRadius = UDim.new(1, 0) hbc.Parent = hBtn
local hbs = Instance.new("UIStroke") hbs.Color = currentTheme.accent hbs.Thickness = 1 hbs.Parent = hBtn
themeRefs.hBtn = hBtn
themeRefs.hBtnStroke = hbs

makeDraggable(panel, title)
makeDraggable(openBtn)
makeDraggable(hBtn)

hBtn.MouseButton1Click:Connect(function() gotoPosition() end)

UIS.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if not state.hotkeyH then return end
    if input.KeyCode == Enum.KeyCode.H then gotoPosition() end
end)

closeBtn.MouseButton1Click:Connect(function()
    panel.Visible = false
    openBtn.Visible = true
end)
openBtn.MouseButton1Click:Connect(function()
    panel.Visible = true
    openBtn.Visible = false
end)

-- ================= UNLOAD =================
local function unloadScript()
    if state.unloaded then return end
    state.unloaded = true
    print("[HAMUY] unloading script...")

    pcall(setESP, false)
    pcall(setAntiLag, false)
    pcall(setAntiAFK, false)
    if espConn then pcall(function() espConn:Disconnect() end) espConn = nil end
    if afkConn then pcall(function() afkConn:Disconnect() end) afkConn = nil end

    pcall(function() gui:Destroy() end)
    for _, p in ipairs(Players:GetPlayers()) do
        local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
        local bb = hrp and hrp:FindFirstChild("HAMUY_ESP")
        if bb then bb:Destroy() end
    end

    print("[HAMUY] script unloaded.")
end

unloadBtn.MouseButton1Click:Connect(unloadScript)

loadPersisted()

-- auto reload setelah teleport
pcall(function()
    queue_on_teleport(string.format([[loadstring(game:HttpGet("%s?t=" .. os.time()))()]], cfg.raw_url))
end)
pcall(function()
    if syn and syn.queue_on_teleport then
        syn.queue_on_teleport(string.format([[loadstring(game:HttpGet("%s?t=" .. os.time()))()]], cfg.raw_url))
    end
end)

print("[HAMUY] loaded — SCRIPT BY AVEL")
