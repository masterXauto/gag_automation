-- Deobfuscated by deobf (dynamic trace)
-- source: in.lua
-- NOTE: reconstructed from observed behaviour; branches that were not taken
--       during the trace are missing and conditions are only noted in comments.
-- anti-tamper trap functions disabled: #7
-- run status: finished
-- 59 statements recorded in 1.09s
-- non-standard globals touched: scratch

-- [deobf] folded 6 repeated calls into 1 helper functions and 0 unrolled runs into loops
Instance.new("Folder")
-- [deobf] removed 6 lines of the obfuscator's environment/anti-tamper probes
task.wait(0)

task.spawn(function()
	task.wait(0)
end)

task.spawn(function()
end)

task.defer(function()
	-- [envlog] cancelled before it ran
end)

task.delay(301, function()
	-- [envlog] cancelled before it ran
end)

local ScreenGui2 = Instance.new("ScreenGui")
local Frame2 = Instance.new("Frame")
Frame2.Position = UDim2.new(0, 0, 0, 0)
Frame2.Size = UDim2.new(0, 173, 0, 249)
Frame2.Parent = ScreenGui2
local Path2D2 = Instance.new("Path2D")
Path2D2.Parent = Frame2
Path2D2:SetControlPoints({ Path2DControlPoint.new(UDim2.new(0, -3, 0, -8), UDim2.new(0, -8, 0, 2), UDim2.new(0, 0, 0, 0)), Path2DControlPoint.new(UDim2.new(0.5, 2, 0, -3), UDim2.new(0, 0, 0, 0), UDim2.new(0, 0, 0, 0)), Path2DControlPoint.new(UDim2.new(0, 5, 0.1875, 8), UDim2.new(0, 0, 0, 0), UDim2.new(0, 0, 0, 0)) })
Path2D2:GetLength()
Path2D2:GetPositionOnCurve(0.083333335816860199)
Path2D2:GetPositionOnCurve(0.66666668653488159)
Path2D2:GetTangentOnCurve(0.90909093618392944)
Path2D2:GetTangentOnCurve(0.8571428656578064)
Path2D2:GetPositionOnCurveArcLength(0.25)
Path2D2:GetPositionOnCurveArcLength(0.18181818723678589)
Path2D2:GetTangentOnCurveArcLength(0.125)
Path2D2:GetTangentOnCurveArcLength(0.20000000298023224)
ScreenGui2:Destroy()

local function onDescendantRemoving(value)
	local connection = value.DescendantRemoving:Connect(function(descendant)
	end)

	connection:Disconnect()
end

onDescendantRemoving(game)
game.Changed:Wait()
onDescendantRemoving(workspace)
workspace.Changed:Wait()
local Folder = Instance.new("Folder")
onDescendantRemoving(Folder)
Folder.Changed:Wait()
Folder:GetChildren()
Folder:Destroy()
local Folder2 = Instance.new("Folder", Folder)
onDescendantRemoving(Folder2)
Folder2.Changed:Wait()
Folder2.Name = "976647021"
Folder:WaitForChild("976647021")
Folder:Destroy()
Folder2:Destroy()
local HttpService = game:GetService("HttpService")
onDescendantRemoving(HttpService)
HttpService.Changed:Wait()
local RunService = game:GetService("RunService")
onDescendantRemoving(RunService)
RunService.Changed:Wait()
