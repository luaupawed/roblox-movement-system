--[[
	Example LocalScript (StarterPlayerScripts) that wires the movement system together.
	Expected layout:
		ReplicatedStorage.MovementSystem   (the src folder, renamed)
			AnimationSlots, MovementController, FootIK, EdgeBalance, Vaulting, FallRoll
		ReplicatedStorage.MovementConfig
	FootIK, EdgeBalance and Vaulting are written for R6 characters.

	Keys: Shift sprint · C crouch (C while sprinting = slide) · Space in front of a low wall = vault.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local System = ReplicatedStorage:WaitForChild("MovementSystem")
local MovementController = require(System:WaitForChild("MovementController"))
local FootIK = require(System:WaitForChild("FootIK"))
local EdgeBalance = require(System:WaitForChild("EdgeBalance"))
local Vaulting = require(System:WaitForChild("Vaulting"))
local FallRoll = require(System:WaitForChild("FallRoll"))
local Config = require(ReplicatedStorage:WaitForChild("MovementConfig"))

local player = Players.LocalPlayer

-- a tiny "step back" bar for the edge wobble
local function balanceBar(balance)
	local gui = Instance.new("ScreenGui")
	gui.Name = "EdgeBalanceUI"
	gui.ResetOnSpawn = true
	local frame = Instance.new("Frame")
	frame.AnchorPoint = Vector2.new(0.5, 0)
	frame.Position = UDim2.new(0.5, 0, 0.62, 0)
	frame.Size = UDim2.fromOffset(220, 34)
	frame.BackgroundColor3 = Color3.fromRGB(18, 20, 24)
	frame.BackgroundTransparency = 0.15
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = gui
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, 0, 0, 20)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 13
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = "BALANCE - STEP BACK"
	label.Parent = frame
	local fill = Instance.new("Frame")
	fill.Position = UDim2.new(0, 8, 0, 22)
	fill.Size = UDim2.new(1, -16, 0, 6)
	fill.BackgroundColor3 = Color3.new(1, 1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = frame
	gui.Parent = player:WaitForChild("PlayerGui")

	balance.Started.Event:Connect(function()
		frame.Visible = true
	end)
	local function hide()
		frame.Visible = false
	end
	balance.Recovered.Event:Connect(hide)
	balance.Shoved.Event:Connect(hide)
	local conn = game:GetService("RunService").RenderStepped:Connect(function()
		local p = balance:GetProgress()
		if p then
			fill.Size = UDim2.new(1 - p, -16 * (1 - p), 0, 6)
		end
	end)
	gui.Destroying:Connect(function()
		conn:Disconnect() -- (the gui resets with the character)
	end)
end

local function setup(character: Model)
	local movement = MovementController.new(character, Config)
	local ik = FootIK.new(character, Config.FootIK)
	local balance = EdgeBalance.new(character, Config.EdgeBalance)
	local vault = Vaulting.new(character, Config.Vaulting)
	FallRoll.new(character, Config.FallRoll, movement)
	balanceBar(balance)

	-- the systems take turns: no foot IK or edge wobble mid-slide or mid-vault
	movement.StateChanged.Event:Connect(function(state)
		local sliding = state == "Slide"
		ik:SetEnabled(not sliding)
		balance:SetEnabled(not sliding)
	end)
	vault.Started.Event:Connect(function()
		ik:SetEnabled(false)
		balance:SetEnabled(false)
		movement:SetEnabled(false)
	end)
	vault.Finished.Event:Connect(function()
		ik:SetEnabled(true)
		balance:SetEnabled(true)
		movement:SetEnabled(true)
	end)
end

if player.Character then
	setup(player.Character)
end
player.CharacterAdded:Connect(setup)
