-- VEL_Simple.lua — AVEL build, ollie bench
-- simple: save pos, go pos, hotkey H, ESP, anti lag, anti afk

local cfg = {
    save_file = "vel_savedpos.txt",
    esp = { max_distance = 1000 },
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local Lighting = game:GetService("Lighting")
local lp = Players.LocalPlayer

-- ================= STATE =================
local state = {
    hotkeyH = false,
    esp = false,
    antilag = false,
    antiafk = false,
}

-- ================= SAVE POS (1 slot) =================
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
        print("[VEL] loaded saved pos from file")
    end
end

local function savePosition()
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    savedPosition = hrp.CFrame
    persistSave()
    print("[VEL] saved pos", tostring(hrp.Position))
end

local function gotoPosition()
    if not savedPosition then warn("[VEL] no saved pos") return end
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    hrp.CFrame = savedPosition
    print("[VEL] teleported to saved pos")
end

-- ================= ESP (putih hidup, merah down) =================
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
    local tl = bb:FindFirstChild("VEL_Name")
    if not tl then return end
    local down = isDown(p)
    local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    local dist = ""
    if myHrp and hrp then
        local d = math.floor((hrp.Position - myHrp.Position).Magnitude)
        if d <= cfg.esp.max_distance then
            dist = string.format(" [%d]", d)
        end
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
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= lp and p.Character then
                    local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        local bb = hrp:FindFirstChild("VEL_ESP")
                        if not bb then
                            bb = Instance.new("BillboardGui")
                            bb.Name = "VEL_ESP"
                            bb.Size = UDim2.new(0, 160, 0, 34)
                            bb.Adornee = hrp
                            bb.AlwaysOnTop = true
                            bb.Parent = hrp
                            local tl = Instance.new("TextLabel")
                            tl.Name = "VEL_Name"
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
            local bb = hrp and hrp:FindFirstChild("VEL_ESP")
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
            if d:IsA("BillboardGui") and d.Name ~= "VEL_ESP" then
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
        print("[VEL] anti lag ON")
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
        print("[VEL] anti lag OFF")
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

-- ================= GUI =================
local gui = Instance.new("ScreenGui")
gui.Name = "VEL_UI"
gui.ResetOnSpawn = false
gui.Parent = lp:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 360, 0, 200)
panel.Position = UDim2.new(0, 30, 0, 60)
panel.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
panel.BackgroundTransparency = 0.12
panel.BorderSizePixel = 0
panel.Parent = gui
local pc = Instance.new("UICorner") pc.CornerRadius = UDim.new(0, 8) pc.Parent = panel
local ps = Instance.new("UIStroke") ps.Color = Color3.fromRGB(45, 45, 55) ps.Thickness = 1 ps.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -70, 0, 26)
title.Position = UDim2.new(0, 16, 0, 8)
title.BackgroundTransparency = 1
title.Text = "VEL // AVEL"
title.TextColor3 = Color3.fromRGB(230, 230, 235)
title.Font = Enum.Font.GothamMedium
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1, -70, 0, 14)
sub.Position = UDim2.new(0, 16, 0, 26)
sub.BackgroundTransparency = 1
sub.Text = "EVADE"
sub.TextColor3 = Color3.fromRGB(115, 115, 125)
sub.Font = Enum.Font.Code
sub.TextSize = 9
sub.TextXAlignment = Enum.TextXAlignment.Left
sub.Parent = panel

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 24, 0, 24)
closeBtn.Position = UDim2.new(1, -32, 0, 8)
closeBtn.BackgroundColor3 = Color3.fromRGB(26, 26, 32)
closeBtn.Text = "−"
closeBtn.TextColor3 = Color3.fromRGB(220, 220, 225)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 16
closeBtn.Parent = panel
local cbc = Instance.new("UICorner") cbc.CornerRadius = UDim.new(0, 5) cbc.Parent = closeBtn

local div = Instance.new("Frame")
div.Size = UDim2.new(1, -32, 0, 1)
div.Position = UDim2.new(0, 16, 0, 44)
div.BackgroundColor3 = Color3.fromRGB(38, 38, 46)
div.BorderSizePixel = 0
div.Parent = panel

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
        { label = "Hotkey H",     kind = "toggle", on = function(v)
            state.hotkeyH = v
            if hBtn then hBtn.Visible = v end
        end },
    }},
    { name = "Visual", items = {
        { label = "ESP", kind = "toggle", on = function(v) setESP(v) end },
    }},
    { name = "Misc", items = {
        { label = "Anti Lag", kind = "toggle", on = function(v) setAntiLag(v) end },
        { label = "Anti AFK", kind = "toggle", on = function(v) setAntiAFK(v) end },
    }},
}

local sideButtons = {}
local function renderCategory(idx)
    for _, c in ipairs(content:GetChildren()) do c:Destroy() end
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
        r.BackgroundColor3 = Color3.fromRGB(22, 22, 28)
        r.BackgroundTransparency = 0.25
        r.BorderSizePixel = 0
        r.Parent = content
        local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 6) rc.Parent = r

        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, item.kind == "toggle" and -56 or -16, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = item.label
        lbl.TextColor3 = Color3.fromRGB(215, 215, 225)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 11
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = r

        if item.kind == "toggle" then
            local sw = Instance.new("TextButton")
            sw.Size = UDim2.new(0, 34, 0, 17)
            sw.Position = UDim2.new(1, -42, 0.5, -8.5)
            sw.BackgroundColor3 = Color3.fromRGB(55, 55, 65)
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
                sw.BackgroundColor3 = st and Color3.fromRGB(0, 195, 135) or Color3.fromRGB(55, 55, 65)
                knob.Position = st and UDim2.new(1, -15, 0.5, -6.5) or UDim2.new(0, 2, 0.5, -6.5)
            end
            sw.MouseButton1Click:Connect(function()
                set(not st)
                if item.on then item.on(st) end
            end)
            if item.default then set(true) end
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
    end
end

for i, cat in ipairs(categoryData) do
    local sb = Instance.new("TextButton")
    sb.Size = UDim2.new(1, -4, 0, 30)
    sb.Position = UDim2.new(0, 0, 0, (i - 1) * 34)
    sb.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
    sb.BackgroundTransparency = 1
    sb.Text = "    " .. cat.name
    sb.TextColor3 = Color3.fromRGB(210, 210, 220)
    sb.Font = Enum.Font.Gotham
    sb.TextSize = 11
    sb.TextXAlignment = Enum.TextXAlignment.Left
    sb.Parent = sidebar
    local sbc = Instance.new("UICorner") sbc.CornerRadius = UDim.new(0, 5) sbc.Parent = sb
    local ind = Instance.new("Frame")
    ind.Name = "Indicator"
    ind.Size = UDim2.new(0, 2, 0, 16)
    ind.Position = UDim2.new(0, 2, 0.5, -8)
    ind.BackgroundColor3 = Color3.fromRGB(0, 200, 140)
    ind.BorderSizePixel = 0
    ind.Visible = false
    ind.Parent = sb
    sb.MouseButton1Click:Connect(function() renderCategory(i) end)
    table.insert(sideButtons, sb)
end

renderCategory(1)

local openBtn = Instance.new("TextButton")
openBtn.Size = UDim2.new(0, 44, 0, 44)
openBtn.Position = UDim2.new(0, 30, 0, 60)
openBtn.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
openBtn.Text = "VEL"
openBtn.TextColor3 = Color3.fromRGB(0, 255, 180)
openBtn.Font = Enum.Font.GothamBold
openBtn.TextSize = 12
openBtn.Visible = false
openBtn.Parent = gui
local obc = Instance.new("UICorner") obc.CornerRadius = UDim.new(1, 0) obc.Parent = openBtn
local obs = Instance.new("UIStroke") obs.Color = Color3.fromRGB(0, 200, 140) obs.Parent = openBtn

hBtn = Instance.new("TextButton")
hBtn.Name = "HotkeyH"
hBtn.Size = UDim2.new(0, 44, 0, 44)
hBtn.Position = UDim2.new(0, 82, 0, 60)
hBtn.BackgroundColor3 = Color3.fromRGB(16, 16, 20)
hBtn.Text = "H"
hBtn.TextColor3 = Color3.fromRGB(0, 255, 180)
hBtn.Font = Enum.Font.GothamBold
hBtn.TextSize = 16
hBtn.Active = true
hBtn.Visible = false
hBtn.Parent = gui
local hbc = Instance.new("UICorner") hbc.CornerRadius = UDim.new(1, 0) hbc.Parent = hBtn
local hbs = Instance.new("UIStroke") hbs.Color = Color3.fromRGB(0, 200, 140) hbs.Thickness = 1 hbs.Parent = hBtn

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

loadPersisted()

print("[VEL] simple loaded — EVADE")
