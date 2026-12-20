--!strict
-- Exact 15-limb R15 WhiteMannequinTemplate manifest (MeshIds, sizes, RigAttachments, and standard R15 Motor6D graph).
-- Allows server startup to auto-configure an existing ReplicatedStorage.WhiteMannequinTemplate or synthesize the exact
-- same MeshPart rig on clean Rojo/VM builds that do not have the template saved in the place file.

export type JointSpec = { Name: string, Part0: string, Part1: string, Attachment: string }
export type AttachmentSpec = { Name: string, Pos: Vector3 }
export type LimbSpec = { Name: string, MeshId: string, Size: Vector3, Collide: boolean, Attachments: { AttachmentSpec } }

local MannequinTemplateManifest = {}
MannequinTemplateManifest.TEMPLATE_NAME = "WhiteMannequinTemplate"
MannequinTemplateManifest.MANNEQUIN_WHITE = Color3.fromRGB(245, 245, 245)
MannequinTemplateManifest.HRP_SIZE = Vector3.new(2, 2, 1)
MannequinTemplateManifest.DEFAULT_FACE_TEXTURE = "rbxasset://textures/face.png"

-- Topological parent -> child order for standard Roblox R15 Motor6D joints
MannequinTemplateManifest.R15_JOINTS = {
	{ Name = "Root", Part0 = "HumanoidRootPart", Part1 = "LowerTorso", Attachment = "RootRigAttachment" },
	{ Name = "Waist", Part0 = "LowerTorso", Part1 = "UpperTorso", Attachment = "WaistRigAttachment" },
	{ Name = "Neck", Part0 = "UpperTorso", Part1 = "Head", Attachment = "NeckRigAttachment" },
	{ Name = "LeftShoulder", Part0 = "UpperTorso", Part1 = "LeftUpperArm", Attachment = "LeftShoulderRigAttachment" },
	{ Name = "LeftElbow", Part0 = "LeftUpperArm", Part1 = "LeftLowerArm", Attachment = "LeftElbowRigAttachment" },
	{ Name = "LeftWrist", Part0 = "LeftLowerArm", Part1 = "LeftHand", Attachment = "LeftWristRigAttachment" },
	{ Name = "RightShoulder", Part0 = "UpperTorso", Part1 = "RightUpperArm", Attachment = "RightShoulderRigAttachment" },
	{ Name = "RightElbow", Part0 = "RightUpperArm", Part1 = "RightLowerArm", Attachment = "RightElbowRigAttachment" },
	{ Name = "RightWrist", Part0 = "RightLowerArm", Part1 = "RightHand", Attachment = "RightWristRigAttachment" },
	{ Name = "LeftHip", Part0 = "LowerTorso", Part1 = "LeftUpperLeg", Attachment = "LeftHipRigAttachment" },
	{ Name = "LeftKnee", Part0 = "LeftUpperLeg", Part1 = "LeftLowerLeg", Attachment = "LeftKneeRigAttachment" },
	{ Name = "LeftAnkle", Part0 = "LeftLowerLeg", Part1 = "LeftFoot", Attachment = "LeftAnkleRigAttachment" },
	{ Name = "RightHip", Part0 = "LowerTorso", Part1 = "RightUpperLeg", Attachment = "RightHipRigAttachment" },
	{ Name = "RightKnee", Part0 = "RightUpperLeg", Part1 = "RightLowerLeg", Attachment = "RightKneeRigAttachment" },
	{ Name = "RightAnkle", Part0 = "RightLowerLeg", Part1 = "RightFoot", Attachment = "RightAnkleRigAttachment" },
} :: { JointSpec }

MannequinTemplateManifest.COLLIDE_LIMBS = {
	Head = true,
	UpperTorso = true,
	LowerTorso = true,
} :: { [string]: boolean }

-- Exact 15 sculpted MeshParts from ReplicatedStorage.WhiteMannequinTemplate
MannequinTemplateManifest.LIMBS = {
	{
		Name = "LowerTorso",
		MeshId = "rbxassetid://8650495385",
		Size = Vector3.new(1.696226, 0.566144, 0.952451),
		Collide = true,
		Attachments = {
			{ Name = "RootRigAttachment", Pos = Vector3.new(0, -0.314849, 0.099983) },
			{ Name = "WaistRigAttachment", Pos = Vector3.new(0, 0.085148, 0.099983) },
			{ Name = "LeftHipRigAttachment", Pos = Vector3.new(-0.5, -0.278543, 0.099983) },
			{ Name = "RightHipRigAttachment", Pos = Vector3.new(0.5, -0.278543, 0.099963) },
			{ Name = "WaistCenterAttachment", Pos = Vector3.new(0, -0.314849, 0.099983) },
			{ Name = "WaistFrontAttachment", Pos = Vector3.new(0, -0.282922, -0.455838) },
			{ Name = "WaistBackAttachment", Pos = Vector3.new(0, -0.285, 0.439303) },
		},
	},
	{
		Name = "UpperTorso",
		MeshId = "rbxassetid://8650495328",
		Size = Vector3.new(1.815416, 1.773173, 1.110216),
		Collide = true,
		Attachments = {
			{ Name = "WaistRigAttachment", Pos = Vector3.new(0, -0.744114, 0.044279) },
			{ Name = "NeckRigAttachment", Pos = Vector3.new(0, 0.855889, 0.044279) },
			{ Name = "LeftShoulderRigAttachment", Pos = Vector3.new(-0.911445, 0.474248, 0.044279) },
			{ Name = "RightShoulderRigAttachment", Pos = Vector3.new(0.911, 0.474248, 0.044279) },
			{ Name = "BodyFrontAttachment", Pos = Vector3.new(0, -0.164415, -0.538863) },
			{ Name = "BodyBackAttachment", Pos = Vector3.new(0, -0.113144, 0.516458) },
			{ Name = "LeftCollarAttachment", Pos = Vector3.new(-0.757948, 0.726007, 0.044279) },
			{ Name = "RightCollarAttachment", Pos = Vector3.new(0.758, 0.726007, 0.044279) },
			{ Name = "NeckAttachment", Pos = Vector3.new(0, 0.855889, 0.044279) },
		},
	},
	{
		Name = "Head",
		MeshId = "rbxassetid://7430070993",
		Size = Vector3.new(1.19784, 1.2024, 1.197901),
		Collide = true,
		Attachments = {
			{ Name = "NeckRigAttachment", Pos = Vector3.new(0, -0.5, -0.000272) },
			{ Name = "FaceFrontAttachment", Pos = Vector3.new(0, 0, -0.600272) },
			{ Name = "FaceCenterAttachment", Pos = Vector3.new(0, 0, -0.000272) },
			{ Name = "HatAttachment", Pos = Vector3.new(0, 0.6, -0.000272) },
			{ Name = "HairAttachment", Pos = Vector3.new(0, 0.6, -0.000272) },
		},
	},
	{
		Name = "LeftUpperArm",
		MeshId = "rbxassetid://8650495273",
		Size = Vector3.new(0.569859, 1.094842, 0.78279),
		Collide = false,
		Attachments = {
			{ Name = "LeftShoulderRigAttachment", Pos = Vector3.new(0.281145, 0.293912, -0.019024) },
			{ Name = "LeftElbowRigAttachment", Pos = Vector3.new(-0.038314, -0.304589, 0.122692) },
			{ Name = "LeftShoulderAttachment", Pos = Vector3.new(0.147174, 0.466201, -0.019024) },
		},
	},
	{
		Name = "LeftLowerArm",
		MeshId = "rbxassetid://8650495270",
		Size = Vector3.new(0.627095, 0.947695, 0.616616),
		Collide = false,
		Attachments = {
			{ Name = "LeftElbowRigAttachment", Pos = Vector3.new(0.079199, 0.265925, 0.039605) },
			{ Name = "LeftWristRigAttachment", Pos = Vector3.new(-0.12743, -0.263447, 0.039605) },
		},
	},
	{
		Name = "LeftHand",
		MeshId = "rbxassetid://8650495301",
		Size = Vector3.new(0.69334, 1.101816, 0.744331),
		Collide = false,
		Attachments = {
			{ Name = "LeftWristRigAttachment", Pos = Vector3.new(-0.054612, 0.431979, 0.139739) },
			{ Name = "LeftGripAttachment", Pos = Vector3.new(0.077742, -0.147062, 0.139738) },
		},
	},
	{
		Name = "RightUpperArm",
		MeshId = "rbxassetid://8650495303",
		Size = Vector3.new(0.569859, 1.094842, 0.78279),
		Collide = false,
		Attachments = {
			{ Name = "RightShoulderRigAttachment", Pos = Vector3.new(-0.281589, 0.293912, -0.019024) },
			{ Name = "RightElbowRigAttachment", Pos = Vector3.new(0.037411, -0.304698, 0.122692) },
			{ Name = "RightShoulderAttachment", Pos = Vector3.new(-0.147589, 0.466201, -0.019024) },
		},
	},
	{
		Name = "RightLowerArm",
		MeshId = "rbxassetid://8650495271",
		Size = Vector3.new(0.627095, 0.947695, 0.616616),
		Collide = false,
		Attachments = {
			{ Name = "RightElbowRigAttachment", Pos = Vector3.new(-0.080102, 0.265816, 0.039605) },
			{ Name = "RightWristRigAttachment", Pos = Vector3.new(0.126898, -0.263447, 0.039605) },
		},
	},
	{
		Name = "RightHand",
		MeshId = "rbxassetid://8650495280",
		Size = Vector3.new(0.69334, 1.101816, 0.744331),
		Collide = false,
		Attachments = {
			{ Name = "RightWristRigAttachment", Pos = Vector3.new(0.05408, 0.431979, 0.139738) },
			{ Name = "RightGripAttachment", Pos = Vector3.new(-0.07792, -0.147062, 0.139738) },
		},
	},
	{
		Name = "LeftUpperLeg",
		MeshId = "rbxassetid://8650495362",
		Size = Vector3.new(0.759654, 1.378862, 0.769355),
		Collide = false,
		Attachments = {
			{ Name = "LeftHipRigAttachment", Pos = Vector3.new(-0.075534, 0.42579, 0.057853) },
			{ Name = "LeftKneeRigAttachment", Pos = Vector3.new(-0.026261, -0.547325, -0.050928) },
		},
	},
	{
		Name = "LeftLowerLeg",
		MeshId = "rbxassetid://8650495364",
		Size = Vector3.new(0.742, 1.077447, 0.821327),
		Collide = false,
		Attachments = {
			{ Name = "LeftKneeRigAttachment", Pos = Vector3.new(-0.005056, 0.351567, -0.153652) },
			{ Name = "LeftAnkleRigAttachment", Pos = Vector3.new(-0.002463, -0.336222, 0.071335) },
		},
	},
	{
		Name = "LeftFoot",
		MeshId = "rbxassetid://8650495382",
		Size = Vector3.new(0.836178, 0.62793, 1.242454),
		Collide = false,
		Attachments = {
			{ Name = "LeftAnkleRigAttachment", Pos = Vector3.new(0.00442, 0.032664, 0.255646) },
			{ Name = "LeftFootAttachment", Pos = Vector3.new(0.004421, -0.313143, 0.255648) },
		},
	},
	{
		Name = "RightUpperLeg",
		MeshId = "rbxassetid://8650495376",
		Size = Vector3.new(0.759654, 1.378862, 0.769355),
		Collide = false,
		Attachments = {
			{ Name = "RightHipRigAttachment", Pos = Vector3.new(0.075534, 0.42579, 0.057833) },
			{ Name = "RightKneeRigAttachment", Pos = Vector3.new(0.026534, -0.547169, -0.050947) },
		},
	},
	{
		Name = "RightLowerLeg",
		MeshId = "rbxassetid://8650495379",
		Size = Vector3.new(0.742, 1.077447, 0.821327),
		Collide = false,
		Attachments = {
			{ Name = "RightKneeRigAttachment", Pos = Vector3.new(0.005329, 0.351723, -0.153672) },
			{ Name = "RightAnkleRigAttachment", Pos = Vector3.new(0.002329, -0.336222, 0.071318) },
		},
	},
	{
		Name = "RightFoot",
		MeshId = "rbxassetid://8650495330",
		Size = Vector3.new(0.836178, 0.62793, 1.242454),
		Collide = false,
		Attachments = {
			{ Name = "RightAnkleRigAttachment", Pos = Vector3.new(-0.004554, 0.032664, 0.255629) },
			{ Name = "RightFootAttachment", Pos = Vector3.new(-0.004554, -0.313143, 0.255538) },
		},
	},
} :: { LimbSpec }

return MannequinTemplateManifest
