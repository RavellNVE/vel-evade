-- VEL_Full_Loader.lua — AVEL build, ollie bench
-- hub gui + bypass + checkpoint + 1 slot save pos + hotkey H + auto carry + tp downed + esp status + movement + combat + visual + unlock + auto win + farm + misc

local cfg = {
    teleport_delay = 0.12,
    teleport_step = 18,
    teleport_step_wait = 0.03,
    movement = { walk = 32, jump = 80, hip = 2 },
    fly_speed = 60,
    slide = { speed = 90, keep = true },
    bhop = { jump = 85, speed_mult = 1.15 },
    edash = { distance = 45, duration = 0.12 },
    antilag = {
        quality = 1,
        clear_effects = true,
        shadows = false,
        terrain = true,
        clear_billboards = true,
        clear_highlights = true,
    },
    autorejoin = { enabled = true, delay = 4, max = 8 },
    korblox_mesh = "rbxassetid://9021806673",
    headless_mesh = "rbxassetid://11159455425",
    autowin_height = 250,
    combat = { hitbox_size = 6, attack_cooldown = 0.08, stamina_attr = "Stamina" },
    farm = {
        interval = 1.5,
        keywords = {
            "token", "coin", "currency", "cash", "money", "gem", "crystal",
            "reward", "claim", "collect", "daily", "quest", "mission",
            "box", "crate", "chest", "spin", "wheel", "bonus", "gift",
        },
    },
    save_file = "vel_savedpos.txt",
    carry = {
        radius = 150,
        offset = Vector3.new(3, 0, 0),
    },
}

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UIS = game:GetService("UserInputService")
local TS = game:GetService("TeleportService")
local RS = game:GetService("ReplicatedStorage")
local Lighting = game:GetService("Lighting")
local lp = Players.LocalPlayer

-- ================= CHECKPOINT + 1 SLOT SAVE POS =================
local savedPositions = {}
local hKeyEnabled = false

local function persistSave()
    if not writefile then return end
    local cf = savedPositions[1]
    if not cf then return end
    local p = cf.Position
    pcall(function() writefile(cfg.save_file, string.format("1|%f|%f|%f", p.X, p.Y, p.Z)) end)
end

local function loadPersisted()
    if not (isfile and readfile) then return end
    local ok, exists = pcall(isfile, cfg.save_file)
    if not ok or not exists then return end
    local ok2, content = pcall(readfile, cfg.save_file)
    if not ok2 or not content then return end
    local slot, x, y, z = content:match("(%d+)|([%d%.%-]+)|([%d%.%-]+)|([%d%.%-]+)")
    if slot then
        savedPositions[1] = CFrame.new(tonumber(x), tonumber(y), tonumber(z))
        print("[VEL] loaded saved pos from file")
    end
end

local function savePosition()
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    savedPositions[1] = hrp.CFrame
    persistSave()
    print("[VEL] saved pos", tostring(hrp.Position))
end

local function gotoPosition()
    local cf = savedPositions[1]
    if not cf then warn("[VEL] no saved pos") return end
    local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not hrp then return end
    hrp.CFrame = cf
    print("[VEL] teleported to saved pos")
end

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

-- ================= KNOCK DETECTION =================
local function isKnocked(player)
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

-- ================= EVADE / BYPASS =================
local hookedState, hookedSpeed, clearedConns, hookedHealth = false, false, false, false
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
    local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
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

local function spoofHealth()
    if hookedHealth then return end
    local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
    if not hum then return end
    hookedHealth = true
    pcall(function()
        local mt = getrawmetatable(hum)
        if mt and setreadonly then setreadonly(mt, false) end
        if mt then
            local old = mt.__index
            mt.__index = function(self, k)
                if k == "Health" then return 100 end
                return old(self, k)
            end
        end
        if setreadonly then setreadonly(mt, true) end
    end)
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
                                warn("[VEL] blocked remote:", obj:GetFullName())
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
    spoofHealth()
    hookKickRemotes()
end

-- ================= MOVEMENT =================
local flyConn, flyBV, noclipConn, infJumpConn
local slideConn, bhopConn, edashConn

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

local function setInfSlide(v)
    if v then
        if slideConn then return end
        slideConn = RunService.Heartbeat:Connect(function()
            local char = lp.Character
            local hum = char and char:FindFirstChild("Humanoid")
            local hrp = char and char:FindFirstChild("HumanoidRootPart")
            if not hum or not hrp then return end
            if hum:GetState() == Enum.HumanoidStateType.Running then
                pcall(function() hum:ChangeState(Enum.HumanoidStateType.Swimming) end)
            end
            if cfg.slide.keep then hum.WalkSpeed = cfg.slide.speed end
        end)
    elseif slideConn then
        slideConn:Disconnect() slideConn = nil
        local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
        if hum then hum.WalkSpeed = cfg.movement.walk end
    end
end

local function setBhop(v)
    if v then
        if bhopConn then return end
        bhopConn = RunService.Heartbeat:Connect(function()
            local char = lp.Character
            local hum = char and char:FindFirstChild("Humanoid")
            if not hum then return end
            if hum.FloorMaterial ~= Enum.Material.Air then
                hum.JumpPower = cfg.bhop.jump
                hum:ChangeState(Enum.HumanoidStateType.Jumping)
                hum.WalkSpeed = math.min(hum.WalkSpeed * cfg.bhop.speed_mult, 200)
            end
        end)
    elseif bhopConn then
        bhopConn:Disconnect() bhopConn = nil
    end
end

local edashRunning = false
local function doEDash()
    if edashRunning then return end
    edashRunning = true
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local cam = workspace.CurrentCamera
    if not hrp or not cam then edashRunning = false return end
    local dir = Vector3.new(0, 0, 0)
    for _, key in ipairs(UIS:GetKeysPressed()) do
        if key.KeyCode == Enum.KeyCode.W then dir += cam.CFrame.LookVector end
        if key.KeyCode == Enum.KeyCode.S then dir -= cam.CFrame.LookVector end
        if key.KeyCode == Enum.KeyCode.A then dir -= cam.CFrame.RightVector end
        if key.KeyCode == Enum.KeyCode.D then dir += cam.CFrame.RightVector end
    end
    if dir.Magnitude < 0.1 then dir = cam.CFrame.LookVector end
    dir = dir.Unit
    local startPos = hrp.Position
    local steps = 12
    for i = 1, steps do
        if not hrp or not hrp.Parent then break end
        local pos = startPos + dir * (cfg.edash.distance * (i / steps))
        hrp.CFrame = CFrame.new(pos)
        task.wait(cfg.edash.duration / steps)
    end
    edashRunning = false
end

local function setEDashLoop(v)
    if v then
        if edashConn then return end
        edashConn = UIS.InputBegan:Connect(function(input, gpe)
            if gpe then return end
            if input.KeyCode == Enum.KeyCode.Q then doEDash() end
        end)
    elseif edashConn then
        edashConn:Disconnect() edashConn = nil
    end
end

-- ================= AUTO CARRY + TP DOWNED =================
local carryConn = nil
local carryEnabled = false

local function findCarryRemotes()
    local out = {}
    for _, c in ipairs({RS, game:GetService("ReplicatedFirst"), workspace}) do
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                local n = d.Name:lower()
                if n:find("carry") or n:find("pickup") or n:find("grab")
                or n:find("revive") or n:find("heal") or n:find("rescue") then
                    table.insert(out, d)
                end
            end
        end
    end
    return out
end

local function fireCarryRemotes(targetPlayer)
    local list = findCarryRemotes()
    for _, r in ipairs(list) do
        pcall(function()
            if r:IsA("RemoteEvent") then
                r:FireServer(targetPlayer)
                r:FireServer(targetPlayer.Character)
            elseif r:IsA("RemoteFunction") then
                r:InvokeServer(targetPlayer)
                r:InvokeServer(targetPlayer.Character)
            end
        end)
    end
end

local function startAutoCarry()
    if carryEnabled then return end
    carryEnabled = true
    carryConn = RunService.Heartbeat:Connect(function()
        local myChar = lp.Character
        local myHrp = myChar and myChar:FindFirstChild("HumanoidRootPart")
        if not myHrp then return end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Character then
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                if hrp and isKnocked(p) then
                    local dist = (hrp.Position - myHrp.Position).Magnitude
                    if dist <= cfg.carry.radius then
                        fireCarryRemotes(p)
                        pcall(function()
                            local targetPos = myHrp.Position + myHrp.CFrame.RightVector * cfg.carry.offset.X
                                + myHrp.CFrame.UpVector * cfg.carry.offset.Y
                                + myHrp.CFrame.LookVector * cfg.carry.offset.Z
                            hrp.CFrame = CFrame.new(targetPos)
                        end)
                    end
                end
            end
        end
    end)
    print("[VEL] auto carry ON")
end

local function stopAutoCarry()
    if not carryEnabled then return end
    carryEnabled = false
    if carryConn then carryConn:Disconnect() carryConn = nil end
    print("[VEL] auto carry OFF")
end

local function teleportToNearestDowned()
    local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    if not myHrp then return end
    local best, bestDist = nil, math.huge
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= lp and p.Character then
            local hrp = p.Character:FindFirstChild("HumanoidRootPart")
            if hrp and isKnocked(p) then
                local d = (hrp.Position - myHrp.Position).Magnitude
                if d < bestDist then best, bestDist = p, d end
            end
        end
    end
    if not best then warn("[VEL] no downed player") return end
    local hrp = best.Character:FindFirstChild("HumanoidRootPart")
    if hrp then
        task.spawn(function()
            teleportStepped(hrp.Position + Vector3.new(0, 3, 0))
        end)
        print("[VEL] TP downed:", best.Name)
    end
end

-- ================= ANTI LAG =================
local antiLagSaved = { quality = nil, effects = {}, hiddenGui = {}, highlights = {}, terrain = {} }

local function setShadows()
    pcall(function()
        Lighting.GlobalShadows = false
        for _, d in ipairs(Lighting:GetDescendants()) do
            if d:IsA("SunRaysEffect") or d:IsA("BloomEffect") or d:IsA("BlurEffect") then
                d.Enabled = false
            end
        end
    end)
end

local function clearEffects()
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Fire")
        or d:IsA("Sparkles") or d:IsA("PointLight") or d:IsA("SpotLight")
        or d:IsA("SurfaceLight") or d:IsA("Beam") then
            antiLagSaved.effects[d] = d.Enabled
            pcall(function() d.Enabled = false end)
        end
    end
end

local function clearHighlights()
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Highlight") then
            antiLagSaved.highlights[d] = d.Enabled
            d.Enabled = false
        end
    end
end

local function clearBillboards()
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("BillboardGui") and d.Name ~= "VEL_ESP" then
            antiLagSaved.hiddenGui[d] = d.Enabled
            d.Enabled = false
        end
    end
end

local function lowerTerrain()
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
end

local function setAntiLag(v)
    if v then
        pcall(function()
            local s = settings()
            antiLagSaved.quality = s.Rendering.QualityLevel
            s.Rendering.QualityLevel = Enum.QualityLevel.Level01
        end)
        setShadows()
        if cfg.antilag.clear_effects then clearEffects() end
        if cfg.antilag.clear_highlights then clearHighlights() end
        if cfg.antilag.clear_billboards then clearBillboards() end
        if cfg.antilag.terrain then lowerTerrain() end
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

-- ================= COMBAT =================
local combatConn
local combatState = { hitbox = false, autoParry = false, fastAttack = false, antiStun = false, antiFling = false, antiVoid = false, infStamina = false }

local function expandHitbox(v)
    combatState.hitbox = v
    local char = lp.Character
    if not char then return end
    for _, d in ipairs(char:GetDescendants()) do
        if d:IsA("BasePart") then
            local og = d:FindFirstChild("VEL_Hitbox")
            if v then
                if not og then
                    local mesh = Instance.new("SpecialMesh")
                    mesh.Name = "VEL_Hitbox"
                    mesh.MeshType = Enum.MeshType.Brick
                    mesh.Scale = Vector3.new(cfg.combat.hitbox_size, cfg.combat.hitbox_size, cfg.combat.hitbox_size)
                    mesh.Parent = d
                end
            elseif og then
                og:Destroy()
            end
        end
    end
end

local function setAutoParry(v)
    combatState.autoParry = v
    if not v then
        if combatConn then combatConn:Disconnect() combatConn = nil end
        return
    end
    if combatConn then return end
    combatConn = RunService.Heartbeat:Connect(function()
        local char = lp.Character
        if not char then return end
        local myHrp = char:FindFirstChild("HumanoidRootPart")
        if not myHrp then return end
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= lp and p.Character then
                local hrp = p.Character:FindFirstChild("HumanoidRootPart")
                if hrp and (hrp.Position - myHrp.Position).Magnitude < 12 then
                    pcall(function()
                        local combatRemote = RS:FindFirstChild("Combat", true) or RS:FindFirstChild("Parry", true)
                        if combatRemote and combatRemote:IsA("RemoteEvent") then combatRemote:FireServer() end
                    end)
                end
            end
        end
    end)
end

local function setFastAttack(v)
    combatState.fastAttack = v
    if v then
        task.spawn(function()
            while combatState.fastAttack do
                local mouse = lp:GetMouse()
                if mouse and mouse.Target and mouse.Target:IsA("BasePart") then
                    pcall(function()
                        for _, r in ipairs(RS:GetChildren()) do
                            local nm = r.Name:lower()
                            if nm:find("attack") or nm:find("hit") then
                                if r:IsA("RemoteEvent") then r:FireServer() end
                            end
                        end
                    end)
                end
                task.wait(cfg.combat.attack_cooldown)
            end
        end)
    end
end

local function setAntiStun(v)
    combatState.antiStun = v
    if v then
        task.spawn(function()
            while combatState.antiStun do
                local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
                if hum then
                    pcall(function()
                        hum.PlatformStand = false
                        hum.Sit = false
                        hum:ChangeState(Enum.HumanoidStateType.GettingUp)
                    end)
                end
                task.wait(0.1)
            end
        end)
    end
end

local function setAntiFling(v)
    combatState.antiFling = v
    if v then
        task.spawn(function()
            while combatState.antiFling do
                local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                if hrp and hrp.AssemblyLinearVelocity.Magnitude > 500 then
                    pcall(function() hrp.AssemblyLinearVelocity = Vector3.new(0, 0, 0) end)
                end
                task.wait(0.1)
            end
        end)
    end
end

local function setAntiVoid(v)
    combatState.antiVoid = v
    if v then
        task.spawn(function()
            while combatState.antiVoid do
                local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
                if hrp and hrp.Position.Y < -10 then
                    pcall(function() hrp.CFrame = CFrame.new(0, 50, 0) end)
                end
                task.wait(0.2)
            end
        end)
    end
end

local function setInfStamina(v)
    combatState.infStamina = v
    if v then
        task.spawn(function()
            while combatState.infStamina do
                local char = lp.Character
                if char then
                    for _, d in ipairs(char:GetDescendants()) do
                        pcall(function()
                            if d:GetAttribute(cfg.combat.stamina_attr) then
                                d:SetAttribute(cfg.combat.stamina_attr, 999999)
                            end
                        end)
                    end
                end
                task.wait(0.5)
            end
        end)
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
    Players.PlayerRemoving:Connect(function(p) if p == lp then doRejoin() end end)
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

-- ================= ESP (status warna + distance) =================
local espConn = nil
local espEnabled = false

local function updateESPLabel(p, bb)
    local tl = bb:FindFirstChild("VEL_Name")
    if not tl then return end
    local down = isKnocked(p)
    local myHrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
    local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
    local dist = ""
    if myHrp and hrp then
        dist = string.format(" [%d]", math.floor((hrp.Position - myHrp.Position).Magnitude))
    end
    if down then
        tl.Text = p.Name .. " [DOWN]" .. dist
        tl.TextColor3 = Color3.fromRGB(255, 60, 60)
    else
        tl.Text = p.Name .. dist
        tl.TextColor3 = Color3.fromRGB(255, 255, 255)
    end
end

local function toggleESP(v)
    espEnabled = v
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
                        updateESPLabel(p, bb)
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

-- ================= AVATAR =================
local korbloxSaved, headlessSaved = nil, nil

local function setHeadless(v)
    local char = lp.Character
    if not char then return end
    local head = char:FindFirstChild("Head")
    if not head then return end

    if v then
        char:SetAttribute("VEL_AvatarLocked", true)
        if not headlessSaved then
            headlessSaved = { headTrans = head.Transparency, hidden = {}, faces = {} }
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("Accessory") or d:IsA("Accoutrement") then
                    local handle = d:FindFirstChild("Handle")
                    table.insert(headlessSaved.hidden, {
                        obj = d,
                        trans = handle and handle.Transparency or 0,
                        ltm = handle and handle.LocalTransparencyModifier or 0,
                    })
                    if handle then
                        handle.Transparency = 1
                        handle.LocalTransparencyModifier = 1
                    end
                end
            end
            for _, d in ipairs(head:GetDescendants()) do
                if d:IsA("Decal") or d:IsA("Texture") then
                    table.insert(headlessSaved.faces, { obj = d, trans = d.Transparency })
                    d.Transparency = 1
                elseif d:IsA("SpecialMesh") then
                    table.insert(headlessSaved.faces, { obj = d, scale = d.Scale })
                    d.Scale = Vector3.new(0, 0, 0)
                end
            end
        end
        head.Transparency = 1
        for _, d in ipairs(char:GetDescendants()) do
            if d:IsA("Decal") and d.Name == "face" then d.Transparency = 1 end
        end
    else
        if headlessSaved then
            head.Transparency = headlessSaved.headTrans or 0
            for _, h in ipairs(headlessSaved.hidden) do
                if h.obj and h.obj.Parent then
                    local handle = h.obj:FindFirstChild("Handle")
                    if handle then
                        handle.Transparency = h.trans
                        handle.LocalTransparencyModifier = h.ltm
                    end
                end
            end
            for _, f in ipairs(headlessSaved.faces) do
                if f.obj and f.obj.Parent then
                    if f.trans ~= nil then f.obj.Transparency = f.trans end
                    if f.scale then f.obj.Scale = f.scale end
                end
            end
            headlessSaved = nil
        else
            head.Transparency = 0
        end
        if not cfg.korblox then char:SetAttribute("VEL_AvatarLocked", nil) end
    end
end

local function setKorblox(v)
    local char = lp.Character
    if not char then return end
    local legParts = {}
    for _, n in ipairs({"Right Leg", "RightUpperLeg", "RightLowerLeg", "RightFoot", "Right Foot"}) do
        local p = char:FindFirstChild(n)
        if p then table.insert(legParts, p) end
    end

    if v then
        char:SetAttribute("VEL_AvatarLocked", true)
        if not korbloxSaved then
            korbloxSaved = { parts = {}, shirtTrans = nil, pantsTrans = nil, hiddenTex = {} }
            local shirt = char:FindFirstChildOfClass("Shirt")
            local pants = char:FindFirstChildOfClass("Pants")
            if shirt then korbloxSaved.shirtTrans = shirt.Transparency shirt.Transparency = 0.8 end
            if pants then korbloxSaved.pantsTrans = pants.Transparency pants.Transparency = 0.8 end
            for _, p in ipairs(legParts) do
                local oldMesh = p:FindFirstChildOfClass("SpecialMesh")
                local savedMesh = nil
                if oldMesh then
                    savedMesh = { MeshType = oldMesh.MeshType, MeshId = oldMesh.MeshId, Scale = oldMesh.Scale, Name = oldMesh.Name }
                    oldMesh:Destroy()
                end
                table.insert(korbloxSaved.parts, { part = p, color = p.Color, material = p.Material, mesh = savedMesh })
            end
            for _, d in ipairs(char:GetDescendants()) do
                if d:IsA("Decal") or d:IsA("Texture") then
                    local nm = d.Name:lower()
                    if nm:find("pant") or nm:find("leg") or nm:find("shoe") then
                        table.insert(korbloxSaved.hiddenTex, { obj = d, trans = d.Transparency })
                        d.Transparency = 1
                    end
                end
            end
        end
        for _, p in ipairs(legParts) do
            p.Color = Color3.fromRGB(0, 0, 0)
            p.Material = Enum.Material.SmoothPlastic
            if not p:FindFirstChild("VEL_KorbloxMesh") then
                local mesh = Instance.new("SpecialMesh")
                mesh.Name = "VEL_KorbloxMesh"
                mesh.MeshType = Enum.MeshType.FileMesh
                mesh.MeshId = cfg.korblox_mesh
                mesh.Scale = Vector3.new(1, 1, 1)
                mesh.Parent = p
            end
        end
    else
        if korbloxSaved then
            for _, saved in ipairs(korbloxSaved.parts) do
                local p = saved.part
                if p and p.Parent then
                    p.Color = saved.color
                    p.Material = saved.material
                    local cur = p:FindFirstChild("VEL_KorbloxMesh")
                    if cur then cur:Destroy() end
                    if saved.mesh then
                        local m = Instance.new("SpecialMesh")
                        m.Name = saved.mesh.Name
                        m.MeshType = saved.mesh.MeshType
                        m.MeshId = saved.mesh.MeshId
                        m.Scale = saved.mesh.Scale
                        m.Parent = p
                    end
                end
            end
            local shirt = char:FindFirstChildOfClass("Shirt")
            local pants = char:FindFirstChildOfClass("Pants")
            if shirt and korbloxSaved.shirtTrans then shirt.Transparency = korbloxSaved.shirtTrans end
            if pants and korbloxSaved.pantsTrans then pants.Transparency = korbloxSaved.pantsTrans end
            for _, h in ipairs(korbloxSaved.hiddenTex) do
                if h.obj and h.obj.Parent then h.obj.Transparency = h.trans end
            end
            korbloxSaved = nil
        else
            for _, p in ipairs(legParts) do
                local cur = p:FindFirstChild("VEL_KorbloxMesh")
                if cur then cur:Destroy() end
            end
        end
        if not cfg.headless then char:SetAttribute("VEL_AvatarLocked", nil) end
    end
end

-- ================= UNLOCK ALL =================
local unlockState = {
    active = false,
    savedAttrs = {},
    savedAnims = {},
    savedLights = {},
    loopThread = nil,
}

local ATTR_NAMES = {
    "Locked", "Unlocked", "Equipped", "Owned", "Purchased", "Available",
    "Disabled", "Hidden", "Visible", "Claimed", "Active", "Enabled",
}

local function scanAllContainers()
    local containers = {}
    for _, c in ipairs({
        workspace,
        RS,
        game:GetService("ReplicatedFirst"),
        lp:FindFirstChild("PlayerGui"),
        game:GetService("StarterGui"),
        game:GetService("StarterPack"),
    }) do
        if c then table.insert(containers, c) end
    end
    return containers
end

local function unlockContainerVisual(root)
    if not root then return end
    local avatarLocked = lp.Character and lp.Character:GetAttribute("VEL_AvatarLocked")
    for _, d in ipairs(root:GetDescendants()) do
        if d:IsA("Animation") then
            unlockState.savedAnims[d] = d.Disabled
            pcall(function() d.Disabled = false end)
        end
        if d:IsA("Tool") then
            if not d:FindFirstChild("VEL_Unlocked") then
                local flag = Instance.new("BoolValue")
                flag.Name = "VEL_Unlocked"
                flag.Parent = d
            end
        end
        for _, attr in ipairs(ATTR_NAMES) do
            local ok, val = pcall(function() return d:GetAttribute(attr) end)
            if ok and val ~= nil then
                unlockState.savedAttrs[d] = unlockState.savedAttrs[d] or {}
                if unlockState.savedAttrs[d][attr] == nil then
                    unlockState.savedAttrs[d][attr] = val
                end
                local newVal
                if attr == "Locked" or attr == "Disabled" or attr == "Hidden" then
                    newVal = false
                else
                    newVal = true
                end
                pcall(function() d:SetAttribute(attr, newVal) end)
            end
        end
        if not avatarLocked and (d:IsA("Light") or d:IsA("Decal") or d:IsA("Texture")) then
            if unlockState.savedLights[d] == nil then
                unlockState.savedLights[d] = d:IsA("Light") and d.Enabled or d.Transparency
            end
            pcall(function()
                if d:IsA("Light") then d.Enabled = true
                else d.Transparency = 0 end
            end)
        end
    end
end

local function forcePlayAllEmotes()
    local char = lp.Character
    local hum = char and char:FindFirstChild("Humanoid")
    if not hum then return end
    for _, d in ipairs(RS:GetDescendants()) do
        if d:IsA("Animation") then
            pcall(function()
                local anim = Instance.new("Animation")
                anim.AnimationId = d.AnimationId
                local track = hum:LoadAnimation(anim)
                track:Play()
                task.wait(0.35)
                track:Stop()
                anim:Destroy()
            end)
        end
    end
end

local function unlockAllVisual()
    if unlockState.active then return end
    unlockState.active = true

    for _, c in ipairs(scanAllContainers()) do
        unlockContainerVisual(c)
    end

    local pg = lp:FindFirstChild("PlayerGui")
    if pg then
        for _, g in ipairs(pg:GetDescendants()) do
            if g:IsA("GuiButton") then
                unlockState.savedAttrs[g] = unlockState.savedAttrs[g] or {}
                if unlockState.savedAttrs[g].Visible == nil then
                    unlockState.savedAttrs[g].Visible = g.Visible
                end
                pcall(function() g.Visible = true end)
            end
        end
    end

    unlockState.loopThread = task.spawn(function()
        while unlockState.active do
            task.wait(2)
            for _, c in ipairs(scanAllContainers()) do
                unlockContainerVisual(c)
            end
        end
    end)

    forcePlayAllEmotes()
    print("[VEL] unlock all visual applied (client only)")
end

local function revertUnlockAllVisual()
    if not unlockState.active then return end
    unlockState.active = false
    if unlockState.loopThread then
        task.cancel(unlockState.loopThread)
        unlockState.loopThread = nil
    end

    for d, attrs in pairs(unlockState.savedAttrs) do
        if d and d.Parent then
            for attr, val in pairs(attrs) do
                if attr == "Visible" then
                    pcall(function() d.Visible = val end)
                else
                    pcall(function() d:SetAttribute(attr, val) end)
                end
            end
        end
    end
    unlockState.savedAttrs = {}

    for d, val in pairs(unlockState.savedAnims) do
        if d and d.Parent then pcall(function() d.Disabled = val end) end
    end
    unlockState.savedAnims = {}

    for d, val in pairs(unlockState.savedLights) do
        if d and d.Parent then
            pcall(function()
                if d:IsA("Light") then d.Enabled = val
                else d.Transparency = val end
            end)
        end
    end
    unlockState.savedLights = {}

    print("[VEL] unlock all visual reverted")
end

-- ================= AUTO WIN =================
local autoWinState = { active = false, conn = nil, bodyPos = nil, bodyGyro = nil, savedCFrame = nil, savedWalkSpeed = nil }

local function stopAutoWin()
    if not autoWinState.active then return end
    autoWinState.active = false
    if autoWinState.conn then autoWinState.conn:Disconnect() autoWinState.conn = nil end
    if autoWinState.bodyPos then autoWinState.bodyPos:Destroy() autoWinState.bodyPos = nil end
    if autoWinState.bodyGyro then autoWinState.bodyGyro:Destroy() autoWinState.bodyGyro = nil end
    local char = lp.Character
    local hum = char and char:FindFirstChild("Humanoid")
    if hum then
        hum.PlatformStand = false
        hum.WalkSpeed = autoWinState.savedWalkSpeed or 16
    end
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    if hrp and autoWinState.savedCFrame then hrp.CFrame = autoWinState.savedCFrame end
    print("[VEL] auto win OFF")
end

local function startAutoWin()
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local hum = char and char:FindFirstChild("Humanoid")
    if not hrp or not hum then return end
    autoWinState.active = true
    autoWinState.savedCFrame = hrp.CFrame
    autoWinState.savedWalkSpeed = hum.WalkSpeed

    local targetPos = Vector3.new(hrp.Position.X, hrp.Position.Y + cfg.autowin_height, hrp.Position.Z)
    local cur = hrp.Position
    local diff = targetPos - cur
    local steps = math.ceil(diff.Magnitude / 20)
    for i = 1, steps do
        if not autoWinState.active then return end
        if not hrp or not hrp.Parent then return end
        local pos = cur + diff.Unit * math.min(20 * i, diff.Magnitude)
        hrp.CFrame = CFrame.new(pos)
        task.wait(0.03)
    end

    local bp = Instance.new("BodyPosition")
    bp.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bp.Position = targetPos
    bp.D = 500
    bp.P = 10000
    bp.Parent = hrp
    autoWinState.bodyPos = bp

    local bg = Instance.new("BodyGyro")
    bg.MaxTorque = Vector3.new(1e5, 1e5, 1e5)
    bg.CFrame = hrp.CFrame
    bg.Parent = hrp
    autoWinState.bodyGyro = bg

    hum.PlatformStand = true
    hum.WalkSpeed = 0

    autoWinState.conn = RunService.Heartbeat:Connect(function()
        if not autoWinState.active then return end
        local c = lp.Character
        local h = c and c:FindFirstChild("HumanoidRootPart")
        local humanoid = c and c:FindFirstChild("Humanoid")
        if not h or not humanoid then stopAutoWin() return end
        bp.Position = targetPos
        bg.CFrame = CFrame.new(targetPos)
        if humanoid.Health <= 0 then stopAutoWin() end
    end)
    print("[VEL] auto win ON — height:", cfg.autowin_height)
end

-- ================= FARM TOKEN =================
local farmState = { running = false, fired = 0, lastStatus = "idle" }

local function findFarmRemotes()
    local out = {}
    for _, c in ipairs({RS, game:GetService("ReplicatedFirst"), workspace}) do
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                local n = d.Name:lower()
                for _, kw in ipairs(cfg.farm.keywords) do
                    if n:find(kw) then
                        table.insert(out, d)
                        break
                    end
                end
            end
        end
    end
    return out
end

local function fireFarmRemotes()
    local list = findFarmRemotes()
    if #list == 0 then
        farmState.lastStatus = "no remote"
        return 0
    end
    local fired = 0
    for _, r in ipairs(list) do
        pcall(function()
            if r:IsA("RemoteEvent") then
                r:FireServer()
                r:FireServer(true)
                r:FireServer("claim")
                r:FireServer("collect")
            elseif r:IsA("RemoteFunction") then
                r:InvokeServer()
                r:InvokeServer(true)
                r:InvokeServer("claim")
            end
        end)
        fired += 1
    end
    farmState.fired += fired
    farmState.lastStatus = "fired " .. fired
    return fired
end

local function stopFarm()
    if not farmState.running then return end
    farmState.running = false
    farmState.lastStatus = "stopped"
    print("[VEL] farm OFF — total fired:", farmState.fired)
end

local function startFarm()
    if farmState.running then return end
    farmState.running = true
    farmState.fired = 0
    farmState.lastStatus = "running"
    task.spawn(function()
        while farmState.running do
            pcall(fireFarmRemotes)
            task.wait(cfg.farm.interval)
        end
    end)
    print("[VEL] farm ON — interval:", cfg.farm.interval)
end

-- ================= REMOTE HUNTER =================
local function remoteHunter()
    local all = {}
    for _, c in ipairs({RS, game:GetService("ReplicatedFirst"), workspace}) do
        for _, d in ipairs(c:GetDescendants()) do
            if d:IsA("RemoteEvent") or d:IsA("RemoteFunction") then
                table.insert(all, d:GetFullName() .. " [" .. d.ClassName .. "]")
            end
        end
    end
    print("[VEL] remotes:", #all)
    for i = 1, math.min(#all, 50) do print(i, all[i]) end
end

-- respawn
lp.CharacterAdded:Connect(function()
    task.wait(0.4)
    hookedState, hookedSpeed, clearedConns, hookedHealth = false, false, false, false
    korbloxSaved, headlessSaved = nil, nil
    pcall(runEvade)
    pcall(applySpeed)
    if cfg.korblox then setKorblox(true) end
    if cfg.headless then setHeadless(true) end
end)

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
panel.Size = UDim2.new(0, 380, 0, 340)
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
    { name = "Unlock All", items = {
        { label = "Unlock All",  kind = "toggle", on = function(v)
            if v then unlockAllVisual() else revertUnlockAllVisual() end
        end },
        { label = "Auto Win",    kind = "toggle", on = function(v)
            if v then startAutoWin() else stopAutoWin() end
        end },
        { label = "Remote List", kind = "button", fn = function() remoteHunter() end },
    }},
    { name = "Farm", items = {
        { label = "Farm Token",  kind = "toggle", on = function(v)
            if v then startFarm() else stopFarm() end
        end },
        { label = "Farm Now",    kind = "button", fn = function() fireFarmRemotes() end },
        { label = "Farm Info",   kind = "button", fn = function()
            local list = findFarmRemotes()
            print("[VEL] farm remotes:", #list)
            for i, r in ipairs(list) do
                if i <= 30 then print(i, r:GetFullName()) end
            end
        end },
    }},
    { name = "Checkpoint", items = {
        { label = "Teleport CP",  kind = "button", fn = function() task.spawn(teleportAll) end },
        { label = "Scan CP",      kind = "button", fn = function() debugScan() end },
        { label = "Save Pos",     kind = "button", fn = function() savePosition() end },
        { label = "Go Saved Pos", kind = "button", fn = function() gotoPosition() end },
        { label = "Hotkey H ON",  kind = "toggle", on = function(v)
            hKeyEnabled = v
            if hBtn then hBtn.Visible = v end
        end },
    }},
    { name = "Movement", items = {
        { label = "Speed",    kind = "toggle", default = true, on = function(v)
            if v then applySpeed() else
                local hum = lp.Character and lp.Character:FindFirstChild("Humanoid")
                if hum then hum.WalkSpeed = 16 hum.JumpPower = 50 end
            end
        end },
        { label = "Fly",      kind = "toggle", on = function(v) setFly(v) end },
        { label = "Noclip",   kind = "toggle", on = function(v) setNoclip(v) end },
        { label = "Inf Jump", kind = "toggle", on = function(v) setInfJump(v) end },
        { label = "Inf Slide", kind = "toggle", on = function(v) setInfSlide(v) end },
        { label = "Bhop",     kind = "toggle", on = function(v) setBhop(v) end },
        { label = "EDash",    kind = "toggle", on = function(v) setEDashLoop(v) end },
    }},
    { name = "Evade", items = {
        { label = "Evade",      kind = "toggle", default = true, on = function(v) if v then runEvade() end end },
        { label = "Antikick",   kind = "toggle", default = true, on = function(v) if v then hookKick() end end },
        { label = "Autorejoin", kind = "toggle", default = true, on = function(v) cfg.autorejoin.enabled = v end },
    }},
    { name = "Combat", items = {
        { label = "Hitbox Expand", kind = "toggle", on = function(v) expandHitbox(v) end },
        { label = "Auto Parry",    kind = "toggle", on = function(v) setAutoParry(v) end },
        { label = "Fast Attack",   kind = "toggle", on = function(v) setFastAttack(v) end },
        { label = "Anti Stun",     kind = "toggle", on = function(v) setAntiStun(v) end },
        { label = "Anti Fling",    kind = "toggle", on = function(v) setAntiFling(v) end },
        { label = "Anti Void",     kind = "toggle", on = function(v) setAntiVoid(v) end },
        { label = "Inf Stamina",   kind = "toggle", on = function(v) setInfStamina(v) end },
        { label = "Auto Carry",    kind = "toggle", on = function(v)
            if v then startAutoCarry() else stopAutoCarry() end
        end },
        { label = "TP Downed",     kind = "button", fn = function() teleportToNearestDowned() end },
    }},
    { name = "Visual", items = {
        { label = "ESP",      kind = "toggle", on = function(v) toggleESP(v) end },
        { label = "Korblox",  kind = "toggle", on = function(v) setKorblox(v) end },
        { label = "Headless", kind = "toggle", on = function(v) setHeadless(v) end },
    }},
    { name = "Misc", items = {
        { label = "Anti Lag", kind = "toggle", on = function(v) setAntiLag(v) end },
        { label = "Anti AFK", kind = "toggle", default = true, on = function() antiAFK() end },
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
        r.Size = UDim2.new(1, -8, 0, 26)
        r.Position = UDim2.new(0, 0, 0, (i - 1) * 29)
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
        lbl.TextSize = 10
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
            local state = false
            local function set(v)
                state = v
                sw.BackgroundColor3 = state and Color3.fromRGB(0, 195, 135) or Color3.fromRGB(55, 55, 65)
                knob.Position = state and UDim2.new(1, -15, 0.5, -6.5) or UDim2.new(0, 2, 0.5, -6.5)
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

hBtn.MouseButton1Click:Connect(function()
    gotoPosition()
end)

UIS.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if not hKeyEnabled then return end
    if input.KeyCode == Enum.KeyCode.H then
        gotoPosition()
    end
end)

closeBtn.MouseButton1Click:Connect(function()
    panel.Visible = false
    openBtn.Visible = true
end)
openBtn.MouseButton1Click:Connect(function()
    panel.Visible = true
    openBtn.Visible = false
end)

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -32, 0, 14)
status.Position = UDim2.new(0, 16, 1, -18)
status.BackgroundTransparency = 1
status.Text = "ready"
status.TextColor3 = Color3.fromRGB(115, 115, 125)
status.Font = Enum.Font.Code
status.TextSize = 9
status.TextXAlignment = Enum.TextXAlignment.Left
status.Parent = panel

task.spawn(function()
    while task.wait(0.5) do
        local ok, list = pcall(scanCheckpoints)
        local cpText = ok and ("cp: " .. #list) or "cp: err"
        if farmState.running then
            status.Text = cpText .. " | farm: " .. farmState.lastStatus .. " (" .. farmState.fired .. ")"
        else
            status.Text = cpText .. " | " .. farmState.lastStatus
        end
    end
end)

loadPersisted()

task.spawn(function()
    task.wait(0.5)
    pcall(runEvade)
    pcall(hookKick)
    pcall(watchRejoin)
    pcall(antiAFK)
    pcall(applySpeed)
end)

print("[VEL] loaded — AVEL build, EVADE")
