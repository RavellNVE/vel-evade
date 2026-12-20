-- VEL_Full_Loader.lua — AVEL build, ollie bench
-- single file, paste di executor / loadstring raw github.

local cfg = {
    teleport_delay = 0.15,
    evade_interval = 0.5,
    checkpoint_sort = { by_stage = true, attr = "Stage" },
    movement = { walk = 32, jump = 80, hip = 2, bypass = true },
    fly = { speed = 60 },
    noclip = false,
    infjump = false,
    antiafk = true,
    esp = false,
    antikick = true,
    autorejoin = { enabled = true, delay = 5, max = 10 },
    korblox = false,
    headless = false,
    avatar_preset = {
        korblox_mesh = "rbxassetid://9021806673",
        headless_mesh = "rbxassetid://11159455425",
    },
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TS = game:GetService("TeleportService")
local UIS = game:GetService("UserInputService")
local lp = Players.LocalPlayer

-- ================= CHECKPOINT =================
local Checkpoint = {}

function Checkpoint.isCheckpoint(obj)
    if not obj:IsA("BasePart") then return false end
    local n = obj.Name:lower()
    local pats = {
        "checkpoint", "check point", "check_point", "flag",
        "stage", "spawn", "goal", "finish", "marker",
        "teleport", "save", "pad", "point",
    }
    for _, p in ipairs(pats) do
        if n:find(p) then return true end
    end
    if obj:GetAttribute("Checkpoint") == true then return true end
    if obj:GetAttribute("CheckPoint") == true then return true end
    if obj:GetAttribute("Stage") then return true end
    return false
end

function Checkpoint.scan()
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if Checkpoint.isCheckpoint(d) then
            table.insert(list, d)
        end
    end
    if cfg.checkpoint_sort.by_stage then
        local attr = cfg.checkpoint_sort.attr
        table.sort(list, function(a, b)
            local sa, sb = a:GetAttribute(attr), b:GetAttribute(attr)
            if sa and sb then return sa < sb end
            if sa then return true end
            if sb then return false end
            local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                return (a.Position - hrp.Position).Magnitude
                    < (b.Position - hrp.Position).Magnitude
            end
            return false
        end)
    end
    return list
end

function Checkpoint.debugScan()
    local hits = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BasePart") then
            local n = d.Name:lower()
            if n:find("check") or n:find("stage") or n:find("spawn")
            or n:find("flag") or n:find("point") or n:find("tp")
            or n:find("finish") or n:find("goal") or n:find("marker") then
                table.insert(hits, d:GetFullName())
            end
        end
    end
    print("[VEL] candidate parts:", #hits)
    for i, v in ipairs(hits) do
        if i <= 30 then print(i, v) end
    end
    return hits
end

function Checkpoint.teleportTo(part)
    if not part or not part.Parent then return false end
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return false end
    hrp.CFrame = CFrame.new(part.Position + Vector3.new(0, 3, 0))
    return true
end

function Checkpoint.teleportNext()
    local list = Checkpoint.scan()
    if #list == 0 then
        warn("[VEL] no checkpoint found")
        return false
    end
    for _, part in ipairs(list) do
        if Checkpoint.teleportTo(part) then
            task.wait(cfg.teleport_delay)
            local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
            if hrp then
                pcall(function()
                    firetouchinterest(hrp, part, 0)
                    firetouchinterest(hrp, part, 1)
                end)
            end
        end
    end
    return true
end

-- ================= EVADE =================
local Evade = {}
function Evade.run()
    pcall(function()
        for _, v in pairs(getgenv() or {}) do
            if type(v) == "table" and rawget(v, "_flags") then
                rawset(v, "_flags", {})
            end
        end
    end)
    local char = lp.Character
    local hum = char and char:FindFirstChild("Humanoid")
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hum then
        pcall(function()
            if getconnections then
                for _, c in getconnections(hum.HealthChanged) do
                    if c.Function then c:Disconnect() end
                end
            end
        end)
        pcall(function()
            local old
            old = hookfunction(hum.ChangeState, function(self, state)
                if state == Enum.HumanoidStateType.Jumping
                or state == Enum.HumanoidStateType.Freefall then
                    return old(self, Enum.HumanoidStateType.Running)
                end
                return old(self, state)
            end)
        end)
    end
    if hrp then
        pcall(function()
            local mt = getrawmetatable(hrp)
            if mt and setreadonly then setreadonly(mt, false) end
            if mt then
                local old = mt.__index
                mt.__index = function(self, k)
                    if k == "Velocity" or k == "AssemblyLinearVelocity" then
                        return Vector3.new(0, 0, 0)
                    end
                    return old(self, k)
                end
            end
            if setreadonly then setreadonly(mt, true) end
        end)
    end
    pcall(function()
        local ac = getgenv()._anticheat or getgenv().AC
        if ac and type(ac) == "table" then
            setmetatable(ac, { __index = function() return nil end, __newindex = function() end })
        end
    end)
end

-- ================= MOVEMENT =================
local Movement = { flyConn = nil, flyBV = nil, noclipConn = nil, infJumpConn = nil }

function Movement.applySpeed()
    local char = lp.Character
    local hum = char and char:FindFirstChild("Humanoid")
    if not hum then return end
    hum.WalkSpeed = cfg.movement.walk
    hum.JumpPower = cfg.movement.jump
    hum.HipHeight = cfg.movement.hip
    hum.UseJumpPower = true
    if cfg.movement.bypass then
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
    end
end

function Movement.setNoclip(v)
    cfg.noclip = v
    if v then
        if Movement.noclipConn then return end
        Movement.noclipConn = RunService.Stepped:Connect(function()
            local char = lp.Character
            if not char then return end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then
                    p.CanCollide = false
                end
            end
        end)
    elseif Movement.noclipConn then
        Movement.noclipConn:Disconnect()
        Movement.noclipConn = nil
    end
end

function Movement.setInfJump(v)
    cfg.infjump = v
    if v and not Movement.infJumpConn then
        Movement.infJumpConn = UIS.InputBegan:Connect(function(input, gpe)
            if gpe then return end
            if input.KeyCode == Enum.KeyCode.Space then
                local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
                if hum then hum:ChangeState(Enum.HumanoidStateType.Jumping) end
            end
        end)
    elseif not v and Movement.infJumpConn then
        Movement.infJumpConn:Disconnect()
        Movement.infJumpConn = nil
    end
end

function Movement.setFly(v)
    if v then
        local char = lp.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end
        local bv = Instance.new("BodyVelocity")
        bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
        bv.Velocity = Vector3.new(0, 0, 0)
        bv.Parent = hrp
        Movement.flyBV = bv
        Movement.flyConn = RunService.RenderStepped:Connect(function()
            local cam = workspace.CurrentCamera
            local dir = Vector3.new(0, 0, 0)
            local keys = UIS:GetKeysPressed()
            for _, key in ipairs(keys) do
                if key.KeyCode == Enum.KeyCode.W then dir += cam.CFrame.LookVector end
                if key.KeyCode == Enum.KeyCode.S then dir -= cam.CFrame.LookVector end
                if key.KeyCode == Enum.KeyCode.A then dir -= cam.CFrame.RightVector end
                if key.KeyCode == Enum.KeyCode.D then dir += cam.CFrame.RightVector end
                if key.KeyCode == Enum.KeyCode.Space then dir += Vector3.new(0, 1, 0) end
                if key.KeyCode == Enum.KeyCode.LeftShift then dir -= Vector3.new(0, 1, 0) end
            end
            bv.Velocity = dir * cfg.fly.speed
        end)
    else
        if Movement.flyConn then Movement.flyConn:Disconnect() Movement.flyConn = nil end
        if Movement.flyBV then Movement.flyBV:Destroy() Movement.flyBV = nil end
    end
end

-- ================= ANTI =================
local Anti = { attempts = 0 }

function Anti.hookKick()
    pcall(function()
        hookfunction(lp.Kick, function(self, reason)
            warn("[VEL] kick blocked:", reason)
            return nil
        end)
    end)
end

function Anti.rejoin()
    if not cfg.autorejoin.enabled then return end
    if Anti.attempts >= cfg.autorejoin.max then
        warn("[VEL] autorejoin max attempts")
        return
    end
    Anti.attempts += 1
    task.wait(cfg.autorejoin.delay)
    pcall(function() TS:Teleport(game.PlaceId, lp) end)
end

function Anti.watch()
    lp.OnTeleport:Connect(function() Anti.rejoin() end)
    Players.PlayerRemoving:Connect(function(p) if p == lp then Anti.rejoin() end end)
end

function Anti.antiAFK()
    pcall(function()
        local vu = game:GetService("VirtualUser")
        lp.Idled:Connect(function()
            vu:CaptureController()
            vu:ClickButton2(Vector2.new())
        end)
    end)
end

-- ================= ESP =================
local ESP = { conn = nil }

function ESP.toggle(v)
    cfg.esp = v
    if v then
        if ESP.conn then return end
        ESP.conn = RunService.RenderStepped:Connect(function()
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
                        tl.TextStrokeTransparency = 0
                        tl.Parent = bb
                    end
                end
            end
        end)
    elseif ESP.conn then
        ESP.conn:Disconnect()
        ESP.conn = nil
        for _, p in ipairs(Players:GetPlayers()) do
            if p.Character then
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                local bb = hrp and hrp:FindFirstChild("VEL_ESP")
                if bb then bb:Destroy() end
            end
        end
    end
end

-- ================= AVATAR =================
local Avatar = {}

local function getCharParts()
    local char = lp.Character
    if not char then return nil end
    return char, char:FindFirstChild("Head"), char:FindFirstChild("Right Leg"), char:FindFirstChild("Right Foot")
end

function Avatar.setKorblox(v)
    local char = lp.Character
    if not char then return end
    local rightLegNames = { "Right Leg", "RightUpperLeg", "RightLowerLeg" }
    local rightLeg, rightFoot

    for _, n in ipairs(rightLegNames) do
        local p = char:FindFirstChild(n)
        if p then rightLeg = rightLeg or p end
    end
    rightFoot = char:FindFirstChild("Right Foot") or char:FindFirstChild("RightFoot")

    if v then
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("Accessory") and d.Name:lower():find("leg") then
                d:Destroy()
            end
        end
        for _, n in ipairs(rightLegNames) do
            local p = char:FindFirstChild(n)
            if p then
                local mesh = p:FindFirstChild("VEL_KorbloxMesh")
                if not mesh then
                    mesh = Instance.new("SpecialMesh")
                    mesh.Name = "VEL_KorbloxMesh"
                    mesh.MeshType = Enum.MeshType.FileMesh
                    mesh.MeshId = cfg.avatar_preset.korblox_mesh
                    mesh.Scale = Vector3.new(1, 1, 1)
                    mesh.Parent = p
                end
                p.Color = Color3.fromRGB(0, 0, 0)
                p.Material = Enum.Material.SmoothPlastic
            end
        end
        if rightFoot then rightFoot.Transparency = 1 end
    else
        for _, n in ipairs(rightLegNames) do
            local p = char:FindFirstChild(n)
            if p then
                local mesh = p:FindFirstChild("VEL_KorbloxMesh")
                if mesh then mesh:Destroy() end
                p.Color = Color3.fromRGB(255, 255, 0)
            end
        end
        if rightFoot then rightFoot.Transparency = 0 end
    end
end

function Avatar.setHeadless(v)
    local char = lp.Character
    if not char then return end
    local head = char:FindFirstChild("Head")
    if not head then return end
    if v then
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("Accessory") and d.AccessoryType == Enum.AccessoryType.Hat then
                d:Destroy()
            end
        end
        head.Transparency = 1
        local mesh = head:FindFirstChild("VEL_HeadlessMesh")
        if not mesh then
            mesh = Instance.new("SpecialMesh")
            mesh.Name = "VEL_HeadlessMesh"
            mesh.MeshType = Enum.MeshType.FileMesh
            mesh.MeshId = cfg.avatar_preset.headless_mesh
            mesh.Scale = Vector3.new(0.01, 0.01, 0.01)
            mesh.Parent = head
        end
    else
        head.Transparency = 0
        local mesh = head:FindFirstChild("VEL_HeadlessMesh")
        if mesh then mesh:Destroy() end
    end
end

function Avatar.watch()
    lp.CharacterAdded:Connect(function()
        task.wait(0.3)
        if cfg.korblox then Avatar.setKorblox(true) end
        if cfg.headless then Avatar.setHeadless(true) end
    end)
end

-- ================= GUI =================
local function makeGui()
    local gui = Instance.new("ScreenGui")
    gui.Name = "VEL_UI"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = lp:WaitForChild("PlayerGui")

    local panel = Instance.new("Frame")
    panel.Size = UDim2.new(0, 330, 0, 510)
    panel.Position = UDim2.new(0, 20, 0, 60)
    panel.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
    panel.BackgroundTransparency = 0.06
    panel.BorderSizePixel = 0
    panel.Parent = gui
    local pc = Instance.new("UICorner") pc.CornerRadius = UDim.new(0, 10) pc.Parent = panel
    local ps = Instance.new("UIStroke") ps.Color = Color3.fromRGB(40, 40, 50) ps.Thickness = 1 ps.Parent = panel

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 46)
    header.BackgroundTransparency = 1
    header.Parent = panel
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -20, 0, 24)
    title.Position = UDim2.new(0, 14, 0, 4)
    title.BackgroundTransparency = 1
    title.Text = "AVEL"
    title.TextColor3 = Color3.fromRGB(235, 235, 240)
    title.Font = Enum.Font.GothamMedium
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header
    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -20, 0, 14)
    sub.Position = UDim2.new(0, 14, 0, 26)
    sub.BackgroundTransparency = 1
    sub.Text = "rvl build"
    sub.TextColor3 = Color3.fromRGB(120, 120, 130)
    sub.Font = Enum.Font.Code
    sub.TextSize = 10
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = header

    local div = Instance.new("Frame")
    div.Size = UDim2.new(1, -28, 0, 1)
    div.Position = UDim2.new(0, 14, 0, 46)
    div.BackgroundColor3 = Color3.fromRGB(38, 38, 48)
    div.BorderSizePixel = 0
    div.Parent = panel

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -28, 1, -84)
    scroll.Position = UDim2.new(0, 14, 0, 56)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 2
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.Parent = panel

    local list = Instance.new("Frame")
    list.Size = UDim2.new(1, 0, 1, 0)
    list.BackgroundTransparency = 1
    list.Parent = scroll
    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 4)
    layout.Parent = list

    local function row(text, kind)
        local r = Instance.new("Frame")
        r.Size = UDim2.new(1, 0, 0, 32)
        r.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
        r.BackgroundTransparency = 0.25
        r.BorderSizePixel = 0
        r.Parent = list
        local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 6) rc.Parent = r
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -90, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Color3.fromRGB(220, 220, 228)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = r

        if kind == "toggle" then
            local sw = Instance.new("TextButton")
            sw.Size = UDim2.new(0, 40, 0, 20)
            sw.Position = UDim2.new(1, -50, 0.5, -10)
            sw.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
            sw.Text = ""
            sw.AutoButtonColor = false
            sw.Parent = r
            local swc = Instance.new("UICorner") swc.CornerRadius = UDim.new(1, 0) swc.Parent = sw
            local knob = Instance.new("Frame")
            knob.Size = UDim2.new(0, 16, 0, 16)
            knob.Position = UDim2.new(0, 2, 0.5, -8)
            knob.BackgroundColor3 = Color3.fromRGB(240, 240, 245)
local function makeGui()
    local gui = Instance.new("ScreenGui")
    gui.Name = "VEL_UI"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = lp:WaitForChild("PlayerGui")

    local panel = Instance.new("Frame")
    panel.Size = UDim2.new(0, 330, 0, 520)
    panel.Position = UDim2.new(0, 20, 0, 60)
    panel.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
    panel.BackgroundTransparency = 0.06
    panel.BorderSizePixel = 0
    panel.Parent = gui
    local pc = Instance.new("UICorner") pc.CornerRadius = UDim.new(0, 10) pc.Parent = panel
    local ps = Instance.new("UIStroke") ps.Color = Color3.fromRGB(40, 40, 50) ps.Thickness = 1 ps.Parent = panel

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 46)
    header.BackgroundTransparency = 1
    header.Parent = panel
    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -20, 0, 24)
    title.Position = UDim2.new(0, 14, 0, 4)
    title.BackgroundTransparency = 1
    title.Text = "AVEL"
    title.TextColor3 = Color3.fromRGB(235, 235, 240)
    title.Font = Enum.Font.GothamMedium
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header
    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -20, 0, 14)
    sub.Position = UDim2.new(0, 14, 0, 26)
    sub.BackgroundTransparency = 1
    sub.Text = "rvl build"
    sub.TextColor3 = Color3.fromRGB(120, 120, 130)
    sub.Font = Enum.Font.Code
    sub.TextSize = 10
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = header

    local div = Instance.new("Frame")
    div.Size = UDim2.new(1, -28, 0, 1)
    div.Position = UDim2.new(0, 14, 0, 46)
    div.BackgroundColor3 = Color3.fromRGB(38, 38, 48)
    div.BorderSizePixel = 0
    div.Parent = panel

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -28, 1, -84)
    scroll.Position = UDim2.new(0, 14, 0, 56)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.Parent = panel

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 4)
    layout.Parent = scroll

    local function row(text, kind)
        local r = Instance.new("Frame")
        r.Size = UDim2.new(1, -6, 0, 32)
        r.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
        r.BackgroundTransparency = 0.25
        r.BorderSizePixel = 0
        r.Parent = scroll
        local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 6) rc.Parent = r
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -90, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Color3.fromRGB(220, 220, 228)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = r

        if kind == "toggle" then
            local sw = Instance.new("TextButton")
            sw.Size = UDim2.new(0, 40, 0, 20)
            sw.Position = UDim2.new(1, -50, 0.5, -10)
            sw.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
            sw.Text = ""
            sw.AutoButtonColor = false
            sw.Parent = r
            local swc = Instance.new("UICorner") swc.CornerRadius = UDim.new(1, 0) swc.Parent = sw
            local knob = Instance.new("Frame")
            knob.Size = UDim2.new(0, 16, 0, 16)
            knob.Position = UDim2.new(0, 2, 0.5, -8)
            knob.BackgroundColor3 = Color3.fromRGB(240, 240, 245)
            knob.BorderSizePixel = 0
            knob.Parent = sw
            local kc = Instance.new("UICorner") kc.CornerRadius = UDim.new(1, 0) kc.Parent = knob
local function makeGui()
    local gui = Instance.new("ScreenGui")
    gui.Name = "VEL_UI"
    gui.ResetOnSpawn = false
    gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    gui.Parent = lp:WaitForChild("PlayerGui")

    local panel = Instance.new("Frame")
    panel.Name = "Panel"
    panel.Size = UDim2.new(0, 330, 0, 520)
    panel.Position = UDim2.new(0, 20, 0, 60)
    panel.BackgroundColor3 = Color3.fromRGB(14, 14, 18)
    panel.BackgroundTransparency = 0.06
    panel.BorderSizePixel = 0
    panel.Visible = true
    panel.Parent = gui
    local pc = Instance.new("UICorner") pc.CornerRadius = UDim.new(0, 10) pc.Parent = panel
    local ps = Instance.new("UIStroke") ps.Color = Color3.fromRGB(40, 40, 50) ps.Thickness = 1 ps.Parent = panel

    local header = Instance.new("Frame")
    header.Size = UDim2.new(1, 0, 0, 46)
    header.BackgroundTransparency = 1
    header.Parent = panel

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -60, 0, 24)
    title.Position = UDim2.new(0, 14, 0, 4)
    title.BackgroundTransparency = 1
    title.Text = "AVEL"
    title.TextColor3 = Color3.fromRGB(235, 235, 240)
    title.Font = Enum.Font.GothamMedium
    title.TextSize = 15
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = header

    local sub = Instance.new("TextLabel")
    sub.Size = UDim2.new(1, -60, 0, 14)
    sub.Position = UDim2.new(0, 14, 0, 26)
    sub.BackgroundTransparency = 1
    sub.Text = "bench build"
    sub.TextColor3 = Color3.fromRGB(120, 120, 130)
    sub.Font = Enum.Font.Code
    sub.TextSize = 10
    sub.TextXAlignment = Enum.TextXAlignment.Left
    sub.Parent = header

    -- tombol tutup di pojok kanan header
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 26, 0, 26)
    closeBtn.Position = UDim2.new(1, -36, 0, 10)
    closeBtn.BackgroundColor3 = Color3.fromRGB(28, 28, 36)
    closeBtn.Text = "−"
    closeBtn.TextColor3 = Color3.fromRGB(220, 220, 230)
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextSize = 18
    closeBtn.AutoButtonColor = true
    closeBtn.Parent = header
    local cbc = Instance.new("UICorner") cbc.CornerRadius = UDim.new(0, 6) cbc.Parent = closeBtn

    local div = Instance.new("Frame")
    div.Size = UDim2.new(1, -28, 0, 1)
    div.Position = UDim2.new(0, 14, 0, 46)
    div.BackgroundColor3 = Color3.fromRGB(38, 38, 48)
    div.BorderSizePixel = 0
    div.Parent = panel

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -28, 1, -84)
    scroll.Position = UDim2.new(0, 14, 0, 56)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 3
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.Parent = panel

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 4)
    layout.Parent = scroll

    local function row(text, kind)
        local r = Instance.new("Frame")
        r.Size = UDim2.new(1, -6, 0, 32)
        r.BackgroundColor3 = Color3.fromRGB(20, 20, 26)
        r.BackgroundTransparency = 0.25
        r.BorderSizePixel = 0
        r.Parent = scroll
        local rc = Instance.new("UICorner") rc.CornerRadius = UDim.new(0, 6) rc.Parent = r
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -90, 1, 0)
        lbl.Position = UDim2.new(0, 12, 0, 0)
        lbl.BackgroundTransparency = 1
        lbl.Text = text
        lbl.TextColor3 = Color3.fromRGB(220, 220, 228)
        lbl.Font = Enum.Font.Gotham
        lbl.TextSize = 12
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.Parent = r

        if kind == "toggle" then
            local sw = Instance.new("TextButton")
            sw.Size = UDim2.new(0, 40, 0, 20)
            sw.Position = UDim2.new(1, -50, 0.5, -10)
            sw.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
            sw.Text = ""
            sw.AutoButtonColor = false
            sw.Parent = r
            local swc = Instance.new("UICorner") swc.CornerRadius = UDim.new(1, 0) swc.Parent = sw
            local knob = Instance.new("Frame")
            knob.Size = UDim2.new(0, 16, 0, 16)
            knob.Position = UDim2.new(0, 2, 0.5, -8)
            knob.BackgroundColor3 = Color3.fromRGB(240, 240, 245)
            knob.BorderSizePixel = 0
            knob.Parent = sw
            local kc = Instance.new("UICorner") kc.CornerRadius = UDim.new(1, 0) kc.Parent = knob
            local state = false
            local function set(v)
                state = v
                if state then
                    sw.BackgroundColor3 = Color3.fromRGB(0, 200, 140)
                    knob.Position = UDim2.new(1, -18, 0.5, -8)
                else
                    sw.BackgroundColor3 = Color3.fromRGB(60, 60, 70)
                    knob.Position = UDim2.new(0, 2, 0.5, -8)
                end
            end
            sw.MouseButton1Click:Connect(function()
                set(not state)
                if r._onToggle then r._onToggle(state) end
            end)
            r.SetToggle = set
            return r
        else
            local btn = Instance.new("TextButton")
            btn.Size = UDim2.new(1, 0, 1, 0)
            btn.BackgroundTransparency = 1
            btn.Text = ""
            btn.Parent = r
            btn.MouseButton1Click:Connect(function()
                if r._onClick then r._onClick() end
            end)
            return r
        end
    end

    -- tombol bulat melayang buat buka lagi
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
    openBtn.Active = true
    openBtn.Parent = gui
    local obc = Instance.new("UICorner") obc.CornerRadius = UDim.new(1, 0) obc.Parent = openBtn
    local obs = Instance.new("UIStroke") obs.Color = Color3.fromRGB(0, 200, 140) obs.Thickness = 1 obs.Parent = openBtn

    -- logic buka/tutup
    closeBtn.MouseButton1Click:Connect(function()
        panel.Visible = false
        openBtn.Visible = true
    end)
    openBtn.MouseButton1Click:Connect(function()
        panel.Visible = true
        openBtn.Visible = false
    end)

    -- bisa drag panel lewat header
    local dragging, dragInput, dragStart, startPos
    header.InputBegan:Connect(function(input)
        if input.UserInputType == Enum.UserInputType.MouseButton1
        or input.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            dragStart = input.Position
            startPos = panel.Position
            input.Changed:Connect(function()
                if input.UserInputState == Enum.UserInputState.End then
                    dragging = false
                end
            end)
        end
    end)
    header.InputChanged:Connect(function(input)
        if dragging and (input.UserInputType == Enum.UserInputType.MouseMovement
        or input.UserInputType == Enum.UserInputType.Touch) then
            local delta = input.Position - dragStart
            panel.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X,
                startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end)

    return { gui = gui, panel = panel, row = row, openBtn = openBtn, closeBtn = closeBtn }
                        end

-- ================= BOOT =================
local ui = makeGui()
local row = ui.row

-- checkpoint & teleport dulu
local rTp = row("Teleport Checkpoint", "button")
rTp._onClick = function()
    task.spawn(function() Checkpoint.teleportNext() end)
end

local rScan = row("Scan Checkpoints", "button")
rScan._onClick = function()
    Checkpoint.debugScan()
end

local rTpNext = row("Teleport Next CP", "button")
rTpNext._onClick = function()
    task.spawn(function()
        local list = Checkpoint.scan()
        if #list > 0 then
            for _, p in ipairs(list) do
                Checkpoint.teleportTo(p)
                task.wait(cfg.teleport_delay)
            end
        end
    end)
end

local rEvade = row("Evade", "toggle")
rEvade._onToggle = function(v) if v then Evade.run() end end
rEvade.SetToggle(true)

local rSpeed = row("Speed / Jump", "toggle")
rSpeed._onToggle = function(v)
    if v then Movement.applySpeed()
    else
        local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
        if hum then hum.WalkSpeed = 16 hum.JumpPower = 50 end
    end
end
rSpeed.SetToggle(true)

local rFly = row("Fly", "toggle")
rFly._onToggle = function(v) Movement.setFly(v) end

local rNoclip = row("Noclip", "toggle")
rNoclip._onToggle = function(v) Movement.setNoclip(v) end

local rInfJump = row("Infinite Jump", "toggle")
rInfJump._onToggle = function(v) Movement.setInfJump(v) end

local rAntiAFK = row("Anti AFK", "toggle")
rAntiAFK._onToggle = function(v) if v then Anti.antiAFK() end end
rAntiAFK.SetToggle(true)

local rESP = row("ESP Player", "toggle")
rESP._onToggle = function(v) ESP.toggle(v) end

local rKick = row("Antikick", "toggle")
rKick._onToggle = function(v) cfg.antikick = v if v then Anti.hookKick() end end
rKick.SetToggle(true)

local rRejoin = row("Autorejoin", "toggle")
rRejoin._onToggle = function(v) cfg.autorejoin.enabled = v end
rRejoin.SetToggle(true)

local rKorblox = row("Korblox", "toggle")
rKorblox._onToggle = function(v)
    cfg.korblox = v
    Avatar.setKorblox(v)
end

local rHeadless = row("Headless", "toggle")
rHeadless._onToggle = function(v)
    cfg.headless = v
    Avatar.setHeadless(v)
end

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -28, 0, 20)
status.Position = UDim2.new(0, 14, 1, -28)
status.BackgroundTransparency = 1
status.Text = "idle"
status.TextColor3 = Color3.fromRGB(120, 120, 130)
status.Font = Enum.Font.Code
status.TextSize = 10
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = panel

task.spawn(function()
    while task.wait(0.5) do
        local list = Checkpoint.scan()
        status.Text = string.format("checkpoints: %d", #list)
    end
end)

task.spawn(function()
    task.wait(0.5)
    Evade.run()
    Anti.hookKick()
    Anti.watch()
    Anti.antiAFK()
    Movement.applySpeed()
    Avatar.watch()
end)

print("[VEL] loaded — AVEL build, ollie bench")
