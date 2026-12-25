local RS = game:GetService("RunService")
local Players = game:GetService("Players")
local Rep = game:GetService("ReplicatedStorage")

local me = Players.LocalPlayer
local autoTarget = "USERNAME" -- change this

-- animations that are banned by games anticheat
local banned = {
    [11473894241] = true,
    [12070703723] = true,
}

local hide = sethiddenproperty
local setRad = setsimulationradius
local hasInst = InstanceHandle ~= nil

-- leftovers from debugging i didnt remove it im lazy asf
local dbg = false
local tries = 0
local lastPadX = 0

local FLING_TIME = 5
local SIT_HOLD = 0.45

local on = false
local tgt = nil
local tok = 0
local selfSit = false
local sitUntil = 0
local weld_t = 0
local loop1 = nil
local loop2 = nil
local hooks = {}
local tmpHooks = {}

local function drop(list)
    for _, c in ipairs(list) do
        pcall(c.Disconnect, c)
    end
    table.clear(list)
end

local function pickPlayer(name)
    if type(name) ~= "string" or name == "" then return nil end
    local lower = name:lower()
    local fuzzy
    for _, p in ipairs(Players:GetPlayers()) do
        if p == me then continue end
        if p.Name == name then return p end
        local n = p.Name:lower()
        if n == lower then
            fuzzy = fuzzy or p
        elseif n:find(lower, 1, true) or p.DisplayName:lower():find(lower, 1, true) then
            fuzzy = fuzzy or p
        end
    end
    return fuzzy
end

local function hopOff(hum, remote)
    if not hum or not hum.Parent then return end
    local seat = hum.SeatPart

    if remote and replicatesignal then
        if seat then
            pcall(replicatesignal, seat.RemoteDestroySeatWeld)
        end
        local wchair = workspace:FindFirstChild("woodchair")
        local wseat = wchair and wchair:FindFirstChild("Seat")
        if wseat and (seat == wseat or wseat.Occupant == hum) then
            pcall(replicatesignal, wseat.RemoteDestroySeatWeld)
        end
    end

    local was = seat ~= nil or hum.Sit
    hum.PlatformStand = false
    hum.Sit = false
    if was then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
        hum.Jump = true
        task.defer(function()
            if hum.Parent and not hum.SeatPart then
                hum.Jump = false
            end
        end)
    else
        hum.Jump = false
    end
end

local function weldFx(hum)
    local wchair = workspace:FindFirstChild("woodchair")
    local wseat = wchair and wchair:FindFirstChild("Seat")
    if wseat and replicatesignal then
        weld_t = os.clock()
        pcall(replicatesignal, wseat.RemoteCreateSeatWeld, hum)
    end

    local an = hum:FindFirstChildOfClass("Animator")
    if not an then return end
    local a = Instance.new("Animation")
    a.AnimationId = "rbxassetid://72042024"
    local tr = an:LoadAnimation(a)
    a:Destroy()
    tr:Play()
    tr:Stop(0)
end

local function doFling(mover, other, spin, launch, hnd, off)
    local oldSpin = mover.AssemblyAngularVelocity
    local oldLin = mover.AssemblyLinearVelocity

    mover.AssemblyLinearVelocity = launch
    mover.AssemblyAngularVelocity = spin
    local oc = other.CFrame
    mover.CFrame = CFrame.new(oc.X, oc.Y, oc.Z) * off
    RS.Heartbeat:Wait()
    if not mover.Parent or not other.Parent then return false end

    if hnd and hide then
        pcall(hide, mover, "PhysicsRepRootRef", hnd)
    end

    mover.AssemblyLinearVelocity = launch
    mover.AssemblyAngularVelocity = spin
    mover.CFrame = other.CFrame * off
    other.AssemblyAngularVelocity = Vector3.zero
    other.AssemblyLinearVelocity = Vector3.zero
    RS.RenderStepped:Wait()

    mover.AssemblyAngularVelocity = oldSpin
    mover.AssemblyLinearVelocity = oldLin
    return mover.Parent ~= nil and other.Parent ~= nil
end

-- main cleanup, called by halt, kick reset, thread exits.
local function halt()
    if not on then return false end

    on = false
    selfSit = false
    sitUntil = 0
    tgt = nil
    tok += 1

    if loop1 then pcall(task.cancel, loop1); loop1 = nil end
    if loop2 then pcall(task.cancel, loop2); loop2 = nil end

    drop(hooks)
    drop(tmpHooks)

    if setRad then
        pcall(setRad, 1000)
    elseif hide then
        pcall(hide, me, "SimulationRadius", 1000)
        pcall(hide, me, "MaximumSimulationRadius", 1000)
    end

    local ch = me.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local root = ch and ch:FindFirstChild("HumanoidRootPart")
    if root then
        root.AssemblyLinearVelocity = Vector3.zero
        root.AssemblyAngularVelocity = Vector3.zero
    end
    if hum and (hum.Sit or hum.SeatPart) then
        hopOff(hum, true)
    end

    -- fresh weld can pull us right back in keep kicking for a sec
    if os.clock() - weld_t < 1.5 then
        task.spawn(function()
            local stopAt = os.clock() + 1.2
            while not on and os.clock() < stopAt do
                local c = me.Character
                local h = c and c:FindFirstChildOfClass("Humanoid")
                if h and (h.Sit or h.SeatPart) then
                    hopOff(h, true)
                end
                wait(0.1)
            end
        end)
    end
    return true
end

-- target sat in a car hop into another seat of the same car
local function victimSat(tHum)
    local mine = me.Character and me.Character:FindFirstChildOfClass("Humanoid")
    if not mine then return end

    local seat = tHum.SeatPart
    if not seat or not seat:IsA("VehicleSeat") then return end

    local mdl = seat.Parent and seat.Parent.Parent
    local cc = workspace:FindFirstChild("CarContainer")
    if not mdl or mdl.Parent ~= cc then return end

    local function hop(s)
        if s.Occupant then return false end
        selfSit = true
        sitUntil = os.clock() + SIT_HOLD
        s:Sit(mine)
        weldFx(mine)
        selfSit = false
        -- 0.45 works best tried 0.3 and 0.6 both broke
        task.delay(SIT_HOLD, function()
            if mine.Parent and (mine.Sit or mine.SeatPart) then
                hopOff(mine, false)
                task.wait(0.18)
                if mine.Parent and (mine.Sit or mine.SeatPart) then
                    hopOff(mine, true)
                end
            end
        end)
        return true
    end

    for _, s in mdl:QueryDescendants("Seat") do
        if hop(s) then return end
    end
    for _, s in mdl:QueryDescendants("VehicleSeat") do
        if hop(s) then return end
    end
end

-- spawn car -> sit in it -> run anim -> fling target
local function oneShot(spin, launch, off, victim, aliveCheck)
    if not victim then return end
    local cc = workspace:FindFirstChild("CarContainer")
    if not cc then return end

    local ch = me.Character
    if not ch then return end
    local myHum = ch:FindFirstChildOfClass("Humanoid")
    local myRoot = ch:FindFirstChild("HumanoidRootPart")
    if not myRoot then return end

    if myHum and (myHum.Sit or myHum.SeatPart) then
        hopOff(myHum, true)
        task.wait(0.15)
    end

    local rem = Rep:WaitForChild("Remotes")
    local interact = rem:WaitForChild("InteractWithItem")
    local btns = workspace:WaitForChild("Prison_ITEMS"):WaitForChild("buttons")

    local pads = {}
    local cdColor = Color3.fromRGB(33, 84, 185)
    for _, b in ipairs(btns:GetChildren()) do
        if b.Name == "Car Spawner" then
            local r = b:FindFirstChild("Car Spawner")
            if r then pads[r] = r.Position end
        end
    end

    local pad, padPos = nil, myRoot.Position
    local best = math.huge
    for part, pos in pairs(pads) do
        if part.Color == cdColor then continue end
        local d = (myRoot.Position - pos).Magnitude
        if d < best then
            best = d
            pad = part
            padPos = pos
        end
    end

    if not pad then
        --print("no pad found")
        wait(0.5)
        return
    end

    -- car pivit is at y=-504 while pads sit around +52..+96 compare XZ only
    local function nearPad(pos)
        local dx = pos.X - padPos.X
        local dz = pos.Z - padPos.Z
        return dx * dx + dz * dz < 19600
    end

    local car
    local spConn
    spConn = cc.ChildAdded:Connect(function(m)
        if car or not m:IsA("Model") then return end
        if nearPad(m:GetPivot().Position) then
            car = m
            spConn:Disconnect()
            return
        end
        task.spawn(function()
            local b = m:WaitForChild("Body", 1.5)
            local vs = b and b:FindFirstChild("VehicleSeat")
            if not car and vs and nearPad(vs.Position) then
                car = m
                spConn:Disconnect()
            end
        end)
    end)
    table.insert(tmpHooks, spConn)

    task.delay(10, function()
        if spConn then spConn:Disconnect() end
    end)

    local padStart = os.clock()
    repeat
        if victim.Parent ~= Players or (aliveCheck and not aliveCheck()) then
            drop(tmpHooks)
            return
        end
        local c2 = me.Character
        local h2 = c2 and c2:FindFirstChildOfClass("Humanoid")
        local r2 = c2 and c2:FindFirstChild("HumanoidRootPart")
        if not h2 or not h2.Parent or h2.Health <= 0 or not r2 or not r2.Parent then
            drop(tmpHooks)
            return
        end
        if not selfSit and os.clock() >= sitUntil and (h2.Sit or h2.SeatPart) then
            hopOff(h2, false)
        end

        if pad.Color == cdColor then
            local np, npos, nd = nil, nil, math.huge
            for part, pos in pads do
                if part.Color ~= cdColor then
                    local d = (r2.Position - pos).Magnitude
                    if d < nd then
                        nd = d
                        np = part
                        npos = pos
                    end
                end
            end
            if np then
                pad = np
                padPos = npos
            else
                wait(0.25)
            end
        end

        local needHop = (r2.Position - padPos).Magnitude > 25
        r2.AssemblyLinearVelocity = Vector3.zero
        r2.CFrame = CFrame.new(padPos + Vector3.new(0, 3, 0))
        if needHop then
            task.wait(0.18)
            if victim.Parent ~= Players or (aliveCheck and not aliveCheck()) then
                drop(tmpHooks)
                return
            end
        end

        pcall(function() interact.InvokeServer(interact, pad) end)
        if victim.Parent ~= Players or (aliveCheck and not aliveCheck()) then
            drop(tmpHooks)
            return
        end
        if not car then task.wait(0.12) end
        if not r2.Parent then
            drop(tmpHooks)
            return
        end
    until os.clock() - padStart > 10 or car

    if spConn then spConn:Disconnect() end
    if not car then
        drop(tmpHooks)
        return
    end

    local body = car:WaitForChild("Body", 2)
    if not body then drop(tmpHooks); return end
    local seat = body:WaitForChild("VehicleSeat", 2)
    if not seat then drop(tmpHooks); return end

    local span = FLING_TIME
    off = off or CFrame.identity
    local flingStart = os.clock()
    local wheels = car:WaitForChild("Wheels", span)

    local tRoot
    local hnd

    local vc = victim.Character
    if vc then
        task.spawn(function()
            local l = vc:WaitForChild("HumanoidRootPart", 30)
            if l then
                tRoot = l
                if hide and hasInst then
                    local ok, hh = pcall(InstanceHandle.new, l)
                    if ok then hnd = hh end
                end
            end
        end)
    end

    local chConn = victim.CharacterAdded:Connect(function(newCh)
        local l = newCh:WaitForChild("HumanoidRootPart", 30)
        if l then
            tRoot = l
            if hide and hasInst then
                local ok, hh = pcall(InstanceHandle.new, l)
                if ok then hnd = hh end
            end
        end
    end)
    table.insert(tmpHooks, chConn)

    while os.clock() - flingStart < span and seat.Parent and victim.Parent == Players do
        if aliveCheck and not aliveCheck() then break end
        local c3 = me.Character
        local mh = c3 and c3:FindFirstChildOfClass("Humanoid")
        local mr = c3 and c3:FindFirstChild("HumanoidRootPart")
        if not mh or not mh.Parent or mh.Health <= 0 or not mr or not mr.Parent then break end
        if not selfSit and os.clock() >= sitUntil and (mh.Sit or mh.SeatPart) then
            hopOff(mh, false)
        end
        if not tRoot or not tRoot.Parent then
            RS.Heartbeat:Wait()
            continue
        end

        local th = tRoot.Parent:FindFirstChildOfClass("Humanoid")
        if th and th.Health <= 0 then break end

        if setRad then
            setRad(699999999999999999)
        elseif hide then
            hide(me, "MaximumSimulationRadius", 69420000000000000)
            hide(me, "SimulationRadius", 69420000000000000)
        end

        if not doFling(seat, tRoot, spin, launch, hnd, off) then break end

        if wheels then
            for _, part in ipairs(wheels:QueryDescendants("BasePart")) do
                part.CFrame = seat.CFrame
            end
        end

        RS.Heartbeat:Wait()
    end

    if chConn then chConn:Disconnect() end
    drop(tmpHooks)

    if setRad then
        pcall(setRad, 1000)
    elseif hide then
        pcall(hide, me, "MaximumSimulationRadius", 1000)
        pcall(hide, me, "SimulationRadius", 1000)
    end
end

-- scan for cars near target hop in briefly to trigger the seat weld
local function carScan(tPlayer, aliveCheck)
    local ch = me.Character
    local hum = ch and ch:FindFirstChildOfClass("Humanoid")
    local tRoot = tPlayer.Character and tPlayer.Character:FindFirstChild("HumanoidRootPart")
    local cc = workspace:FindFirstChild("CarContainer")

    if hum and (hum.SeatPart or hum.Sit) then
        if not selfSit and os.clock() >= sitUntil then
            hopOff(hum, true)
            wait(0.1)
        else
            task.wait(0.15)
            return
        end
    end

    if not hum or not tRoot or hum.SeatPart or hum.Health <= 0 then
        task.wait(0.25)
        return
    end
    if not cc then
        task.wait(0.5)
        return
    end

    local tpos = tRoot.Position

    for _, car in ipairs(cc:GetChildren()) do
        if aliveCheck and not aliveCheck() then return end

        local seat = car:FindFirstChildOfClass("VehicleSeat")
        if not seat then continue end
        if type(isnetworkowner) == "function" and isnetworkowner(seat) then continue end

        if tPlayer.Team and tPlayer.Team.Name == "Neutral" then
            seat.CFrame = seat.CFrame * CFrame.new(0, -2, 5)
        end

        if (seat.Position - tpos).Magnitude < 30 then
            task.wait(0.3)
            if aliveCheck and not aliveCheck() then return end

            -- skip dummy cars only hop in real ones with a Seat part
            if car:FindFirstChildWhichIsA("Seat", true) and not seat.Occupant then
                selfSit = true
                sitUntil = os.clock() + SIT_HOLD
                seat:Sit(hum)
                weldFx(hum)
                selfSit = false
                task.delay(SIT_HOLD, function()
                    if hum.Parent and (hum.Sit or hum.SeatPart) then
                        hopOff(hum, false)
                        wait(0.18)
                        if hum.Parent and (hum.Sit or hum.SeatPart) then
                            hopOff(hum, true)
                        end
                    end
                end)
            end
        end
    end
end

local function guardSelf()
    local function bindChar(c)
        local hum = c:WaitForChild("Humanoid", 30)
        if not hum then return end

        local recovering = false
        local function checkSeat(force)
            if not on or selfSit then return end
            if not (force or hum.Sit or hum.SeatPart ~= nil) then return end
            if recovering then return end
            recovering = true

            task.spawn(function()
                local waitLeft = sitUntil - os.clock()
                if waitLeft > 0 then task.wait(waitLeft) end
                for attempt = 1, 18 do
                    if not on or not hum.Parent then break end
                    if selfSit or os.clock() < sitUntil then break end
                    if not hum.Sit and hum.SeatPart == nil then break end
                    hopOff(hum, attempt >= 10)
                    RS.Heartbeat:Wait()
                end
                recovering = false
            end)
        end

        table.insert(hooks, hum.Seated:Connect(function(seated)
            if seated then checkSeat(true) end
        end))
        table.insert(hooks, hum:GetPropertyChangedSignal("Sit"):Connect(function()
            if hum.Sit then checkSeat(false) end
        end))
        table.insert(hooks, hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
            if hum.SeatPart ~= nil then checkSeat(true) end
        end))
        if hum.Sit or hum.SeatPart ~= nil then checkSeat(true) end
    end

    if me.Character then task.spawn(bindChar, me.Character) end
    table.insert(hooks, me.CharacterAdded:Connect(bindChar));
end

local function followTarget(tPlayer)
    local function bindChar(c)
        local hum = c:WaitForChild("Humanoid", 50)
        if not hum then return end

        table.insert(hooks, hum:GetPropertyChangedSignal("SeatPart"):Connect(function()
            if on and hum.SeatPart then victimSat(hum) end
        end))
        if hum.SeatPart then victimSat(hum) end
    end

    if tPlayer.Character then task.spawn(bindChar, tPlayer.Character) end
    table.insert(hooks, tPlayer.CharacterAdded:Connect(bindChar))
end

local function beginKick(tPlayer)
    if not tPlayer then return false end
    if tPlayer == me then return false end
    if tPlayer.Parent ~= Players then return false end
    if banned[tPlayer.UserId] then return false end
    if on == true then halt() end

    on = true
    tgt = tPlayer
    local myTok = tok

    -- TODO: respawn hook for self (ran out of time)
    guardSelf()
    followTarget(tPlayer)

    table.insert(hooks, Players.PlayerRemoving:Connect(function(leaving)
        if leaving == tPlayer and on and myTok == tok then
            task.defer(halt)
        end
    end))

    loop2 = task.spawn(function()
        while on and myTok == tok and tPlayer.Parent == Players do
            carScan(tPlayer, function()
                return on and myTok == tok and tPlayer.Parent == Players
            end)
            RS.RenderStepped:Wait()
        end
        if myTok == tok and on then halt() end
    end)

    loop1 = task.spawn(function()
        local lastEnd = 0
        while on and myTok == tok and tPlayer.Parent == Players do
            if banned[tPlayer.UserId] then
                halt()
                return
            end

            local ch = me.Character
            local myHum = ch and ch:FindFirstChildOfClass("Humanoid")
            local myRoot = ch and ch:FindFirstChild("HumanoidRootPart")

            if myHum and not selfSit and os.clock() >= sitUntil and (myHum.Sit or myHum.SeatPart) then
                hopOff(myHum, true)
            end

            local tch = tPlayer.Character
            local tRoot = tch and tch:FindFirstChild("HumanoidRootPart")
            local tHum = tch and tch:FindFirstChildOfClass("Humanoid")

            if myRoot and myHum and myHum.Health > 0
                and tRoot and tHum and tHum.Health > 0
                and (os.clock() - lastEnd) >= 0.35 then

                pcall(oneShot, Vector3.zero, Vector3.zero, nil, tPlayer, function()
                    return on and myTok == tok and tPlayer.Parent == Players
                end)

                local c4 = me.Character
                local h4 = c4 and c4:FindFirstChildOfClass("Humanoid")
                if h4 and os.clock() >= sitUntil and (h4.Sit or h4.SeatPart) then
                    hopOff(h4, true)
                end
                lastEnd = os.clock()
            end

            task.wait(0.15)
        end

        if myTok == tok and on and tPlayer.Parent ~= Players then
            halt()
        end
    end)

    return true
end

_G.beginKick = function(name)
    local p = pickPlayer(name)
    if p then return beginKick(p) end
    return false
end

_G.halt = halt

_G.peekTarget = function()
    return on and tgt or nil
end

-- auto start if target is already on the server
local initial = pickPlayer(autoTarget)
if initial then
    beginKick(initial)
end
