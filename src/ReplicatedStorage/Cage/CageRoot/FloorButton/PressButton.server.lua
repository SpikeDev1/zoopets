local m=script.Parent
local base=m:WaitForChild("Base")
local plate=m:WaitForChild("Plate")

base.Anchored=true
plate.Anchored=false
plate.CanCollide=true
plate.Color=Color3.fromRGB(220,40,40)
plate.Material=Enum.Material.Metal
plate.Massless=false

local a0=base:FindFirstChild("A0") or Instance.new("Attachment",base)
a0.Name="A0"
a0.Position=Vector3.new(0, base.Size.Y*0.5, 0)
a0.Axis=Vector3.new(0,1,0)

local a1=plate:FindFirstChild("A1") or Instance.new("Attachment",plate)
a1.Name="A1"
a1.Position=Vector3.new(0, -plate.Size.Y*0.5, 0)
a1.Axis=Vector3.new(0,1,0)

local prism=m:FindFirstChild("PrismaticConstraint") or Instance.new("PrismaticConstraint",m)
prism.Attachment0=a0
prism.Attachment1=a1
prism.LimitsEnabled=true
prism.UpperLimit=0
prism.LowerLimit=-0.3
prism.ActuatorType=Enum.ActuatorType.None

local spring=m:FindFirstChild("SpringConstraint") or Instance.new("SpringConstraint",m)
spring.Attachment0=a0
spring.Attachment1=a1
spring.FreeLength=0
spring.Stiffness=2500
spring.Damping=300

local nocc=m:FindFirstChild("NoCollisionConstraint") or Instance.new("NoCollisionConstraint",m)
nocc.Part0=base
nocc.Part1=plate

plate.CustomPhysicalProperties=PhysicalProperties.new(1,0.3,0.5)
plate.CFrame=base.CFrame*CFrame.new(0,(base.Size.Y+plate.Size.Y)/2+0.02,0)
