-- VEL_Full_Loader.lua — AVEL build, ollie bench
-- full bypass + checkpoint + movement + esp + avatar + delta-safe grid gui

local cfg = {
    teleport_delay = 0.12,
    teleport_step = 18,          -- stud per step (biar ga dianggap teleport instan)
    teleport_step_wait = 0.03,
    movement = { walk = 32, jump = 80, hip = 2 },
    fly_speed = 60,
    autorejoin = { enabled = true, delay = 4, max = 8 },
    korblox_mesh = "rbxassetid://9021806673",
    headless_mesh = "rbxassetid://11159455425",
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TeleportService")
local lp = Players.LocalPlayer

-- ================= CHECKPOINT =================
local function isCheckpoint(obj)
    if not obj:IsA("BasePart") then return false end
    local n = obj.Name:lower()
    for _, p in ipairs({"checkpoint","check point","flag","stage","goal","finish","marker","teleport","save","pad","spawn"}) do
        if n:find(p) then return true end
    end
    if obj:GetAttribute("Checkpoint") or obj:GetAttribute("Stage") then return true end
    return false
end

local function scanCheckpoints()
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if isCheckpoint(d) then table.insert(list, d) end
    end
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if hrp then
        table.sort(list, function(a, b)
            local sa, sb = a:GetAttribute("Stage"), b:GetAttribute("Stage")
            if sa and sb then return sa < sb end
            return (a.Position - hrp.Position).Magnitude < (b.Position - hrp.Position).Magnitude
        end)
    end
    return list
end

local function teleportStepped(targetPos)
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    local cur = hrp.Position
    local diff = targetPos - cur
    local dist = diff.Magnitude
    local step = cfg.teleport_step
    if dist < 1 then
        hrp.CFrame = CFrame.new(targetPos + Vector3.new(0, 3, 0))
        return true
    end
    local steps = math.ceil(dist / step)
    local dir = diff.Unit
    for i = 1, steps do
        if not hrp or not hrp.Parent then return false end
        local pos = cur + dir * math.min(step * i, dist)
        hrp.CFrame = CFrame.new(pos + Vector3.new(0, 3, 0))
        task.wait(cfg.teleport_step_wait)
    end
    return true
end

local function teleportTo(part)
    if not part or not part.Parent then return false end
    return teleportStepped(part.Position)
end

local function teleportAll()
    local list = scanCheckpoints()
    if #list == 0 then warn("[VEL] no checkpoint") return end
    for _, p in ipairs(list) do
        teleportTo(p)
        task.wait(cfg.teleport_delay)
        local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        if hrp then
            pcall(function()
                firetouchinterest(hrp, p, 0)
                firetouchinterest(hrp, p, 1)
            end)
        end
    end
end

local function debugScan()
    local hits = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n:find("check") or n:find("stage") or n:find("spawn") or n:find("flag") or n:find("point") then
                table.insert(hits, d:GetFullName())
            end
        end
    end
    print("[VEL] candidates:", #hits)
    for i = 1, math.min(#hits, 30) do print(i, hits[i]) end
end

-- ================= EVADE / BYPASS =================
local hookedState = false
local hookedSpeed = false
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
    local char = lp.Character
    local hum = char and char:FindFirstChild("Humanoid")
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

local function hookHumanoidState()
    if hookedState then return end
    local char = lp.Character
    local hum = char and char:FindFirstChild("Humanoid")
    if not hum then return end
    hookedState = true
    pcall(function()
        local old
        old = hookfunction(hum.ChangeState, function(self, state)
            if state == Enum.HumanoidStateType.Jumping or state == Enum.HumanoidStateType.Freefall then
                return old(self, Enum.HumanoidStateType.Running)
            end
            return old(self, state)
        end)
    end)
end

local function spoofSpeedGetter()
    if hookedSpeed then return end
    local char = lp.Character
    local hum = char and char:FindFirstChild("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if not hum or not hrp then return end
    hookedSpeed = true
    pcall(function()
        local mt = getrawmetatable(hum)
        if mt and setreadonly then setreadonly(mt, false) end
        if mt then
            local old = mt.__index
            mt.__index = function(self, k)
                if k == "WalkSpeed" or k == "JumpPower" then return 16 end
                return old(self, k)
            end
        end
        if setreadonly then setreadonly(mt, true) end
    end)
    pcall(function()
        local mt = getrawmetatable(hrp)
        if mt and setreadonly then setreadonly(mt, false) end
        if mt then
            local old = mt.__index
            mt.__index = function(self, k)
                if k == "Velocity" or k == "AssemblyLinearVelocity" then return Vector3.new(0,0,0) end
                return old(self, k)
            end
        end
        if setreadonly then setreadonly(mt, true) end
    end)
end

local function hookKickRemotes()
    local containers = { game:GetService("ReplicatedStorage"), game:GetService("ReplicatedFirst") }
    for _, container in ipairs(containers) do
        for _, obj in ipairs(container:GetDescendants()) do
            if (obj:IsA("RemoteEvent") or obj:IsA("RemoteFunction")) and not hookedRemotes[obj] then
                local n = obj.Name:lower()
                if n:find("kick") or n:find("ban") or n:find("remove") or n:find("kickplayer") then
                    hookedRemotes[obj] = true
                    pcall(function()
                        if obj:IsA("RemoteEvent") then
                            local old = hookfunction(obj.FireServer, function(self, ...)
                                warn("[VEL] blocked remote kick:", obj:GetFullName())
                                return nil
                            end)
                        end
                    end)
                end
            end
        end
    end
end

local function runEvade()
    clearFlags()
    clearACConnections()
    hookHumanoidState()
    spoofSpeedGetter()
    hookKickRemotes()
end

-- ================= MOVEMENT =================
local flyConn, flyBV, noclipConn, infJumpConn

local function applySpeed()
    local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
    if not hum then return end
    hum.WalkSpeed = cfg.movement.walk
    hum.JumpPower = cfg.movement.jump
    hum.HipHeight = cfg.movement.hip
    hum.UseJumpPower = true
end

local function setNoclip(v)
    if v then
        if noclipConn then return end
        noclipConn = RunService.Stepped:Connect(function()
            local char = lp.Character
            if not char then return end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end)
    elseif noclipConn then
        noclipConn:Disconnect() noclipConn = nil
    end
end

local function setInfJump(v)
    if v and not infJumpConn then
        infJumpConn = UIS.InputBegan:Connect(function(input, gpe)
            if gpe then return end
            if input.KeyCode == Enum.KeyCode.Space then
                local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
                if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
            end
        end)
    elseif not v and infJumpConn then
        infJumpConn:Disconnect() infJumpConn = nil
    end
end

local function setFly(v)
    if v then
        local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        flyBV = Instance.new("BodyVelocity")
        flyBV.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        flyBV.Velocity = Vector3.new(0, 0, 0)
        flyBV.Parent = hrp
        flyConn = RunService.RenderStepped:Connect(function()
            local cam = workspace.CurrentCamera
            local dir = Vector3.new(0, 0, 0)
            for _, key in ipairs(UIS:GetKeysPressed()) do
                if key.KeyCode == Enum.KeyCode.W then dir += cam.CFrame.LookVector end
                if key.KeyCode == Enum.KeyCode.S then dir -= cam.CFrame.LookVector end
                if key.KeyCode == Enum.KeyCode.A then dir -= cam.CFrame.RightVector end
                if key.KeyCode == Enum.KeyCode.D then dir += cam.CFrame.RightVector end
                if key.KeyCode == Enum.KeyCode.Space then dir += Vector3.new(0, 1, 0) end
                if key.KeyCode == Enum.KeyCode.LeftShift then dir -= Vector3.new(0, 1, 0) end
            end
            flyBV.Velocity = dir * cfg.fly_speed
        end)
    else
        if flyConn then flyConn:Disconnect() flyConn = nil end
        if flyBV then flyBV:Destroy() flyBV = nil end
    end
end

-- ================= ANTI =================
local rejoinAttempts = 0

local function hookKick()
    pcall(function()
        hookfunction(lp.Kick, function() warn("[VEL] kick blocked") return nil end)
    end)
end

local function doRejoin()
    if not cfg.autorejoin.enabled then return end
    if rejoinAttempts >= cfg.autorejoin.max then return end
    rejoinAttempts += 1
    task.wait(cfg.autorejoin.delay)
    pcall(function() TS:Teleport(game.PlaceId, lp) end)
end

local function watchRejoin()
    lp.OnTeleport:Connect(doRejoin)
    Players.PlayerRemoving:Connect(function(p)
        if p == lp then doRejoin() end
    end)
end

local function antiAFK()
    pcall(function()
        local vu = game:GetService("VirtualUser")
        lp.Idled:Connect(function()
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end)
    end)
end

-- ================= ESP =================
local espConn
local function toggleESP(v)
    if v then
        if espConn then return end
        espConn = RunService.RenderStepped:Connect(function()
            for _, p in ipairs(Players:GetPlayers()) do
                if p ~= lp and p.Character then
                    local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                    if hrp and not hrp:FindFirstChild("VEL_ESP") then
                        local bb = Instance.new("BillboardGui")
                        bb.Name = "VEL_ESP"
                        bb.Size = UDim2.new(0, 100, 0, 30)
                        bb.Adornee = hrp
                        bb.AlwaysOnTop = true
                        bb.Parent = hrp
                        local tl = Instance.new("TextLabel")
                        tl.Size = UDim2.new(1, 0, 1, 0)
                        tl.BackgroundTransparency = 1
                        tl.Text = p.Name
                        tl.TextColor3 = Color3.fromRGB(0, 255, 180)
                        tl.Parent = bb
                    end
                end
            end
        end)
    elseif espConn then
        espConn:Disconnect() espConn = nil
        for _, p in ipairs(Players:GetPlayers()) do
            local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
            local bb = hrp and hrp:FindFirstChild("VEL_ESP")
            if bb then bb:Destroy() end
        end
    end
end

-- ================= AVATAR =================
local function setKorblox(v)
    local char = lp.Character
    if not char then return end
    for _, n in ipairs({"Right Leg", "RightUpperLeg", "RightLowerLeg"}) do
        local p = char:FindFirstChild(n)
        if p then
            local mesh = p:FindFirstChild("VEL_KorbloxMesh")
            if v then
                if not mesh then
                    mesh = Instance.new("SpecialMesh")
                    mesh.Name = "VEL_KorbloxMesh"
                    mesh.MeshType = Enum.MeshType.FileMesh
                    mesh.MeshId = cfg.korblox_mesh
                    mesh.Parent = p
                end
                p.Color = Color3.fromRGB(0, 0, 0)
            else
                if mesh then mesh:Destroy() end
                p.Color = Color3.fromRGB(255, 255, 0)
            end
        end
    end
end

local function setHeadless(v)
    local char = lp.Character
    local head = char and char:FindFirstChild("Head")
    if not head then return end
    if v then
        head.Transparency = 1
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("Accessory") and d.AccessoryType == Enum.AccessoryType.Hat then d:Destroy() end
        end
    else
        head.Transparency = 0
    end
end

-- re-apply bypass pas respawn
lp.CharacterAdded:Connect(function()
    task.wait(0.4)
    hookedState = false
    hookedSpeed = false
    clearedConns = false
    pcall(runEvade)
    pcall(applySpeed)
end)

-- ================= DRAG HELPER =================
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
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    handle.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            target.Position = UDim2.new(
                startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y
            )
        end
    end)
end

-- ================= GUI =================
local gui = Instance.new("ScreenGui")
gui.Name = "VEL_UI"
gui.ResetOnSpawn = false
gui.Parent = lp:WaitForChild("PlayerGui")

local panel = Instance.new("Frame")
panel.Name = "Panel"
panel.Size = UDim2.new(0, 340, 0, 270)
panel.Position = UDim2.new(0, 20, 0, 60)
panel.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
panel.BackgroundTransparency = 0.05
panel.BorderSizePixel = 0
panel.Parent = gui
local pc = Instance.new("UICorner") pc.CornerRadius = UDim.new(0, 10) pc.Parent = panel
local ps = Instance.new("UIStroke") ps.Color = Color3.fromRGB(40, 40, 50) ps.Parent = panel

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -60, 0, 22)
title.Position = UDim2.new(0, 14, 0, 8)
title.BackgroundTransparency = 1
title.Text = "VEL // AVEL"
title.TextColor3 = Color3.fromRGB(235, 235, 240)
title.Font = Enum.Font.GothamMedium
title.TextSize = 15
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local sub = Instance.new("TextLabel")
sub.Size = UDim2.new(1, -60, 0, 14)
sub.Position = UDim2.new(0, 14, 0, 26)
sub.BackgroundTransparency = 1
sub.Text = "bench build"
sub.TextColor3 = Color3.fromRGB(120, 120, 130)
sub.Font = Enum.Font.Code
sub.TextSize = 10
sub.TextXAlignment = Enum.TextXAlignment.Left
sub.Parent = panel

local closeBtn = Instance.new("TextButton")
closeBtn.Size = UDim2.new(0, 26, 0, 26)
closeBtn.Position = UDim2.new(1, -36, 0, 8)
closeBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
closeBtn.Text = "−"
closeBtn.TextColor3 = Color3.fromRGB(220, 220, 230)
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextSize = 18
closeBtn.Parent = panel
local cbc = Instance.new("UICorner") cbc.CornerRadius = UDim.new(0, 6) cbc.Parent = closeBtn

local div = Instance.new("Frame")
div.Size = UDim2.new(1, -28, 0, 1)
div.Position = UDim2.new(0, 14, 0, 42)
div.BackgroundColor3 = Color3.fromRGB(38, 38, 48)
div.BorderSizePixel = 0
div.Parent = panel

local items = {
    { label = "Teleport CP",   kind = "button", fn = function() task.spawn(teleportAll) end },
    { label = "Scan CP",       kind = "button", fn = function() debugScan() end },
    { label = "Evade",         kind = "toggle", default = true, on = function(v) if v then runEvade() end end },
    { label = "Speed",         kind = "toggle", default = true, on = function(v)
        if v then applySpeed() else
            local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
            if hum then hum.WalkSpeed = 16 hum.JumpPower = 50 end
        end
    end },
    { label = "Fly",           kind = "toggle", on = function(v) setFly(v) end },
    { label = "Noclip",        kind = "toggle", on = function(v) setNoclip(v) end },
    { label = "Inf Jump",      kind = "toggle", on = function(v) setInfJump(v) end },
    { label = "Anti AFK",      kind = "toggle", default = true, on = function() antiAFK() end },
    { label = "ESP",           kind = "toggle", on = function(v) toggleESP(v) end },
    { label = "Antikick",      kind = "toggle", default = true, on = function(v) if v then hookKick() end end },
    { label = "Autorejoin",    kind = "toggle", default = true, on = function(v) cfg.autorejoin.enabled = v end },
    { label = "Korblox",       kind = "toggle", on = function(v) setKorblox(v) end },
    { label = "Headless",      kind = "toggle", on = function(v) setHeadless(v) end },
}

local startY = 50
local rowH = 32
local gap = 4
local cellW = 150
local colX = {0, 160}

for i, item in ipairs(items) do
    local col = (i - 1) % 2
    local row = math.floor((i - 1) / 2)
    local r = Instance.new("Frame")
    r.Size = UDim2.new(0, cellW, 0, rowH)
    r.Position = UDim2.new(0, 14 + colX[col + 1], 0, startY + row * (rowH + gap))
    r.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
    r.BackgroundTransparency = 0.25
    r.BorderSizePixel = 0
    r.Parent = panel
    local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 6) rc.Parent = r

    local lbl = Instance.new("TextLabel")
    lbl.Size = UDim2.new(1, item.kind == "toggle" and -48 or -16, 1, 0)
    lbl.Position = UDim2.new(0, 10, 0, 0)
    lbl.BackgroundTransparency = 1
    lbl.Text = item.label
    lbl.TextColor3 = Color3.fromRGB(220, 220, 228)
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 11
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.Parent = r

    if item.kind == "toggle" then
        local sw = Instance.new("TextButton")
        sw.Size = UDim2.new(0, 34, 0, 18)
        sw.Position = UDim2.new(1, -40, 0.5, -9)
        sw.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
        sw.Text = ""
        sw.AutoButtonColor = false
        sw.Parent = r
        local swc = Instance.new("UICorner") swc.CornerRadius = UDim.new(1, 0) swc.Parent = sw
        local knob = Instance.new("Frame")
        knob.Size = UDim2.new(0, 14, 0, 14)
        knob.Position = UDim2.new(0, 2, 0.5, -7)
        knob.BackgroundColor3 = Color3.fromRGB(240, 240, 245)
        knob.BorderSizePixel = 0
        knob.Parent = sw
        local kc = Instance.new("UICorner") kc.CornerRadius = UDim.new(1, 0) kc.Parent = knob
        local state = false
        local function set(v)
            state = v
            sw.BackgroundColor3 = state and Color3.fromRGB(0, 200, 140) or Color3.fromRGB(60, 60, 70)
            knob.Position = state and UDim2.new(1, -16, 0.5, -7) or UDim2.new(0, 2, 0.5, -7)
        end
        sw.MouseButton1Click:Connect(function()
            set(not state)
            if item.on then item.on(state) end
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

local openBtn = Instance.new("TextButton")
openBtn.Name = "OpenBtn"
openBtn.Size = UDim2.new(0, 44, 0, 44)
openBtn.Position = UDim2.new(0, 20, 0, 60)
openBtn.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
openBtn.Text = "VEL"
openBtn.TextColor3 = Color3.fromRGB(0, 255, 180)
openBtn.Font = Enum.Font.GothamBold
openBtn.TextSize = 12
openBtn.Visible = false
openBtn.Parent = gui
local obc = Instance.new("UICorner") obc.CornerRadius = UDim.new(1, 0) obc.Parent = openBtn
local obs = Instance.new("UIStroke") obs.Color = Color3.fromRGB(0, 200, 140) obs.Parent = openBtn

makeDraggable(panel, title)
makeDraggable(openBtn)

closeBtn.MouseButton1Click:Connect(function()
    panel.Visible = false
    openBtn.Visible = true
end)
openBtn.MouseButton1Click:Connect(function()
    panel.Visible = true
    openBtn.Visible = false
end)

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -28, 0, 16)
status.Position = UDim2.new(0, 14, 1, -22)
status.BackgroundTransparency = 1
status.Text = "ready"
status.TextColor3 = Color3.fromRGB(120, 120, 130)
status.Font = Enum.Font.Code
status.TextSize = 10
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = panel

task.spawn(function()
    while task.wait(0.5) do
        local ok, list = pcall(scanCheckpoints)
        status.Text = ok and ("checkpoints: " .. #list) or "scan error"
    end
end)

task.spawn(function()
    task.wait(0.5)
    pcall(runEvade)
    pcall(hookKick)
    pcall(watchRejoin)
    pcall(antiAFK)
    pcall(applySpeed)
end)

print("[VEL] loaded — AVEL build, ollie bench")
