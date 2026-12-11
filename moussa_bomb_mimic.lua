--[[
    ============================================================
    PROJECT   : AUTO BOMB TARGET MIMIC
    AUTHOR    : MOUSSA (COPYRIGHT © MOUSSA)
    STATUS    : PROTECTED / HUMANIZED MOTION
    ============================================================
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local PathfindingService = game:GetService("PathfindingService")

local LocalPlayer = Players.LocalPlayer

if getgenv().MoussaBombAutoLoaded then
	return
end
getgenv().MoussaBombAutoLoaded = true

local Config = {
	Enabled = true,
	BombNames = { "Bomb", "TimeBomb", "C4", "Explosive" },
	FollowDistance = 2.2,
	UsePathfinding = false,
	MimicSpeed = true,
	MinMoveInterval = 0.04,
	PathUpdateInterval = 0.25,
	MaxSpeedCap = 28,
	JitterRadius = 0.35
}

local lastMoveTick = 0
local lastPathTick = 0
local seedRng = Random.new()

local function safeCall(fn, ...)
	local ok, res = pcall(fn, ...)
	if ok then
		return res
	end
	return nil
end

local function hasBomb(player)
	if not player or player == LocalPlayer then
		return false
	end
	local char = player.Character
	if not char then
		return false
	end

	for _, name in ipairs(Config.BombNames) do
		if char:FindFirstChild(name) then
			return true
		end
		local backpack = player:FindFirstChildOfClass("Backpack")
		if backpack and backpack:FindFirstChild(name) then
			return true
		end
	end

	if safeCall(function() return player:GetAttribute("HasBomb") end) == true then
		return true
	end

	local flag = char:FindFirstChild("HasBomb") or player:FindFirstChild("HasBomb")
	if flag and flag:IsA("BoolValue") and flag.Value == true then
		return true
	end

	return false
end

local function getBombCarrier()
	for _, player in ipairs(Players:GetPlayers()) do
		if hasBomb(player) then
			return player
		end
	end
	return nil
end

local function applySafeSpeed(myHumanoid, targetHumanoid)
	if not myHumanoid then
		return
	end
	if Config.MimicSpeed and targetHumanoid then
		local desired = math.clamp(targetHumanoid.WalkSpeed, 16, Config.MaxSpeedCap)
		if math.abs(myHumanoid.WalkSpeed - desired) > 0.5 then
			myHumanoid.WalkSpeed = desired
		end
	else
		if myHumanoid.WalkSpeed > Config.MaxSpeedCap then
			myHumanoid.WalkSpeed = 16
		end
	end
end

local function followDirect(targetChar)
	local myChar = LocalPlayer.Character
	local myHumanoid = myChar and myChar:FindFirstChildOfClass("Humanoid")
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")

	local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
	local targetHumanoid = targetChar and targetChar:FindFirstChildOfClass("Humanoid")

	if not (myHumanoid and myRoot and targetRoot) then
		return
	end
	if myHumanoid.Health <= 0 then
		return
	end

	applySafeSpeed(myHumanoid, targetHumanoid)

	local vel = targetRoot.AssemblyLinearVelocity
	local offset = Vector3.zero
	if vel.Magnitude > 1.2 then
		offset = -vel.Unit * Config.FollowDistance
	else
		offset = -targetRoot.CFrame.LookVector * Config.FollowDistance
	end

	local jitterX = seedRng:NextNumber(-Config.JitterRadius, Config.JitterRadius)
	local jitterZ = seedRng:NextNumber(-Config.JitterRadius, Config.JitterRadius)
	local goalPos = targetRoot.Position + offset + Vector3.new(jitterX, 0, jitterZ)

	myHumanoid:MoveTo(goalPos)

	if targetHumanoid and targetHumanoid.Jump and not myHumanoid.Jump then
		myHumanoid.Jump = true
	end
end

local function followWithPath(targetChar)
	local now = os.clock()
	if now - lastPathTick < Config.PathUpdateInterval then
		return
	end
	lastPathTick = now

	local myChar = LocalPlayer.Character
	local myHumanoid = myChar and myChar:FindFirstChildOfClass("Humanoid")
	local myRoot = myChar and myChar:FindFirstChild("HumanoidRootPart")
	local targetRoot = targetChar and targetChar:FindFirstChild("HumanoidRootPart")
	local targetHumanoid = targetChar and targetChar:FindFirstChildOfClass("Humanoid")

	if not (myHumanoid and myRoot and targetRoot) then
		return
	end
	if myHumanoid.Health <= 0 then
		return
	end

	applySafeSpeed(myHumanoid, targetHumanoid)

	local path = PathfindingService:CreatePath({
		AgentRadius = 2,
		AgentHeight = 5,
		AgentCanJump = true
	})

	local computed = safeCall(function()
		path:ComputeAsync(myRoot.Position, targetRoot.Position)
	end)

	if computed ~= nil and path.Status == Enum.PathStatus.Success then
		local waypoints = path:GetWaypoints()
		if waypoints[2] then
			if waypoints[2].Action == Enum.PathWaypointAction.Jump then
				myHumanoid.Jump = true
			end
			myHumanoid:MoveTo(waypoints[2].Position)
		end
	else
		followDirect(targetChar)
	end
end

RunService.Heartbeat:Connect(function()
	if not Config.Enabled then
		return
	end

	local now = os.clock()
	if now - lastMoveTick < Config.MinMoveInterval then
		return
	end
	lastMoveTick = now

	safeCall(function()
		local carrier = getBombCarrier()
		if carrier and carrier.Character then
			if Config.UsePathfinding then
				followWithPath(carrier.Character)
			else
				followDirect(carrier.Character)
			end
		end
	end)
end)
