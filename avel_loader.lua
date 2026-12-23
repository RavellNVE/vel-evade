-- VEL_Simple.lua — AVEL build, ollie bench
-- gui: HAMUY // SCRIPT BY AVEL
-- fix: slide BodyVelocity horizontal aman, walk 16 normal, camera reset

local cfg = {
    save_file = "vel_savedpos.txt",
    esp = { max_distance = 1000 },
    movement = { walk = 16, jump = 50, jump_height = 7.2 },
    gravity = 196.2,
    slide = { speed = 22, keep = true },
    bhop = { jump = 50, max_speed = 18 },
    fly_speed = 60,
    autorejoin = { enabled = true, delay = 4, max = 8 },
    raw_url = "https://raw.githubusercontent.com/RavellNVE/vel-evade/refs/heads/main/avel_loader.lua",
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local lp = Players.LocalPlayer

local state = {
    hotkeyH = false,
    esp = false,
    antilag = false,
    antiafk = false,
    bypass = true,
    antikick = true,
    autorejoin = true,
    fly = false,
    noclip = false,
    slide = false,
    slideBtnShown = false,
    bhop = false,
    bhopBtnShown = false,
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

-- ================= NORMAL JUMP + CAMERA + GRAVITY =================
local function applyNormalGravity()
    pcall(function()
        if workspace.Gravity ~= cfg.gravity then
            workspace.Gravity = cfg.gravity
        end
    end)
end

local function applyNormalCamera()
    local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    local cam = workspace.CurrentCamera
    if not hum or not cam then return end
    pcall(function()
        if hum.CameraOffset ~= Vector3.new(0, 0, 0) then
            hum.CameraOffset = Vector3.new(0, 0, 0)
        end
        if cam.CameraType == Enum.CameraType.Scriptable then
            cam.CameraType = Enum.CameraType.Custom
        end
        if cam.CameraSubject ~= hum then
            cam.CameraSubject = hum
        end
        if cam.CameraType ~= Enum.CameraType.Custom then
            cam.CameraType = Enum.CameraType.Custom
        end
    end)
end

local function watchJumpProps()
    local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    if hum:GetAttribute("HAMUY_Watch") then return end
    hum:SetAttribute("HAMUY_Watch", true)

    hum:GetPropertyChangedSignal("JumpPower"):Connect(function()
        if state.fly or state.bhop then return end
        if hum.JumpPower ~= cfg.movement.jump then
            pcall(function() hum.JumpPower = cfg.movement.jump end)
        end
    end)
    hum:GetPropertyChangedSignal("JumpHeight"):Connect(function()
        if state.fly or state.bhop then return end
        if hum.JumpHeight ~= cfg.movement.jump_height then
            pcall(function() hum.JumpHeight = cfg.movement.jump_height end)
        end
    end)
    hum:GetPropertyChangedSignal("UseJumpPower"):Connect(function()
        if state.fly or state.bhop then return end
        if hum.UseJumpPower ~= true then
            pcall(function() hum.UseJumpPower = true end)
        end
    end)

    if not workspace:GetAttribute("HAMUY_GravWatch") then
        workspace:SetAttribute("HAMUY_GravWatch", true)
        workspace:GetPropertyChangedSignal("Gravity"):Connect(function()
            if state.fly then return end
            if workspace.Gravity ~= cfg.gravity then
                pcall(function() workspace.Gravity = cfg.gravity end)
            end
        end)
    end
end

local function applyNormalJump()
    local hum = lp.Character and lp.Character:FindFirstChildOfClass("Humanoid")
    if not hum then return end
    applyNormalGravity()
    applyNormalCamera()
    if state.fly or state.bhop then return end
    pcall(function()
        if hum.PlatformStand then hum.PlatformStand = false end
        if hum.Sit then hum.Sit = false end
        if hum.AutoRotate ~= true then hum.AutoRotate = true end
        if hum.UseJumpPower ~= true then hum.UseJumpPower = true end
        if hum.JumpPower ~= cfg.movement.jump then hum.JumpPower = cfg.movement.jump end
        if hum.JumpHeight ~= cfg.movement.jump_height then hum.JumpHeight = cfg.movement.jump_height end
        if hum.WalkSpeed ~= (state.slide and cfg.slide.speed or cfg.movement.walk) then
            hum.WalkSpeed = state.slide and cfg.slide.speed or cfg.movement.walk
        end
    end)
    watchJumpProps()
end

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
    task.delay(seconds or 1.5, function()
        local c = lp.Character
        if not c then return end
        if state.noclip then return end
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
    tempNoclip(1.5)
    print("[HAMUY] teleported to saved pos")
end

-- ================= RESET CHAR STATE =================
local function resetCharacterState()
    local char = lp.Character
    if not char then return end
    local hum = char:FindFirstChildOfClass("Humanoid")
    local hrp = char:FindFirstChild("HumanoidRootPart")
    if hum then
        pcall(function()
            hum.PlatformStand = false
            hum.Sit = false
            hum.WalkSpeed = cfg.movement.walk
            hum.UseJumpPower = true
            hum.JumpPower = cfg.movement.jump
            hum.JumpHeight = cfg.movement.jump_height
            hum.AutoRotate = true
            hum.CameraOffset = Vector3.new(0, 0, 0)
            hum:ChangeState(Enum.HumanoidStateType.GettingUp)
        end)
    end
    if hrp then
        for _, v in ipairs(hrp:GetChildren()) do
            if v:IsA("BodyVelocity") or v:IsA("BodyGyro")
            or v:IsA("BodyPosition") or v:IsA("BodyForce")
            or v:IsA("LinearVelocity") then
                v:Destroy()
            end
        end
    end
    applyNormalGravity()
    applyNormalCamera()
end

-- ================= BYPASS =================
local clearedConns = false
local hookedRemotes = {}

local function clearFlags()
    pcall(function()
        for _, v in pairs(getgenv() or {}) do
            if type(v) == "table" and rawget(v, "_flags") then rawset(v, "_flags", {}) end
        end
    end)
end

local function clearACConnections()
    if clearedConns then return end
    clearedConns = true
    local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
    if hum and getconnections then
        for _, ev in ipairs({hum.HealthChanged, hum.StateChanged, hum.Died}) do
            pcall(function()
                for _, c in getconnections(ev) do
                    if c.Function then c:Disconnect() end
                end
            end)
        end
    end
end

local function hookKickRemotes()
    for _, container in ipairs({RS, game:GetService("ReplicatedFirst"), workspace}) do
        for _, obj in ipairs(container:GetDescendants()) do
            if (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) and not hookedRemotes[obj] then
                local n = obj.Name:lower()
                if n:find("kick") or n:find("ban") or n:find("remove")
                or n:find("flag") or n:find("detect") or n:find("report") then
                    hookedRemotes[obj] = true
                    pcall(function()
                        if obj:IsA("RemoteEvent") then
                            hookfunction(obj.FireServer, function(self, ...)
                                warn("[HAMUY] blocked remote:", obj:GetFullName())
                                return nil
                            end)
                        end
                    end)
                end
            end
        end
    end
end

local function runBypass()
    if not state.bypass then return end
    clearFlags()
    clearACConnections()
    hookKickRemotes()
end

local function hookKick()
    if not state.antikick then return end
    pcall(function()
        hookfunction(lp.Kick, function() warn("[HAMUY] kick blocked") return nil end)
    end)
end

local rejoinAttempts = 0
local function doRejoin()
    if state.unloaded then return end
    if not state.autorejoin or not cfg.autorejoin.enabled then return end
    if rejoinAttempts >= cfg.autorejoin.max then return end
    rejoinAttempts += 1
    task.wait(cfg.autorejoin.delay)
    pcall(function() TS:Teleport(game.PlaceId, lp) end)
end

local function watchRejoin()
    lp.OnTeleport:Connect(doRejoin)
    Players.PlayerRemoving:Connect(function(p) if p == lp then doRejoin() end end)
end

-- ================= MOVEMENT =================
local noclipConn = nil
local flyConn, flyBV, flyBG = nil, nil, nil
local flyUp, flyDown = false, false
local flyControlGui = nil
local slideConn = nil
local bhopConn = nil
local bhopBtn = nil
local slideBtn = nil

local function styleBtn(btn, on)
    if not btn then return end
    local th = currentTheme
    if on then
        btn.Text = (btn == bhopBtn) and "BHOP ON" or "SLIDE ON"
        btn.BackgroundColor3 = Color3.fromRGB(0, 130, 90)
        btn.TextColor3 = Color3.fromRGB(255, 255, 255)
        local st = btn:FindFirstChildOfClass("UIStroke")
        if st then st.Color = th.accent end
    else
        btn.Text = (btn == bhopBtn) and "BHOP OFF" or "SLIDE OFF"
        btn.BackgroundColor3 = th.rowOff
        btn.TextColor3 = th.text
        local st = btn:FindFirstChildOfClass("UIStroke")
        if st then st.Color = th.stroke end
    end
end

local function setNoclip(v)
    state.noclip = v
    if v then
        if noclipConn then return end
        noclipConn = RunService.Stepped:Connect(function()
            if state.unloaded then return end
            local char = lp.Character
            if not char then return end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end)
    elseif noclipConn then
        noclipConn:Disconnect()
        noclipConn = nil
        local char = lp.Character
        if char then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = true end
            end
        end
    end
end

local function setFly(v)
    state.fly = v
    if v then
        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        local hum = char and char:FindFirstChild("Humanoid")
        if not hrp or not hum then return end

        flyBV = Instance.new("BodyVelocity")
        flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        flyBV.Velocity = Vector3.new(0, 0, 0)
        flyBV.Parent = hrp

        flyBG = Instance.new("BodyGyro")
        flyBG.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
        flyBG.P = 10000
        flyBG.D = 500
        flyBG.Parent = hrp

        hum.PlatformStand = true
        if flyControlGui then flyControlGui.Visible = true end

        flyConn = RunService.RenderStepped:Connect(function()
            if state.unloaded then return end
            local c = lp.Character
            local h = c and c:FindFirstChild("HumanoidRootPart")
            local humanoid = c and c:FindFirstChild("Humanoid")
            if not h or not humanoid then return end
            local cam = workspace.CurrentCamera
            local dir = Vector3.new(0, 0, 0)

            local move = humanoid.MoveDirection
            if move.Magnitude > 0.05 then dir += move.Unit * cfg.fly_speed end

            for _, key in ipairs(UIS:GetKeysPressed()) do
                if key.KeyCode == Enum.KeyCode.W then dir += cam.CFrame.LookVector end
                if key.KeyCode == Enum.KeyCode.S then dir -= cam.CFrame.LookVector end
                if key.KeyCode == Enum.KeyCode.A then dir -= cam.CFrame.RightVector end
                if key.KeyCode == Enum.KeyCode.D then dir += cam.CFrame.RightVector end
                if key.KeyCode == Enum.KeyCode.Space then dir += Vector3.new(0, 1, 0) * cfg.fly_speed end
                if key.KeyCode == Enum.KeyCode.LeftShift then dir -= Vector3.new(0, 1, 0) * cfg.fly_speed end
            end

            if flyUp then dir += Vector3.new(0, cfg.fly_speed, 0) end
            if flyDown then dir -= Vector3.new(0, cfg.fly_speed, 0) end

            flyBV.Velocity = dir
            flyBG.CFrame = cam.CFrame
            humanoid.PlatformStand = true
        end)
    else
        if flyConn then flyConn:Disconnect() flyConn = nil end
        if flyBV then flyBV:Destroy() flyBV = nil end
        if flyBG then flyBG:Destroy() flyBG = nil end
        local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
        if hum then hum.PlatformStand = false end
        flyUp, flyDown = false, false
        if flyControlGui then flyControlGui.Visible = false end
        applyNormalJump()
        applyNormalCamera()
    end
end

-- INF SLIDE — BodyVelocity MaxForce (500,0,500), cuma pas di tanah
local function setInfSlide(v)
    state.slide = v
    styleBtn(slideBtn, v)
    if v then
        if slideConn then return end
        slideConn = RunService.Heartbeat:Connect(function()
            if state.unloaded then return end
            local char = lp.Character
            local hum = char and char:FindFirstChild("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not hum or not hrp then return end

            hum.WalkSpeed = cfg.slide.speed

            local move = hum.MoveDirection
            local bv = hrp:FindFirstChild("HAMUY_Slide")

            if hum.FloorMaterial ~= Enum.Material.Air and move.Magnitude > 0.05 then
                if not bv then
                    bv = Instance.new("BodyVelocity")
                    bv.Name = "HAMUY_Slide"
                    bv.MaxForce = Vector3.new(500, 0, 500)
                    bv.Velocity = Vector3.new(0, 0, 0)
                    bv.Parent = hrp
                end
                bv.Velocity = Vector3.new(move.Unit.X * cfg.slide.speed, 0, move.Unit.Z * cfg.slide.speed)
            else
                if bv then bv.Velocity = Vector3.new(0, 0, 0) end
            end
        end)
    elseif slideConn then
        slideConn:Disconnect()
        slideConn = nil
        local char = lp.Character
        local hum = char and char:FindFirstChild("Humanoid")
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if hum then hum.WalkSpeed = cfg.movement.walk end
        if hrp then
            local bv = hrp:FindFirstChild("HAMUY_Slide")
            if bv then bv:Destroy() end
        end
    end
end

local function setBhop(v)
    state.bhop = v
    styleBtn(bhopBtn, v)
    if v then
        if bhopConn then return end
        bhopConn = RunService.Heartbeat:Connect(function()
            if state.unloaded then return end
            local char = lp.Character
            local hum = char and char:FindFirstChild("Humanoid")
            if not hum then return end

            local move = hum.MoveDirection
            if move.Magnitude <= 0.1 then return end
            if hum.FloorMaterial == Enum.Material.Air then return end

            hum.UseJumpPower = true
            hum.JumpPower = cfg.bhop.jump
            hum.JumpHeight = cfg.movement.jump_height
            hum.Jump = true
            pcall(function() hum:ChangeState(Enum.HumanoidStateType.Jumping) end)
            hum.WalkSpeed = math.min(cfg.bhop.max_speed, hum.WalkSpeed + 2)
        end)
    elseif bhopConn then
        bhopConn:Disconnect()
        bhopConn = nil
        local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
        if hum then hum.WalkSpeed = cfg.movement.walk end
    end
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
    if r.unloadBtn then r.unloadBtn.BackgroundColor3 = Color3.fromRGB(60,16,16) end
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
    if bhopBtn then styleBtn(bhopBtn, state.bhop) end
    if slideBtn then styleBtn(slideBtn, state.slide) end
end

-- ================= GUI =================
local gui = Instance.new("ScreenGui")
gui.Name = "HAMUY_UI"
gui.ResetOnSpawn = false
gui.Parent = lp:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 360, 0, 300)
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
themeRefs.unloadBtn = unloadBtn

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
    { name = "Movement", items = {
        { label = "Noclip",    kind = "toggle", stateKey = "noclip", on = function(v) setNoclip(v) end },
        { label = "Fly",       kind = "toggle", stateKey = "fly", on = function(v) setFly(v) end },
        { label = "Inf Slide", kind = "toggle", stateKey = "slideBtnShown", on = function(v)
            state.slideBtnShown = v
            if slideBtn then slideBtn.Visible = v end
            if not v then setInfSlide(false) end
        end },
        { label = "Bhop",      kind = "toggle", stateKey = "bhopBtnShown", on = function(v)
            state.bhopBtnShown = v
            if bhopBtn then bhopBtn.Visible = v end
            if not v then setBhop(false) end
        end },
    }},
    { name = "Visual", items = {
        { label = "ESP", kind = "toggle", stateKey = "esp", on = function(v) setESP(v) end },
    }},
    { name = "Bypass", items = {
        { label = "Evade",      kind = "toggle", default = true, stateKey = "bypass", on = function(v) state.bypass = v if v then runBypass() end end },
        { label = "Antikick",   kind = "toggle", default = true, stateKey = "antikick", on = function(v) state.antikick = v if v then hookKick() end end },
        { label = "Autorejoin", kind = "toggle", default = true, stateKey = "autorejoin", on = function(v) state.autorejoin = v cfg.autorejoin.enabled = v end },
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

bhopBtn = Instance.new("TextButton")
bhopBtn.Name = "BhopToggle"
bhopBtn.Size = UDim2.new(0, 86, 0, 30)
bhopBtn.Position = UDim2.new(0, 30, 0, 110)
bhopBtn.BackgroundColor3 = currentTheme.rowOff
bhopBtn.Text = "BHOP OFF"
bhopBtn.TextColor3 = currentTheme.text
bhopBtn.Font = Enum.Font.GothamBold
bhopBtn.TextSize = 11
bhopBtn.Active = true
bhopBtn.Visible = false
bhopBtn.Parent = gui
local bbc = Instance.new("UICorner") bbc.CornerRadius = UDim.new(0, 6) bbc.Parent = bhopBtn
local bbs = Instance.new("UIStroke") bbs.Color = currentTheme.stroke bbs.Thickness = 1 bbs.Parent = bhopBtn

slideBtn = Instance.new("TextButton")
slideBtn.Name = "SlideToggle"
slideBtn.Size = UDim2.new(0, 86, 0, 30)
slideBtn.Position = UDim2.new(0, 120, 0, 110)
slideBtn.BackgroundColor3 = currentTheme.rowOff
slideBtn.Text = "SLIDE OFF"
slideBtn.TextColor3 = currentTheme.text
slideBtn.Font = Enum.Font.GothamBold
slideBtn.TextSize = 11
slideBtn.Active = true
slideBtn.Visible = false
slideBtn.Parent = gui
local sbc2 = Instance.new("UICorner") sbc2.CornerRadius = UDim.new(0, 6) sbc2.Parent = slideBtn
local sbs2 = Instance.new("UIStroke") sbs2.Color = currentTheme.stroke sbs2.Thickness = 1 sbs2.Parent = slideBtn

bhopBtn.MouseButton1Click:Connect(function()
    setBhop(not state.bhop)
end)
slideBtn.MouseButton1Click:Connect(function()
    setInfSlide(not state.slide)
end)

flyControlGui = Instance.new("Frame")
flyControlGui.Name = "FlyControls"
flyControlGui.Size = UDim2.new(0, 100, 0, 100)
flyControlGui.Position = UDim2.new(1, -120, 0.5, -50)
flyControlGui.BackgroundTransparency = 1
flyControlGui.Visible = false
flyControlGui.Parent = gui

local btnUp = Instance.new("TextButton")
btnUp.Size = UDim2.new(0, 44, 0, 44)
btnUp.Position = UDim2.new(0, 28, 0, 0)
btnUp.BackgroundColor3 = currentTheme.bg
btnUp.Text = "↑"
btnUp.TextColor3 = currentTheme.accent
btnUp.Font = Enum.Font.GothamBold
btnUp.TextSize = 22
btnUp.Parent = flyControlGui
local buC = Instance.new("UICorner") buC.CornerRadius = UDim.new(1, 0) buC.Parent = btnUp
local buS = Instance.new("UIStroke") buS.Color = currentTheme.accent buS.Parent = btnUp

local btnDown = Instance.new("TextButton")
btnDown.Size = UDim2.new(0, 44, 0, 44)
btnDown.Position = UDim2.new(0, 28, 0, 56)
btnDown.BackgroundColor3 = currentTheme.bg
btnDown.Text = "↓"
btnDown.TextColor3 = currentTheme.accent
btnDown.Font = Enum.Font.GothamBold
btnDown.TextSize = 22
btnDown.Parent = flyControlGui
local bdC = Instance.new("UICorner") bdC.CornerRadius = UDim.new(1, 0) bdC.Parent = btnDown
local bdS = Instance.new("UIStroke") bdS.Color = currentTheme.accent bdS.Parent = btnDown

btnUp.MouseButton1Down:Connect(function() flyUp = true end)
btnUp.MouseButton1Up:Connect(function() flyUp = false end)
btnUp.MouseLeave:Connect(function() flyUp = false end)
btnDown.MouseButton1Down:Connect(function() flyDown = true end)
btnDown.MouseButton1Up:Connect(function() flyDown = false end)
btnDown.MouseLeave:Connect(function() flyDown = false end)

makeDraggable(panel, title)
makeDraggable(openBtn)
makeDraggable(hBtn)
makeDraggable(bhopBtn)
makeDraggable(slideBtn)
makeDraggable(flyControlGui, btnUp)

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

    pcall(setFly, false)
    pcall(setNoclip, false)
    pcall(setInfSlide, false)
    pcall(setBhop, false)
    pcall(setESP, false)
    pcall(setAntiLag, false)
    pcall(setAntiAFK, false)
    if flyConn then pcall(function() flyConn:Disconnect() end) flyConn = nil end
    if flyBV then pcall(function() flyBV:Destroy() end) flyBV = nil end
    if flyBG then pcall(function() flyBG:Destroy() end) flyBG = nil end
    if noclipConn then pcall(function() noclipConn:Disconnect() end) noclipConn = nil end
    if slideConn then pcall(function() slideConn:Disconnect() end) slideConn = nil end
    if bhopConn then pcall(function() bhopConn:Disconnect() end) bhopConn = nil end
    if espConn then pcall(function() espConn:Disconnect() end) espConn = nil end
    if afkConn then pcall(function() afkConn:Disconnect() end) afkConn = nil end

    pcall(resetCharacterState)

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

local function reapplyAfterSpawn()
    if state.unloaded then return end
    task.wait(0.4)
    clearedConns = false
    resetCharacterState()
    applyNormalJump()
    pcall(runBypass)
    pcall(hookKick)
    if state.noclip then setNoclip(true) end
    if state.fly then setFly(true) end
end
lp.CharacterAdded:Connect(reapplyAfterSpawn)

task.spawn(function()
    if state.unloaded then return end
    task.wait(0.5)
    resetCharacterState()
    applyNormalJump()
    pcall(runBypass)
    pcall(hookKick)
    pcall(watchRejoin)
    pcall(setAntiAFK, true)
end)

task.spawn(function()
    while not state.unloaded do
        task.wait(0.1)
        applyNormalGravity()
        applyNormalJump()
    end
end)

pcall(function()
    queue_on_teleport(string.format([[loadstring(game:HttpGet("%s?t=" .. os.time()))()]], cfg.raw_url))
end)
pcall(function()
    if syn and syn.queue_on_teleport then
        syn.queue_on_teleport(string.format([[loadstring(game:HttpGet("%s?t=" .. os.time()))()]], cfg.raw_url))
    end
end)

print("[HAMUY] loaded — SCRIPT BY AVEL")
