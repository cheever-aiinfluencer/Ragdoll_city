--!strict
-- Shared client presentation policy. Never changes the player's camera or inputs.
local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local Input = game:GetService("UserInputService")
local Modal = require(script.Parent.Parent.UI.ModalManager)

local View = {}
function View.blocked(allowSeat: boolean?): boolean
	local player = Players.LocalPlayer
	local character = player and player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	return not hum
		or hum.Health <= 0
		or (not allowSeat and (hum.Sit or hum.SeatPart ~= nil))
		or hum.PlatformStand
		or Input:GetFocusedTextBox() ~= nil
		or GuiService.MenuIsOpen
		or Modal.IsAnyOpen()
end

function View.allowMotion(ui: boolean?): boolean
	if GuiService.ReducedMotionEnabled or Players.LocalPlayer:GetAttribute("ReducedMotion") == true then return false end
	if ui then return true end
	local cam = workspace.CurrentCamera
	return cam ~= nil
		and cam.CameraType ~= Enum.CameraType.Scriptable
		and not View.blocked()
end

function View.overAvatar(camera: Camera, point: Vector2): boolean
	local char = Players.LocalPlayer.Character
	local head = char and char:FindFirstChild("Head")
	if not head or not head:IsA("BasePart") then
		return false
	end
	local center, visible = camera:WorldToViewportPoint(head.Position)
	if not visible then
		return false
	end
	local radius = camera.ViewportSize.Y
		* head.Size.Magnitude
		/ (4 * center.Z * math.tan(math.rad(camera.FieldOfView / 2)))
	return (point - Vector2.new(center.X, center.Y)).Magnitude < radius + 5
end
return View
