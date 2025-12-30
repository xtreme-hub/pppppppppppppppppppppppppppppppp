getgenv().SilentAim = true
getgenv().Fov = 150 
getgenv().ShowFov = true
getgenv().Prediction = true
getgenv().BulletSpeed = 4000 
getgenv().PredictionMultiplier = 1.5 
getgenv().AutoAdjustPrediction = true
getgenv().HitChance = 100 

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Camera = workspace.CurrentCamera
local LocalPlayer = Players.LocalPlayer

local ShootEvent = ReplicatedStorage.ServerEvents.Shoot
local FOVCircle = Drawing.new("Circle")
FOVCircle.Thickness = 2
FOVCircle.Filled = false
FOVCircle.NumSides = 128
FOVCircle.Radius = getgenv().Fov
FOVCircle.Color = Color3.fromRGB(255,255,255)
FOVCircle.Visible = getgenv().ShowFov

local CurrentTarget = nil
local TargetVelocity = {}
local VelocityHistory = {}

local function GetClosestTarget()
    local Closest, Dist = nil, getgenv().Fov
    local MousePos = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    for _, Player in Players:GetPlayers() do
        if Player ~= LocalPlayer and Player.Character and Player.Team ~= LocalPlayer.Team then
            local Head = Player.Character:FindFirstChild("Head")
            local Humanoid = Player.Character:FindFirstChildOfClass("Humanoid")
            local Root = Player.Character:FindFirstChild("HumanoidRootPart")
            if Head and Humanoid and Humanoid.Health > 0 and Root then
                local Pos, OnScreen = Camera:WorldToViewportPoint(Head.Position)
                if OnScreen then
                    local D = (Vector2.new(Pos.X, Pos.Y) - MousePos).Magnitude
                    if D < Dist then
                        Closest = {Head=Head, Root=Root, Player=Player}
                        Dist = D
                    end
                end
            end
        end
    end
    return Closest
end

local function GetAvgVel(Player)
    local hist = VelocityHistory[Player]
    if not hist or #hist == 0 then return Vector3.new() end
    local sum = Vector3.new()
    local weightSum = 0
    for i, v in ipairs(hist) do 
        local weight = i 
        sum = sum + (v * weight)
        weightSum = weightSum + weight
    end
    return sum / weightSum
end

RunService.Heartbeat:Connect(function()
    for _, p in Players:GetPlayers() do
        if p ~= LocalPlayer and p.Character then
            local root = p.Character:FindFirstChild("HumanoidRootPart")
            if root then
                TargetVelocity[p] = root.Velocity
                VelocityHistory[p] = VelocityHistory[p] or {}
                table.insert(VelocityHistory[p], root.Velocity)
                if #VelocityHistory[p] > 5 then table.remove(VelocityHistory[p], 1) end
            end
        end
    end
end)

RunService.RenderStepped:Connect(function()
    CurrentTarget = getgenv().SilentAim and GetClosestTarget() or nil
    FOVCircle.Position = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    FOVCircle.Radius = getgenv().Fov
    FOVCircle.Visible = getgenv().ShowFov
    FOVCircle.Color = CurrentTarget and Color3.fromRGB(255,0,0) or Color3.fromRGB(255,255,255)
end)

local function Predict(TargetHead, Player)
    if not getgenv().Prediction then return TargetHead.Position end
    local origin = Camera.CFrame.Position
    local dist = (TargetHead.Position - origin).Magnitude
    local time = dist / getgenv().BulletSpeed
    local vel = GetAvgVel(Player)
    local mult = getgenv().PredictionMultiplier
    
    if getgenv().AutoAdjustPrediction then
        mult = mult * (1 + dist/2000) 
        if vel.Magnitude > 40 then mult = mult * 1.1 end
    end
    
    return TargetHead.Position + (vel * time * mult)
end

local old
old = hookmetamethod(game, "__namecall", function(self, ...)
    local method = getnamecallmethod()
    local args = {...}

    if getgenv().SilentAim and CurrentTarget and method == "FireServer" and self == ShootEvent then
        if math.random(1, 100) <= (getgenv().HitChance or 100) then
            local predPos = Predict(CurrentTarget.Head, CurrentTarget.Player)
            if typeof(args[1]) == "table" then 
                args[1].rayHitBoxObject = CurrentTarget.Head 
            end
            args[2] = predPos
            
            return old(self, unpack(args))
        end
    end
    
    return old(self, ...)
end)
