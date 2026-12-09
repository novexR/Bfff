

if not game:IsLoaded()then game.Loaded:Wait()
end 
-- VyreBlox UI layer: WindUI only. Existing feature callbacks are routed through
-- this compatibility adapter so the gameplay code below does not need rewriting.
local WindUI
 do
    local urls = {
        "https://github.com/Footagesus/WindUI/releases/latest/download/main.lua",
        "https://raw.githubusercontent.com/Footagesus/WindUI/main/dist/main.lua",
    }
    for _, url in ipairs(urls) do
        local ok, lib = pcall(function() return loadstring(game:HttpGet(url))() end)
        if ok and type(lib) == "table" then WindUI = lib; break end
    end
    if not WindUI then error("[VyreBlox] Could not load WindUI. HttpGet/loadstring is unavailable.") end
end

-- White-on-black theme from the supplied VyreBlox shell.
do
    local theme = {}
    pcall(function() for k, v in pairs(WindUI.Themes.Dark) do theme[k] = v end end)
    local overrides = {
        Accent="#FFFFFF", Background="#0A0A0A", Outline="#FFFFFF", Text="#FFFFFF",
        Placeholder="#9A9A9A", Button="#161616", Icon="#FFFFFF", Dialog="#0D0D0D",
        Toggle="#FFFFFF", Slider="#FFFFFF", Checkbox="#FFFFFF",
    }
    for k, hex in pairs(overrides) do
        if theme[k] ~= nil or k == "Accent" or k == "Background" or k == "Outline" then
            theme[k] = Color3.fromHex(hex)
        end
    end
    theme.Name = "VyreBlox"
    pcall(function() WindUI:AddTheme(theme) end)
end

local WindWindow = WindUI:CreateWindow({
    Title="VyreBlox", Icon="sparkles", Theme="VyreBlox", Acrylic=false,
    Transparent=false, Size=UDim2.fromOffset(660,460),
    MinSize=Vector2.new(560,350), MaxSize=Vector2.new(850,560),
    Resizable=true, AutoScale=true, NewElements=true, HideSearchBar=false,
    ScrollBarEnabled=false, SideBarWidth=190,
    Topbar={Height=44,ButtonsType="Default"},
    OpenButton={Title="VyreBlox",Enabled=true,Draggable=true,OnlyMobile=false,
        CornerRadius=UDim.new(1,0),StrokeThickness=2,
        Color=ColorSequence.new(Color3.fromHex("#FFFFFF"),Color3.fromHex("#D4D4D4"))},
    User={Enabled=false}, Config={Enabled=false,AutoSave=false,Folder=nil},
})
assert(WindWindow, "[VyreBlox] WindUI did not create a window")

local function copyText(value)
    local setter = setclipboard or toclipboard
    if type(setter) == "function" then return pcall(setter, tostring(value)) end
    return false
end
local UI = { Copy = copyText }

-- Preserve the source's existing control callbacks while rendering every
-- control with WindUI. Tab order is grouped into clear navigation categories.
local tabIcons = {
    Home="house", Farm="swords", Fruits="apple", Stats="chart-no-axes-column",
    Raids="swords", Sea="ship", ["Mirage and Race"]="moon-star", Fishing="fish",
    Shop="shopping-bag", Events="calendar", Items="package", Volcano="mountain",
    PvP="crosshair", Teleport="map-pin", Player="user", Visuals="eye", Server="server",
}
local tabOrder = {"Home","Farm","Fruits","Stats","Raids","Sea","Events","Items","Volcano","Mirage and Race","Fishing","Shop","Teleport","Player","Visuals","PvP","Server"}
local rawTabs, wrappedTabs = {}, {}
for _, title in ipairs(tabOrder) do
    local ok, tab = pcall(function() return WindWindow:Tab({Title=title,Icon=tabIcons[title] or "layout-grid"}) end)
    if ok and tab then rawTabs[title] = tab end
end

local function callControl(tab, method, spec)
    local raw = rawTabs[tab]
    if not raw then return {} end
    local title = spec.Name or spec.Title or ""
    local opts = {Title=title, Desc=spec.Desc, Callback=spec.Callback}
    if method == "Toggle" then
        opts.Value = spec.Default == true
        return raw:Toggle(opts) or {}
    elseif method == "Button" then
        return raw:Button(opts) or {}
    elseif method == "Dropdown" then
        opts.Values = spec.Options or {}
        opts.Value = spec.Default
        opts.Multi = spec.Multi == true
        opts.AllowNone = true
        local element = raw:Dropdown(opts) or {}
        return setmetatable({SetOptions=function(values)
            local setters = {"SetValues","Refresh","SetOptions"}
            for _, key in ipairs(setters) do
                if type(element[key]) == "function" then
                    local success = pcall(element[key], element, values)
                    if success then return end
                end
            end
        end}, {__index=element})
    elseif method == "Slider" then
        opts.Value = {Min=spec.Min or 0, Max=spec.Max or 100, Default=spec.Default or spec.Min or 0}
        opts.Step = spec.Step or 1
        opts.Suffix = spec.Suffix
        return raw:Slider(opts) or {}
    elseif method == "Section" then
        return raw:Section({Title=title}) or {}
    elseif method == "Label" then
        return raw:Paragraph({Title="Info",Content=title,Desc=title}) or {}
    elseif method == "Status" then
        local element = raw:Paragraph({Title=title,Content=spec.Desc or ""}) or {}
        return {SetDesc=function(value)
            if type(element.SetDesc) == "function" then pcall(element.SetDesc, element, value)
            elseif type(element.Set) == "function" then pcall(element.Set, element, {Content=value}) end
        end}
    end
    return {}
end

pcall(function() WindWindow:SelectTab(1) end)

local function wrapTab(title)
    if wrappedTabs[title] then return wrappedTabs[title] end
    local proxy = {}
    for _, method in ipairs({"Section","Toggle","Button","Dropdown","Slider","Label","Status"}) do
        proxy[method] = function(_, spec)
            if method == "Section" then spec = {Name=spec} end
            return callControl(title, method, spec or {})
        end
    end
    wrappedTabs[title] = proxy
    return proxy
end

local window = {
    Home = wrapTab("Home"),
    Notify = function(_, spec)
        pcall(function() WindUI:Notify({Title=spec.Title or "VyreBlox",Content=spec.Text or "",Duration=spec.Duration or 3}) end)
    end,
    CreateTab = function(_, title) return wrapTab(title) end,
    Popup = function(_, spec)
        local dialog = {Title=spec.Title or "Confirm",Content=spec.Text or "",Buttons={
            {Title="Cancel",Variant="Secondary"},
            {Title=spec.Confirm or "Confirm",Variant="Primary",Callback=spec.Callback},
        }}
        if type(WindWindow.Dialog) == "function" then pcall(WindWindow.Dialog, WindWindow, dialog)
        else pcall(function() WindUI:Notify({Title=dialog.Title,Content=dialog.Content,Duration=4}) end) end
    end,
}

-- White outline around the main window, as in the supplied shell.
local function addVyreBloxOutline()
    local gui = WindUI.ScreenGui
    if typeof(gui) ~= "Instance" then return false end
    local best, bestArea = nil, 0
    for _, d in ipairs(gui:GetDescendants()) do
        if d:IsA("Frame") and d.Visible and not d:GetAttribute("VyreBloxOutlined") then
            local size = d.AbsoluteSize
            if size.X >= 300 and size.Y >= 200 and size.X <= 1000 and size.Y <= 700 then
                local area = size.X * size.Y
                if area > bestArea then best, bestArea = d, area end
            end
        end
    end
    if not best then return false end
    local stroke = Instance.new("UIStroke")
    stroke.Name="VyreBloxOutline"; stroke.Color=Color3.new(1,1,1)
    stroke.Thickness=2; stroke.Transparency=0; stroke.ApplyStrokeMode=Enum.ApplyStrokeMode.Border
    stroke.Parent=best; best:SetAttribute("VyreBloxOutlined",true)
    return true
end
task.spawn(function()
    for _=1,30 do
        local ok, found = pcall(addVyreBloxOutline)
        if ok and found then return end
        task.wait(0.2)
    end
end)

local Players=game:GetService("Players")
local RunService=game:GetService("RunService")
local UserInputService=game:GetService("UserInputService")
local VirtualUser=game:GetService("VirtualUser")
local CollectionService=game:GetService("CollectionService")
local ReplicatedStorage=game:GetService("ReplicatedStorage")
local LocalPlayer=Players.LocalPlayer 
do 
local waitUntil=os.clock()+60
while os.clock()<waitUntil 
do 
local character=LocalPlayer.Character 
if character and character:FindFirstChild("HumanoidRootPart")and LocalPlayer:FindFirstChild("Data")and ReplicatedStorage:FindFirstChild("Remotes")then break 
end task.wait(0.5)
end 
end 
local running=true 
local connections,config={},{material=false,materialName="Bones",bossHop=false,elite=false,cake=false,sea=false,seaList={},sail=false,sailSpeed=120,seek={},seekAlert=true,moon=false,v3=false,v4=false,trial=false,level=false,boss=false,bossName="Any",buso=false,skills={},skillSpam=false,raid=false,safe=false,safeHealth=25,fly=false,flySpeed=80,noclip=false,water=false,randomFruit=false,farm=false,farmTarget="Nearest",weapon="Melee",height=12,speed=180,bring=true,hits=true,finisher=false,finishAt=30,range=3000,fruit=false,store=false,chests=false,fruitAlert=true,stats=false,statList={},statAmount=1,walk=false,walkSpeed=40,jump=false,antiAfk=true,espPlayers=false,espFruits=false,espChests=false,espEnemies=false,espIslands=false,}
local 
function addConnection(signal,callback)connections[#connections+1]=signal:Connect(callback)
end 
local espFolder=Instance.new("Folder")espFolder.Name="VyreBloxESP"espFolder.Parent=LocalPlayer:WaitForChild("PlayerGui")
local stopFly,stopNoclip 
local 
function notify(msg,duration)window:Notify({Title="VyreBlox",Text=msg,Duration=duration or 3})
end 
local 
function getCharacter()
local char=LocalPlayer.Character 
local rootPart=char and char:FindFirstChild("HumanoidRootPart")
local humanoid=char and char:FindFirstChildOfClass("Humanoid")
if rootPart and humanoid and humanoid.Health>0 then 
return rootPart,humanoid,char 
end 
end 
local 
function invokeRemote(...)
local remotes=ReplicatedStorage:FindFirstChild("Remotes")
local commRemote=remotes and remotes:FindFirstChild("CommF_")
if not commRemote then 
return false,"game remote not found"end 
return pcall(commRemote.InvokeServer,commRemote,...)
end 
local 
function getPosition(instance)
if instance:IsA("BasePart")then 
return instance.Position 
end 
if instance:IsA("Model")then 
return instance:GetPivot().Position 
end 
local basePart=instance:FindFirstChildWhichIsA("BasePart",true)
return basePart and basePart.Position 
end 
local seaLookup={[2753915549]=1,[85211729168715]=1,[4442272183]=2,[79091703265657]=2,[7449423635]=3,[100117331123089]=3}
local currentSea=seaLookup[game.PlaceId]
local spawnPoints=({{Vector3.new(-7894,5547,-380),Vector3.new(-4607,874,-1667),Vector3.new(61163,11,1819),Vector3.new(4050,-1,-1814)},{Vector3.new(-390,332,673),Vector3.new(2285,15,905),Vector3.new(923,126,32852),Vector3.new(-6509,83,-133)},{Vector3.new(5657,1013,-335),Vector3.new(-12462,375,-7552),Vector3.new(-5036,315,-3179),Vector3.new(28286,14897,103)},})[currentSea or 1]
local lastTeleport=0
local 
function getDistance(targetPos,skipTeleport)
local root=getCharacter()
if not root then 
return math.huge 
end 
local delta=targetPos-root.Position 
local dist=delta.Magnitude 
if currentSea and dist>3500 and os.clock()>lastTeleport then 
local bestIdx,bestDist 
for idx,spawn in ipairs(spawnPoints)
do 
local spawnDist=(spawn-targetPos).Magnitude 
if not bestDist or spawnDist<bestDist then bestIdx,bestDist=spawn,spawnDist 
end 
end 
if bestDist+1000<dist then lastTeleport=os.clock()+8task.spawn(invokeRemote,"requestEntrance",bestIdx)
end 
end 
local travelResult=math.min(dist,config.speed*skipTeleport)root.AssemblyLinearVelocity=Vector3.zero 
if dist>0.01 then root.CFrame=root.CFrame.Rotation+root.Position+delta.Unit*travelResult 
end 
return dist-travelResult 
end 
local 
function flyToPosition(targetVec)
local stepVec=targetVec:FindFirstChildOfClass("Humanoid")
local arrived=targetVec:FindFirstChild("Health")
local getEnemy=targetVec:FindFirstChild("HumanoidRootPart")
local enemies=stepVec and stepVec.Health or(arrived and arrived:IsA("ValueBase")and tonumber(arrived.Value))or 0
if getEnemy and enemies>0 then 
return getEnemy 
end 
end 
local 
function enemy()
local enemyRoot={}
for attackEnemy,attackRoot in ipairs({"Enemies","SeaBeasts"})
do 
local attackHum=workspace:FindFirstChild(attackRoot)
for attackChar,useWeapon in ipairs(attackHum and attackHum:GetChildren()or{})
do enemyRoot[#enemyRoot+1]=useWeapon 
end 
end 
return enemyRoot 
end 
local tool={{1,"Bandit","BanditQuest1",1},{10,"Monkey","JungleQuest",1},{15,"Gorilla","JungleQuest",2},{30,"Pirate","BuggyQuest1",1},{40,"Brute","BuggyQuest1",2},{60,"Desert Bandit","DesertQuest",1},{75,"Desert Officer","DesertQuest",2},{90,"Snow Bandit","SnowQuest",1},{100,"Snowman","SnowQuest",2},{120,"Chief Petty Officer","MarineQuest2",1},{150,"Sky Bandit","SkyQuest",1},{175,"Dark Master","SkyQuest",2},{190,"Prisoner","PrisonerQuest",1},{210,"Dangerous Prisoner","PrisonerQuest",2},{250,"Toga Warrior","ColosseumQuest",1},{275,"Gladiator","ColosseumQuest",2},{300,"Military Soldier","MagmaQuest",1},{325,"Military Spy","MagmaQuest",2},{375,"Fishman Warrior","FishmanQuest",1},{400,"Fishman Commando","FishmanQuest",2},{450,"God's Guard","SkyExp1Quest",1},{475,"Shanda","SkyExp1Quest",2},{525,"Royal Squad","SkyExp2Quest",1},{550,"Royal Soldier","SkyExp2Quest",2},{625,"Galley Pirate","FountainQuest",1},{650,"Galley Captain","FountainQuest",2},{700,"Raider","Area1Quest",1},{725,"Mercenary","Area1Quest",2},{775,"Swan Pirate","Area2Quest",1},{800,"Factory Staff","Area2Quest",2},{875,"Marine Lieutenant","MarineQuest3",1},{900,"Marine Captain","MarineQuest3",2},{950,"Zombie","ZombieQuest",1},{975,"Vampire","ZombieQuest",2},{1000,"Snow Trooper","SnowMountainQuest",1},{1050,"Winter Warrior","SnowMountainQuest",2},{1100,"Lab Subordinate","IceSideQuest",1},{1125,"Horned Warrior","IceSideQuest",2},{1175,"Magma Ninja","FireSideQuest",1},{1200,"Lava Pirate","FireSideQuest",2},{1250,"Ship Deckhand","ShipQuest1",1},{1275,"Ship Engineer","ShipQuest1",2},{1300,"Ship Steward","ShipQuest2",1},{1325,"Ship Officer","ShipQuest2",2},{1350,"Arctic Warrior","FrostQuest",1},{1375,"Snow Lurker","FrostQuest",2},{1425,"Sea Soldier","ForgottenQuest",1},{1450,"Water Fighter","ForgottenQuest",2},{1500,"Pirate Millionaire","PiratePortQuest",1},{1525,"Pistol Billionaire","PiratePortQuest",2},{1575,"Dragon Crew Warrior","DragonCrewQuest",1},{1600,"Dragon Crew Archer","DragonCrewQuest",2},{1625,"Hydra Enforcer","VenomCrewQuest",1},{1650,"Venomous Assailant","VenomCrewQuest",2},{1700,"Marine Commodore","MarineTreeIsland",1},{1725,"Marine Rear Admiral","MarineTreeIsland",2},{1775,"Fishman Raider","DeepForestIsland3",1},{1800,"Fishman Captain","DeepForestIsland3",2},{1825,"Forest Pirate","DeepForestIsland",1},{1850,"Mythological Pirate","DeepForestIsland",2},{1900,"Jungle Pirate","DeepForestIsland2",1},{1925,"Musketeer Pirate","DeepForestIsland2",2},{1975,"Reborn Skeleton","HauntedQuest1",1},{2000,"Living Zombie","HauntedQuest1",2},{2025,"Demonic Soul","HauntedQuest2",1},{2050,"Posessed Mummy","HauntedQuest2",2},{2075,"Peanut Scout","NutsIslandQuest",1},{2100,"Peanut President","NutsIslandQuest",2},{2125,"Ice Cream Chef","IceCreamIslandQuest",1},{2150,"Ice Cream Commander","IceCreamIslandQuest",2},{2200,"Cookie Crafter","CakeQuest1",1},{2225,"Cake Guard","CakeQuest1",2},{2250,"Baking Staff","CakeQuest2",1},{2275,"Head Baker","CakeQuest2",2},{2300,"Cocoa Warrior","ChocQuest1",1},{2325,"Chocolate Bar Battler","ChocQuest1",2},{2350,"Sweet Thief","ChocQuest2",1},{2375,"Candy Rebel","ChocQuest2",2},{2450,"Isle Outlaw","TikiQuest1",1},{2475,"Island Boy","TikiQuest1",2},{2500,"Sun-kissed Warrior","TikiQuest2",1},{2525,"Isle Champion","TikiQuest2",2},{2550,"Serpent Hunter","TikiQuest3",1},{2575,"Skull Slayer","TikiQuest3",2},{2600,"Reef Bandit","SubmergedQuest1",1},{2625,"Coral Pirate","SubmergedQuest1",2},{2650,"Sea Chanter","SubmergedQuest2",1},{2675,"Ocean Prophet","SubmergedQuest2",2},{2700,"High Disciple","SubmergedQuest3",1},{2725,"Grand Devotee","SubmergedQuest3",2},}pcall(function()
local questName=require(ReplicatedStorage:WaitForChild("Quests",5))
local questGiver={BartiloQuest=true,CitizenQuest=true,MarineQuest=true}
local startQuest={}
for abandonQuest,doQuest in pairs(questName)
do 
for questTarget,farmLoop in pairs(type(doQuest)=="table"and not questGiver[abandonQuest]and doQuest or{})
do 
local farmResult,collectFruits=type(farmLoop)=="table"and tonumber(farmLoop.LevelReq),type(farmLoop)=="table"and farmLoop.Task 
local fruitList,fruit=nil,0
if type(collectFruits)=="table"then fruitList,fruit=next(collectFruits)
end 
if farmResult and type(fruitList)=="string"and(tonumber(fruit)or 0)>1 then startQuest[#startQuest+1]={farmResult,fruitList,abandonQuest,questTarget}
end 
end 
end if#startQuest>40 then table.sort(startQuest,function(fruitPos,storeFruits)
return fruitPos[1]<storeFruits[1]
end)tool=startQuest 
end 
end)
local storeList={"The Gorilla King","Bobby","Yeti","Vice Admiral","Warden","Magma General","Fishman Lord","Sky Warlord","Lightning God","Cyborg","The Saw","Greybeard","Ice Admiral","Saber Expert","Mob Leader","Diamond","Jeremy","Orbitus","Don Swan","Smoke Admiral","Cursed Captain","Darkbeard","Order","Awakened Ice Admiral","Tide Keeper","Stone","Hydra Leader","Kilo Admiral","Captain Elephant","Beautiful Pirate","Cake Queen","Longma","Soul Reaper","rip_indra True Form","Cake Prince","Dough King","Diablo","Deandre","Urban","Tyrant of the Skies"}
local storeItem={["Wysper"]="Sky Warlord",["Thunder God"]="Lightning God",["Magma Admiral"]="Magma General"}
local collectChests={["The Gorilla King"]={-1089,8,-489},Bobby={-1087,47,4040},["The Saw"]={-785,72,1604},Yeti={1219,138,-1488},["Mob Leader"]={-2845,7,5357},["Vice Admiral"]={-5007,88,4353},["Saber Expert"]={-1459,30,-51},Warden={5278,2,944},["Magma General"]={-5766,83,8718},["Fishman Lord"]={61260,31,1193},["Sky Warlord"]={-7866,5576,-547},["Lightning God"]={-7995,5761,-2089},Cyborg={6094,74,3826},["Ice Admiral"]={1266,26,-1400},Greybeard={-5081,85,4257},Diamond={-1577,199,14},Jeremy={2007,449,854},Orbitus={-2173,103,-4015},["Don Swan"]={2286,15,864},["Smoke Admiral"]={-5275,21,-5261},["Awakened Ice Admiral"]={6404,340,-6895},["Tide Keeper"]={-3796,106,-11421},Darkbeard={3677,63,-3145},["Cursed Captain"]={917,181,33422},Order={-6217,28,-5053},Stone={-1028,92,6579},["Hydra Leader"]={5822,1019,-74},["Kilo Admiral"]={2764,432,-7144},["Captain Elephant"]={-13377,433,-8071},["Beautiful Pirate"]={5284,23,-111},["Cake Queen"]={-679,381,-11114},Longma={-10239,390,-9550},["Soul Reaper"]={-9525,316,6656},["Cake Prince"]={-2077,252,-12373},["Dough King"]={-2077,252,-12373},["Tyrant of the Skies"]={-16268,152,1390},["rip_indra True Form"]={-5333,424,-2673},["Jungle Pirate"]={-11975,331,-10620},["Fishman Raider"]={-10993,332,-8940},["Cocoa Warrior"]={620,79,-12581},["Dragon Crew Warrior"]={6594,383,139},["Pistol Billionaire"]={-85,86,6132},["Mythological Pirate"]={-13545,470,-6917},["Demonic Soul"]={-9495,453,5977},["Magma Ninja"]={-5428,78,-5959},["Ship Deckhand"]={911,126,33159},["Water Fighter"]={-3385,239,-10542},["Factory Staff"]={295,73,-56},Vampire={-6033,7,-1317},Shanda={-4698,845,-1912},Brute={-1145,15,4350},["Military Soldier"]={-5815,84,8820},["Fishman Warrior"]={61123,19,1569},}
local 
function chestList(chest)chest=chest:gsub("%s*%[.-%]","")
return storeItem[chest]or chest 
end 
local chestPrompt={["Angel Wings"]={"Shanda","Royal Squad","Royal Soldier"},["Bones"]={"Reborn Skeleton","Living Zombie","Demonic Soul","Posessed Mummy"},["Conjured Cocoa"]={"Cocoa Warrior","Chocolate Bar Battler"},["Demonic Wisp"]={"Demonic Soul"},["Dragon Scale"]={"Dragon Crew Warrior","Dragon Crew Archer"},["Ectoplasm"]={"Ship Deckhand","Ship Engineer","Ship Steward","Ship Officer"},["Fish Tail"]={"Fishman Warrior","Fishman Commando","Fishman Raider","Fishman Captain"},["Gunpowder"]={"Pistol Billionaire"},["Magma Ore"]={"Military Soldier","Military Spy","Magma Ninja","Lava Pirate"},["Mini Tusk"]={"Mythological Pirate"},["Mystic Droplet"]={"Sea Soldier","Water Fighter"},["Radioactive Material"]={"Factory Staff"},["Scrap Metal and Leather"]={"Brute","Pirate","Mercenary","Pirate Millionaire"},["Vampire Fang"]={"Vampire"},}
local espUpdate={"Diablo","Deandre","Urban"}
local espPlayer={"Cake Prince","Dough King","Cookie Crafter","Cake Guard","Baking Staff","Head Baker"}
local espLabel={"Sea Beast","Shark","Piranha","Terrorshark","Fish Crew Member","Haunted Crew Member","FishBoat","PirateBrigade","PirateGrandBrigade"}
local 
function espEnemy(espFruit,espChest)
for espIsland,serverHop in ipairs(espFruit)
do 
if serverHop==espChest then 
return true 
end 
end 
return false 
end 
local 
function hopResult(hopData)
if hopData.Parent and hopData.Parent.Name=="SeaBeasts"then 
return "Sea Beast"end 
return chestList(hopData.Name)
end 
local serverList,targetServer,autoStats,statPoint 
local statResult={"Tyrant of the Skies","Serpent Hunter","Skull Slayer","Sun-kissed Warrior","Isle Champion"}
local 
function bossHop()
if targetServer then 
return targetServer 
end 
if config.item and serverList then 
return serverList()
end 
if config.law then return{"Order"}
end 
if config.leviathan then return{"Leviathan"}
end 
if config.factory then return{"Core"}
end 
if config.reaper then return{"Soul Reaper"}
end 
if config.dough then return{"Dough King"}
end 
if config.indra then return{"rip_indra True Form","rip_indra"}
end 
if config.tyrant then 
return statResult 
end 
if config.elite then 
return espUpdate 
end 
if config.cake then 
return espPlayer 
end 
if config.material then 
return chestPrompt[config.materialName]
end 
end 
local bossCheck={}
for bossResult,raidFight in ipairs(storeList)
do bossCheck[raidFight]=true 
end 
local raidEnemy,raidResult={},0
local 
function seaEvent()
if os.clock()-raidResult>15 then raidEnemy,raidResult={},os.clock()
local seaBeast=workspace:FindFirstChild("_WorldOrigin")
local seaResult=seaBeast and seaBeast:FindFirstChild("EnemySpawns")
for autoSail,sailSeat in ipairs(seaResult and seaResult:GetChildren()or{})
do 
local sailResult=getPosition(sailSeat)
if sailResult then 
local islandNotify=chestList(sailSeat.Name)raidEnemy[islandNotify]=raidEnemy[islandNotify]or{}table.insert(raidEnemy[islandNotify],sailResult)
end 
end 
end 
return raidEnemy 
end 
local 
function islandCheck(islandResult)
local autoFish=getCharacter()
local fishState,fishResult 
for antiFkLoop,afkResult in ipairs(seaEvent()[islandResult]or{})
do 
local walkLoop=autoFish and(afkResult-autoFish.Position).Magnitude or 0
if not fishResult or walkLoop<fishResult then fishState,fishResult=afkResult,walkLoop 
end 
end 
if fishState then 
return fishState 
end 
for jumpLoop,noclipLoop in ipairs(ReplicatedStorage:GetChildren())
do 
if noclipLoop:IsA("Model")and chestList(noclipLoop.Name)==islandResult and flyToPosition(noclipLoop)then 
return getPosition(noclipLoop)
end 
end 
local waterLoop=collectChests[islandResult]
return waterLoop and Vector3.new(waterLoop[1],waterLoop[2],waterLoop[3])
end 
local autoLevel={{0,699},{700,1499},{1500,99999}}
local 
function levelResult()
local _cw=LocalPlayer:FindFirstChild("Data")
local _cx=_cw and _cw:FindFirstChild("Level")
if not _cx then 
return nil 
end 
local _cy=autoLevel[currentSea]
for _cz=#tool,1,-1
do 
local _cA=tool[_cz]
local _cB 
if _cy then _cB=_cA[1]>=_cy[1]and _cA[1]<=_cy[2]
else _cB=seaEvent()[_cA[2]]
end 
if _cx.Value>=_cA[1]and _cB then 
return _cA 
end 
end 
end 
local 
function _cC()
local _cD=LocalPlayer:FindFirstChild("PlayerGui")
local _cE=_cD and _cD:FindFirstChild("TrackedQuestFrame")
local _cF=_cE and _cE:FindFirstChild("Frame")
if _cF then 
if not _cE.Enabled or not _cF.Visible then 
return false 
end 
local _cG={}
for _cH,_cI in ipairs(_cF:GetDescendants())
do 
if _cI:IsA("TextLabel")then _cG[#_cG+1]=_cI.Text 
end 
end 
return true,table.concat(_cG," ")
end 
local _cJ=_cD and _cD:FindFirstChild("Main")
local _cK=_cJ and _cJ:FindFirstChild("Quest")
if not _cK or not _cK.Visible then 
return false 
end 
local _cL=_cK:FindFirstChild("Title",true)
return true,_cL and _cL:IsA("TextLabel")and _cL.Text or""end 
local _cM pcall(function()_cM=require(ReplicatedStorage:FindFirstChild("GuideModule"))
end)
local 
function _cN()
local _cO=_cM and type(_cM.Data)=="table"and _cM.Data.LastClosestNPC 
if not _cO then 
return nil 
end 
for _cP,_cQ in ipairs({workspace:FindFirstChild("NPCs")or false,ReplicatedStorage:FindFirstChild("NPCs")or false})
do 
local _cR=_cQ and _cQ:FindFirstChild(tostring(_cO))
if _cR then 
return getPosition(_cR)
end 
end 
end 
local _cS,_cT=nil,0
local 
function _cU()
return config.level and not config.boss and not config.raid and not bossHop()
end 
local 
function _cV(_cW)
local _cX=chestList(_cW.Name)
if config.sea and config.seaList[hopResult(_cW)]then 
return true 
end 
if _cW.Parent and _cW.Parent.Name=="SeaBeasts"then 
return config.leviathan and _cX=="Leviathan"end 
if config.trial or config.dungeon then 
return true 
end 
if config.pirateRaid then 
local _cY=getPosition(_cW)
return _cY~=nil and(_cY-Vector3.new(-5496,314,-2841)).Magnitude<2500
end 
if config.raid then 
return true 
end 
if config.boss then 
return config.bossName=="Any"and bossCheck[_cX]==true or _cX==config.bossName 
end 
local _cZ=bossHop()
if _cZ then 
return espEnemy(_cZ,_cX)
end 
if config.level then 
local _da=levelResult()
return _da~=nil and _cX==_da[2]
end 
return config.farm and(config.farmTarget=="Nearest"or _cX==config.farmTarget)
end 
local 
function _db()
local _dc=getCharacter()
if not _dc then 
return nil 
end 
local _dd,_de=nil,config.trial and 1500 or config.dungeon and 5000 or(config.pirateRaid or config.level or config.boss or bossHop())and math.huge or config.range 
for _df,_dg in ipairs(enemy())
do 
local _dh=flyToPosition(_dg)
if _dh and _cV(_dg)then 
local _di=(_dh.Position-_dc.Position).Magnitude 
if _di<_de then _dd,_de=_dg,_di 
end 
end 
end 
return _dd 
end 
local 
function _dj()
if config.raid then 
local _dk=workspace:FindFirstChild("_WorldOrigin")
local _dl=_dk and _dk:FindFirstChild("Locations")
for _dm=5,1,-1
do 
local _dn=_dl and _dl:FindFirstChild("Island ".._dm)
local _do=getCharacter()
local _dp=_dn and getPosition(_dn)
if _dp and _do and(_dp-_do.Position).Magnitude<4500 then 
return _dp+Vector3.new(0,60,0)
end 
end 
elseif config.boss and config.bossName~="Any"then 
local _dq=islandCheck(config.bossName)
return _dq and _dq+Vector3.new(0,40,0)
elseif bossHop()then 
for _dr,_ds in ipairs(bossHop())
do 
local _dt=islandCheck(_ds)
if _dt then 
return _dt+Vector3.new(0,40,0)
end 
end 
elseif config.level then 
local _du=levelResult()
local _dv=_du and islandCheck(_du[2])
return _dv and _dv+Vector3.new(0,40,0)
end 
end 
local _dw 
local _dx="none"local 
function _dy()
local _dz,_dA,_dB=getCharacter()
if not _dA then 
return nil 
end 
local _dC=config.weapon 
if config.finisher and _dw and _dw()then _dC="Blox Fruit"end 
local _dD=_dB:FindFirstChildOfClass("Tool")
if _dD and _dD.ToolTip==_dC then 
return _dD 
end 
for _dE,_dF in ipairs(LocalPlayer.Backpack:GetChildren())
do 
if _dF:IsA("Tool")and _dF.ToolTip==_dC then _dA:EquipTool(_dF)
return _dF 
end 
end 
end 
local 
function _dG(_dH)
return _dH:IsA("Tool")and _dH.Name:find("Fruit",1,true)~=nil 
end 
local 
function _dI()
local _dJ={}
for _dK,_dL in ipairs(workspace:GetChildren())
do if(_dG(_dL)or(_dL:IsA("Model")and _dL.Name:find("Fruit",1,true)and _dL:FindFirstChild("Handle")))and getPosition(_dL)then _dJ[#_dJ+1]=_dL 
end 
end 
return _dJ 
end 
local 
function _dM()
local _dN={}
for _dO,_dP in ipairs(CollectionService:GetTagged("_ChestTagged"))
do 
if _dP:IsDescendantOf(workspace)and not _dP:GetAttribute("IsDisabled")and getPosition(_dP)then _dN[#_dN+1]=_dP 
end 
end 
return _dN 
end 
local _dQ={}
local 
function _dR(_dS)
local _dT=getCharacter()
if not _dT then 
return nil 
end 
local _dU,_dV 
for _dW,_dX in ipairs(_dS)
do if(_dQ[_dX]or 0)<os.clock()then 
local _dY=(getPosition(_dX)-_dT.Position).Magnitude 
if not _dV or _dY<_dV then _dU,_dV=_dX,_dY 
end 
end 
end 
return _dU 
end 
local 
function _dZ()
local _ea=0
for _eb,_ec in ipairs({LocalPlayer.Backpack,LocalPlayer.Character})
do 
for _ed,_ee in ipairs(_ec:GetChildren())
do 
if _dG(_ee)then 
local _ef,_eg=invokeRemote("StoreFruit",_ee:GetAttribute("OriginalName")or _ee.Name,_ee)
if _ef and _eg==true then _ea=_ea+1
end 
end 
end 
end 
return _ea 
end window.Home:Section("VyreBlox")
window.Home:Label("Blox Fruits utility interface")
local _ej=window:CreateTab("Farm")
local _ek=_ej:Status({Name="Auto Farm",Desc="Off"})_ej:Section("Leveling")_ej:Toggle({Name="Auto Level",Desc="Takes the best quest 
for your level and farms it",Callback=function(_el)config.level=_el 
end})_ej:Toggle({Name="Auto Buso Haki",Desc="Keeps your armament haki on",Callback=function(_em)config.buso=_em 
end})_ej:Section("Bosses")_ej:Toggle({Name="Auto Boss",Desc="Goes to the boss and fights it",Callback=function(_en)config.boss=_en 
end})
local _eo={"Any"}
for _ep,_eq in ipairs(storeList)
do _eo[#_eo+1]=_eq 
end _ej:Dropdown({Name="Boss",Desc="Any fights whichever boss is loaded",Options=_eo,Default="Any",Callback=function(_er)config.bossName=_er 
end})_ej:Button({Name="Check Bosses",Desc="Lists bosses loaded near you",Action="Check",Callback=function()
local _es={}
local _et=workspace:FindFirstChild("Enemies")
for _eu,_ev in ipairs(_et and _et:GetChildren()or{})
do 
if bossCheck[chestList(_ev.Name)]and flyToPosition(_ev)then _es[#_es+1]=chestList(_ev.Name)
end 
end notify(#_es>0 and table.concat(_es,", ")or "No bosses nearby",5)
end})_ej:Toggle({Name="Boss Server Hop",Desc="Hops 
if the picked boss isn't here after 25 seconds",Callback=function(_ew)config.bossHop=_ew 
end})_ej:Toggle({Name="Auto Elite Hunter",Desc="Takes the elite quest and hunts it (Third Sea)",Callback=function(_ex)config.elite=_ex 
end})_ej:Toggle({Name="Auto Cake Prince",Desc="Farms the cake island and its boss (Third Sea)",Callback=function(_ey)config.cake=_ey 
end})_ej:Section("Materials")_ej:Toggle({Name="Auto Material",Desc="Farms the enemies that drop it",Callback=function(_ez)config.material=_ez 
end})
local _eA={}
for _eB in pairs(chestPrompt)
do _eA[#_eA+1]=_eB 
end table.sort(_eA)_ej:Dropdown({Name="Material",Desc="Must drop in the sea you're in",Options=_eA,Default="Bones",Callback=function(_eC)config.materialName=_eC 
end})_ej:Section("Skills")_ej:Toggle({Name="Use Skills",Desc="Presses your picked skills 
while fighting",Callback=function(_eD)config.skillSpam=_eD 
end})_ej:Dropdown({Name="Skill Keys",Desc="Good 
for mastery farming",Options={"Z","X","C","V","F"},Multi=true,Default={},Callback=function(_eE)config.skills=_eE 
end})_ej:Section("Safety")_ej:Toggle({Name="Safe Mode",Desc="Flies up when your health is low",Callback=function(_eF)config.safe=_eF 
end})_ej:Slider({Name="Safe Below",Desc="Health that triggers Safe Mode",Min=5,Max=80,Default=25,Suffix="%",Callback=function(_eG)config.safeHealth=_eG 
end})_ej:Section("Farming")_ej:Toggle({Name="Auto Farm",Desc="Flies to enemies and attacks them",Callback=function(_eH)config.farm=_eH 
end})
local 
function _eI()
local _eJ,_eK={},{}
local _eL=workspace:FindFirstChild("Enemies")
for _eM,_eN in ipairs(_eL and _eL:GetChildren()or{})
do 
if not _eJ[_eN.Name]and flyToPosition(_eN)then _eJ[_eN.Name]=true _eK[#_eK+1]=_eN.Name 
end 
end table.sort(_eK)table.insert(_eK,1,"Nearest")
return _eK 
end 
local _eP=_ej:Dropdown({Name="Target",Desc="Enemies loaded near you",Options=_eI(),Default="Nearest",Callback=function(_eO)config.farmTarget=_eO 
end})_ej:Button({Name="Refresh Targets",Desc="Updates the enemy list",Action="Refresh",Callback=function()
local _eQ=_eI()_eP.SetOptions(_eQ)notify((#_eQ-1).." enemy types nearby")
end})_ej:Dropdown({Name="Weapon",Desc="What to attack with",Options={"Melee","Sword","Gun","Blox Fruit"},Default="Melee",Callback=function(_eR)config.weapon=_eR 
end})_ej:Toggle({Name="Register Hits",Desc="Hits every enemy close to you, turn off to click instead",Default=true,Callback=function(_eS)config.hits=_eS 
end})_ej:Toggle({Name="Bring Enemies",Desc="Pulls the same enemies together",Default=true,Callback=function(_eT)config.bring=_eT 
end})_ej:Toggle({Name="Fruit Finisher",Desc="Finishes enemies with fruit skills 
for mastery",Callback=function(_eU)config.finisher=_eU 
end})_ej:Slider({Name="Finish Below",Desc="Enemy health that switches to the fruit",Min=5,Max=90,Default=30,Suffix="%",Callback=function(_eV)config.finishAt=_eV 
end})_ej:Section("Movement")_ej:Slider({Name="Hover Height",Desc="How far above the enemy",Min=2,Max=30,Default=12,Callback=function(_eW)config.height=_eW 
end})_ej:Slider({Name="Travel Speed",Desc="Lower 
if you get pulled back",Min=50,Max=350,Default=180,Step=5,Callback=function(_eX)config.speed=_eX 
end})_ej:Slider({Name="Search Range",Desc="How far to look 
for enemies",Min=200,Max=8000,Default=3000,Step=100,Callback=function(_eY)config.range=_eY 
end})
local _eZ=window:CreateTab("Fruits")_eZ:Section("Fruits")_eZ:Toggle({Name="Auto Collect Fruits",Desc="Flies to fruits on the ground",Callback=function(_fa)config.fruit=_fa 
end})_eZ:Toggle({Name="Auto Store Fruits",Desc="Stores fruits you are carrying",Callback=function(_fb)config.store=_fb 
end})_eZ:Toggle({Name="Fruit Notifier",Desc="Tells you when a fruit appears",Default=true,Callback=function(_fc)config.fruitAlert=_fc 
end})_eZ:Button({Name="Find Fruits",Desc="Lists fruits in this server",Action="Find",Callback=function()
local _fd={}
for _fe,_ff in ipairs(_dI())
do _fd[#_fd+1]=_ff.Name 
end notify(#_fd>0 and table.concat(_fd,", ")or "No fruits on the ground",5)
end})_eZ:Button({Name="Store Now",Desc="Stores every fruit you carry",Action="Store",Callback=function()notify("Stored ".._dZ().." fruits")
end})_eZ:Toggle({Name="Auto Random Fruit",Desc="Rolls at the fruit gacha when it's ready",Callback=function(_fg)config.randomFruit=_fg 
end})_eZ:Section("Chests")_eZ:Toggle({Name="Auto Collect Chests",Desc="Flies from chest to chest",Callback=function(_fh)config.chests=_fh 
end})
local _fi=window:CreateTab("Stats")_fi:Section("Stat Points")_fi:Toggle({Name="Auto Stats",Desc="Spends points on your picks",Callback=function(_fj)config.stats=_fj 
end})_fi:Dropdown({Name="Stats",Desc="Where points go",Options={"Melee","Defense","Sword","Gun","Demon Fruit"},Multi=true,Default={},Callback=function(_fk)config.statList=_fk 
end})_fi:Slider({Name="Points Each Time",Desc="Added per stat",Min=1,Max=100,Default=1,Callback=function(_fl)config.statAmount=_fl 
end})
local _fm=window:CreateTab("Raids")
local _fn="Flame"_fm:Section("Raid Chips")_fm:Dropdown({Name="Chip",Desc="Which raid to buy",Options={"Flame","Ice","Quake","Light","Dark","Spider","Rumble","Magma","Buddha","Sand"},Default="Flame",Callback=function(_fo)_fn=_fo 
end})_fm:Button({Name="Buy Chip",Desc="Needs the beli or a fruit, as usual",Action="Buy",Callback=function()
local _fp,_fq=invokeRemote("RaidsNpc","Select",_fn)notify(_fp and "Asked 
for a ".._fn.." chip"or "Failed: "..tostring(_fq))
end})_fm:Section("Fighting")_fm:Toggle({Name="Auto Raid Fight",Desc="Clears enemies and moves to the next raid island",Callback=function(_fr)config.raid=_fr 
end})_fm:Label("Start the raid yourself, then turn this on.")
local _fs=window:CreateTab("Sea")_fs:Section("Sea Events")_fs:Toggle({Name="Auto Sea Events",Desc="Attacks the picked sea enemies when they appear",Callback=function(_ft)config.sea=_ft 
end})_fs:Dropdown({Name="Targets",Desc="What to attack",Options=espLabel,Multi=true,Default={},Callback=function(_fu)config.seaList=_fu 
end})_fs:Section("Boat")
local _fv="PirateGrandBrigade"_fs:Dropdown({Name="Boat",Desc="Which boat to buy",Options={"PirateGrandBrigade","MarineGrandBrigade","PirateBrigade","MarineBrigade","PirateSloop","MarineSloop"},Default=_fv,Callback=function(_fw)_fv=_fw 
end})_fs:Button({Name="Buy Boat",Desc="Stand at a boat dealer",Action="Buy",Callback=function()
local _fx,_fy=invokeRemote("BuyBoat",_fv)notify(_fx and "Boat request sent"or "Failed: "..tostring(_fy))
end})_fs:Toggle({Name="Auto Sail",Desc="Drives forward 
while you sit at the wheel",Callback=function(_fz)config.sail=_fz 
end})_fs:Slider({Name="Sail Speed",Desc="Lower 
if the boat snaps back",Min=30,Max=250,Default=120,Step=5,Callback=function(_fA)config.sailSpeed=_fA 
end})
local _fB={["Mirage Island"]="MysticIsland",["Kitsune Island"]="KitsuneIsland",["Prehistoric Island"]="PrehistoricIsland",["Frozen Dimension"]="FrozenDimension"}
local _fC={"Mirage Island","Kitsune Island","Prehistoric Island","Frozen Dimension"}
local 
function _fD(_fE)
local _fF=workspace:FindFirstChild("Map")
local _fG=_fF and _fF:FindFirstChild(_fB[_fE])
if _fG then 
return _fG,getPosition(_fG)
end 
local _fH=workspace:FindFirstChild("_WorldOrigin")
local _fI=_fH and _fH:FindFirstChild("Locations")_fG=_fI and _fI:FindFirstChild(_fE)
if _fG then 
return _fG,getPosition(_fG)
end 
end 
local _fJ=window:CreateTab("Mirage and Race")_fJ:Section("Special Islands")_fJ:Toggle({Name="Island Notifier",Desc="Tells you when one appears",Default=true,Callback=function(_fK)config.seekAlert=_fK 
end})_fJ:Dropdown({Name="Auto Travel To",Desc="Flies there when it appears",Options=_fC,Multi=true,Default={},Callback=function(_fL)config.seek=_fL 
end})_fJ:Button({Name="Check Islands",Desc="Lists special islands in this server",Action="Check",Callback=function()
local _fM={}
for _fN,_fO in ipairs(_fC)
do 
if _fD(_fO)then _fM[#_fM+1]=_fO 
end 
end notify(#_fM>0 and table.concat(_fM,", ")or "None right now",5)
end})_fJ:Section("Race")_fJ:Toggle({Name="Look at Moon",Desc="Points the camera at the moon",Callback=function(_fP)config.moon=_fP 
end})_fJ:Toggle({Name="Auto Race V3",Desc="Uses your race ability when it's ready",Callback=function(_fQ)config.v3=_fQ 
end})_fJ:Toggle({Name="Auto Race V4 (Beta)",Desc="Presses Y to awaken when your meter is full",Callback=function(_fR)config.v4=_fR 
end})_fJ:Toggle({Name="Trial Fight (Beta)",Desc="Fights every enemy close to you",Callback=function(_fS)config.trial=_fS 
end})
local _fT=window:CreateTab("Fishing")
local _fU=window:CreateTab("Shop")
local 
function _fV(_fW,...)
local _fX=table.pack(...)_fU:Button({Name=_fW,Desc="Normal price and requirements apply",Action="Buy",Callback=function()
local _fY,_fZ=invokeRemote(table.unpack(_fX,1,_fX.n))notify(_fY and _fW..": request sent"or "Failed: "..tostring(_fZ))
end})
end _fU:Section("Abilities")_fV("Skyjump","BuyHaki","Geppo")_fV("Buso Haki","BuyHaki","Buso")_fV("Soru","BuyHaki","Soru")_fV("Observation Haki","KenTalk","Buy")_fU:Section("Fighting Styles")
for _ga,_gb in ipairs({{"Black Leg","BuyBlackLeg"},{"Electro","BuyElectro"},{"Fishman Karate","BuyFishmanKarate"},{"Superhuman","BuySuperhuman"},{"Death Step","BuyDeathStep"},{"Sharkman Karate","BuySharkmanKarate"},{"Electric Claw","BuyElectricClaw"},{"Dragon Talon","BuyDragonTalon"},{"Godhuman","BuyGodhuman"},{"Sanguine Art","BuySanguineArt"}})
do _fV(_gb[1],_gb[2])
end _fU:Section("Other")_fV("Random Fruit (Gacha)","Cousin","Buy")_fV("Random Bones Reward","Bones","Buy",1,1)_fV("Elite Hunter Quest","EliteHunter")
local 
function _gc(_gd,_ge,_gf,_gg,_gh)config[_ge]=false _gd:Toggle({Name=_gf,Desc=_gg,Callback=function(_gi)config[_ge]=_gi 
if _gh then _gh(_gi)
end 
end})
end 
local 
function _gj(_gk,_gl,_gm,_gn,_go)_gk:Button({Name=_gl,Desc=_gm,Action=_gn,Callback=function()
local _gp,_gq=_go()notify(_gp and(type(_gq)=="string"and _gq or _gl..": request sent")or "Failed: "..tostring(_gq),4)
end})
end 
local 
function _gr(_gs,...)
local _gt=ReplicatedStorage:FindFirstChild("Modules")_gt=_gt and _gt:FindFirstChild("Net")
local _gu=_gt and _gt:FindFirstChild(_gs)
if not _gu then 
return false,"not available here"end 
if _gu:IsA("RemoteFunction")then 
return pcall(_gu.InvokeServer,_gu,...)
end 
return pcall(_gu.FireServer,_gu,...)
end 
local 
function _gv(...)
local _gw=workspace:FindFirstChild("Map")
for _gx,_gy in ipairs({...})
do _gw=_gw and _gw:FindFirstChild(_gy)
end 
return _gw 
end 
local 
function _gz(_gA)
return LocalPlayer.Backpack:FindFirstChild(_gA)or(LocalPlayer.Character and LocalPlayer.Character:FindFirstChild(_gA))
end 
local _gB=window:CreateTab("Events")_gB:Section("Status")
local _gC=_gB:Status({Name="Server Events",Desc="Checking"})
local _gD=_gB:Status({Name="Bosses Here",Desc="Checking"})_gB:Section("Second Sea")_gc(_gB,"factory","Auto Factory","Breaks the factory core when the raid is on")_gB:Section("Third Sea")_gc(_gB,"pirateRaid","Auto Pirate Raid","Defends the Castle on the Sea")_gc(_gB,"reaper","Auto Soul Reaper","Fights it, and uses Hallow Essence to summon it")_gc(_gB,"cakeSummon","Auto Summon Cake Prince","Summons it when enough enemies are beaten")_gc(_gB,"dough","Auto Dough King","Fights the Dough King when it's here")_gc(_gB,"indra","Auto Rip Indra","Fights Rip Indra when it's here")_gc(_gB,"tyrant","Auto Tyrant of the Skies","Lights the eyes on Tiki Outpost and fights it")_gc(_gB,"boneRoll","Auto Random Bones","Trades bones at the Death King")_gc(_gB,"luck","Auto Try Luck","Tries your luck at the gravestone, stand near it")_gc(_gB,"pray","Auto Pray","Prays at the gravestone, stand near it")_gB:Section("Collect")_gc(_gB,"berries","Auto Berries","Flies to berry bushes and picks them")_gc(_gB,"stopItems","Stop on Rare Item","Stops chests when you get a Fist of Darkness or God's Chalice")
local _gE=window:CreateTab("Items")_gE:Section("Boss drops")
local _gF={["Saw Sword"]="The Saw",["Warden's Sword"]="Warden",["Marine Coat"]="Vice Admiral",["Pole (1st Form)"]="Lightning God",["Cool Shades"]="Cyborg",["Bisento V2"]="Greybeard",["Rengoku / Library Key"]="Awakened Ice Admiral",["Dragon Trident"]="Tide Keeper",["Longsword"]="Diamond",["Black Spikey Coat"]="Jeremy",["Darkbeard's Coat"]="Darkbeard",["Midnight Blade Ectoplasm"]="Cursed Captain",["Swan Glasses"]="Don Swan",["Buddy Sword"]="Cake Queen",["Canvander"]="Beautiful Pirate",["Twin Hooks"]="Captain Elephant",["Venom Bow"]="Hydra Leader",["Lei"]="Kilo Admiral",["Hallow Scythe"]="Soul Reaper",["Pilot Helmet"]="Stone",}
local _gG={}
for _gH in pairs(_gF)
do _gG[#_gG+1]=_gH 
end table.sort(_gG)config.itemName=_gG[1]serverList=function()return{_gF[config.itemName]}
end _gc(_gE,"item","Auto Item","Fights the boss that drops it, again and again")_gE:Dropdown({Name="Item",Desc="You have to be in the right sea",Options=_gG,Default=config.itemName,Callback=function(_gI)config.itemName=_gI 
end})_gE:Section("Quests")_gc(_gE,"sea2","Auto Second Sea Quest","Level 700, First Sea: detective, ice door, Ice Admiral")_gc(_gE,"bartilo","Auto Bartilo Quest","Level 850, Second Sea")_gc(_gE,"yama","Auto Yama","Hunts elites 
until 30, then pulls the sword")_gc(_gE,"raceV2","Auto Race V2","Finds the three flowers 
for the Alchemist")_gE:Section("Fighting styles")_gc(_gE,"styles","Auto Buy Style","Keeps asking 
for the picked style 
until you have it")
local _gJ={["Black Leg"]="BuyBlackLeg",Electro="BuyElectro",["Fishman Karate"]="BuyFishmanKarate",Superhuman="BuySuperhuman",["Death Step"]="BuyDeathStep",["Sharkman Karate"]="BuySharkmanKarate",["Electric Claw"]="BuyElectricClaw",["Dragon Talon"]="BuyDragonTalon",Godhuman="BuyGodhuman",["Sanguine Art"]="BuySanguineArt"}
local _gK={}
for _gL in pairs(_gJ)
do _gK[#_gK+1]=_gL 
end table.sort(_gK)config.styleName=_gK[1]_gE:Dropdown({Name="Style",Desc="Materials, mastery and price still apply",Options=_gK,Default=config.styleName,Callback=function(_gM)config.styleName=_gM 
end})_gE:Section("Swords and colors")_gc(_gE,"legendary","Auto Legendary Sword","Buys from the Legendary Sword Dealer when it's here")_gc(_gE,"hakiColor","Auto Haki Color","Buys from the Master of Auras when it's here")_gj(_gE,"True Triple Katana","Needs all three legendary swords","Get",function()
return invokeRemote("MysteriousMan","2")
end)_gE:Section("Stats")_gj(_gE,"Training Dummy","Starts the dummy at the arena","Start",function()
return invokeRemote("ArenaTrainer")
end)_gj(_gE,"Observation V2 Talk","Starts the quest, then buys it when done","Talk",function()invokeRemote("KenTalk2","Start")
return invokeRemote("KenTalk2","Buy")
end)
local _gN=window:CreateTab("Volcano")_gN:Section("Prehistoric Island")_gc(_gN,"volcano","Auto Volcano Event","Starts the event, fights golems and goes to glowing rocks")_gc(_gN,"bones","Auto Dino Bones","Collects dinosaur bones")_gc(_gN,"eggs","Auto Dragon Eggs","Collects dragon eggs")_gj(_gN,"Craft Volcanic Magnet","Needs the materials","Craft",function()
return _gr("RF/Craft","PossibleHardcode","Volcanic Magnet")
end)_gN:Section("Hydra Island")_gc(_gN,"hunter","Auto Dragon Hunter","Takes the hunter quest and fights its enemies")_gj(_gN,"Dojo Quest","Asks the Dojo Trainer 
for the next belt","Ask",function()
return _gr("RF/InteractDragonQuest",{NPC="Dojo Trainer",Command="RequestQuest"})
end)_gj(_gN,"Upgrade Dragon Talon","Talk to Uzoth, stand near them","Upgrade",function()
return _gr("RF/InteractDragonQuest",{NPC="Uzoth",Command="Upgrade"})
end)_gN:Section("Crafting")
for _gO,_gP in ipairs({{"Dragonheart","Dragonheart"},{"Dragonstorm","Dragonstorm"},{"Dino Hood","DinoHood"},{"T-Rex Skull","TRexSkull"}})
do _gj(_gN,"Craft ".._gP[1],"Needs the materials","Craft",function()
return invokeRemote("CraftItem","Craft",_gP[2])
end)
end _fm:Section("Automatic")_gc(_fm,"raidBuy","Auto Buy Chip","Buys the chip when you don't have one")_gc(_fm,"raidStart","Auto Start Raid","Presses the raid button when you have a chip")_gc(_fm,"awaken","Auto Awaken","Awakens your fruit after a raid")_gc(_fm,"dungeon","Auto Dungeon Fight","Fights every enemy in the dungeon")_fm:Section("Law raid")_gc(_fm,"lawChip","Auto Law Microchip","Buys it with fragments when you don't have one")_gc(_fm,"lawStart","Auto Start Law","Presses the Law button when you have the chip")_gc(_fm,"law","Auto Fight Law","Fights Order")_fs:Section("Kitsune Island")_gc(_fs,"ember","Auto Azure Ember","Collects embers on Kitsune Island")_gc(_fs,"emberTrade","Auto Trade Embers","Prays at the shrine")_gj(_fs,"Touch Shrine","Starts the Kitsune event","Touch",function()
return _gr("RE/TouchKitsuneStatue")
end)_fs:Section("Frozen Dimension")_gj(_fs,"Ask About Leviathan","Talks to the spy","Ask",function()
return invokeRemote("InfoLeviathan","1")
end)_gj(_fs,"Buy Leviathan Info","Pays the spy","Buy",function()
return invokeRemote("InfoLeviathan","2")
end)_gj(_fs,"Open Leviathan Gate","Opens the gate","Open",function()
return invokeRemote("OpenLeviathanGate")
end)_gc(_fs,"leviathan","Auto Leviathan","Attacks the Leviathan")_fs:Section("Crafting")
for _gQ,_gR in ipairs({{"Shark Tooth Necklace","SharkTooth"},{"Terror Jaw","TerrorJaw"},{"Shark Anchor","SharkAnchor"},{"Leviathan Crown","LeviathanCrown"},{"Leviathan Shield","LeviathanShield"},{"Beast Hunter Boat","LeviathanBoat"},{"Legendary Scroll","LegendaryScroll"},{"Mythical Scroll","MythicalScroll"}})
do _gj(_fs,"Craft ".._gR[1],"Needs the materials","Craft",function()
return invokeRemote("CraftItem","Craft",_gR[2])
end)
end _fJ:Section("Mirage")_gc(_fJ,"gear","Auto Gear","Flies to the blue gear on Mirage Island")_gc(_fJ,"moonV3","Moon + Race V3","Looks at the moon and uses your ability",function(_gS)config.moon=_gS;
config.v3=_gS 
end)_fJ:Section("Race V4")_gj(_fJ,"Temple of Time","Needs the quest progress","Go",function()
return invokeRemote("RaceV4Progress","Teleport")
end)_gj(_fJ,"Race V4 Progress","Checks and begins the next step","Check",function()invokeRemote("RaceV4Progress","Begin")
return invokeRemote("RaceV4Progress","Check")
end)_gj(_fJ,"Buy Gear","Buys the next V4 upgrade","Buy",function()
return invokeRemote("UpgradeRace","Buy")
end)_gc(_fJ,"lever","Auto Pull Lever","Uses the prompts in the Temple of Time")
local _gT={Mink=Vector3.new(29020,14890,-379),Fishman=Vector3.new(28224,14890,-210),Cyborg=Vector3.new(28492,14895,-422),Skypiea=Vector3.new(28967,14918,234),Ghoul=Vector3.new(28672,14890,454),Human=Vector3.new(29237,14890,-207)}_gc(_fJ,"door","Go to Race Door","Flies to your race's door inside the temple")_fT:Section("Automatic fishing")config.rod,config.bait="Fishing Rod","Basic Bait"_gc(_fT,"fish","Auto Fishing","Casts and catches 
for you, face the water")_fT:Dropdown({Name="Rod",Desc="Which rod to use",Options={"Fishing Rod","Gold Rod","Shark Rod","Shell Rod","Treasure Rod"},Default=config.rod,Callback=function(_gU)config.rod=_gU 
end})_fT:Dropdown({Name="Bait",Desc="Which bait to craft",Options={"Basic Bait","Kelp Bait","Good Bait","Abyssal Bait","Frozen Bait","Epic Bait","Carnivore Bait"},Default=config.bait,Callback=function(_gV)config.bait=_gV 
end})_gc(_fT,"baitBuy","Auto Craft Bait","Crafts the picked bait")_gc(_fT,"fishQuest","Auto Fishing Quest","Takes and finishes Angler quests")_gc(_fT,"fishSell","Auto Sell Fish","Sells your fish")_eZ:Section("Dealer")_gc(_eZ,"dropFruit","Auto Drop Fruits","Drops fruits you are carrying")config.dealerFruit="None"local _gW={"None"}
local _gY=_eZ:Dropdown({Name="Dealer Fruit",Desc="Press Check Stock first",Options=_gW,Default="None",Callback=function(_gX)config.dealerFruit=_gX 
end})_eZ:Button({Name="Check Stock",Desc="Lists what the fruit dealer has now",Action="Check",Callback=function()
local _gZ,_ha=invokeRemote("GetFruits")_gW={"None"}
for _hb,_hc in ipairs(_gZ and type(_ha)=="table"and _ha or{})
do 
if _hc.OnSale then _gW[#_gW+1]=_hc.Name 
end 
end _gY.SetOptions(_gW)notify(#_gW>1 and table.concat(_gW,", ",2)or "Could not read the stock",5)
end})_eZ:Button({Name="Buy Dealer Fruit",Desc="Costs beli",Action="Buy",Callback=function()
if config.dealerFruit=="None"then 
return notify("Pick a fruit first")
end window:Popup({Title="Buy Fruit",Text="Buy "..config.dealerFruit.." with beli?",Confirm="Buy",Callback=function()
local _hd=invokeRemote("PurchaseRawFruit",config.dealerFruit)notify(_hd and "Request sent"or "Failed")
end})
end})_fU:Section("Weapons and accessories")
for _he,_hf in ipairs({"Cutlass","Katana","Iron Mace","Duel Katana","Triple Katana","Pipe","Dual-Headed Blade","Bisento","Soul Cane","Slingshot","Musket","Dual Flintlock","Flintlock","Refined Flintlock","Cannon","Tomoe Ring","Black Cape","Swordsman Hat"})
do _fV(_hf,"BuyItem",_hf)
end _fV("Dragon Claw","BlackbeardReward","DragonClaw","2")_fV("Midnight Blade","Ectoplasm","Buy",3)_fU:Section("Fragments")
for _hg,_hh in ipairs({{"Stat Refund","Refund"},{"Race Reroll","Reroll"}})
do _fU:Button({Name=_hh[1],Desc="Costs fragments",Action="Buy",Callback=function()window:Popup({Title=_hh[1],Text="This spends fragments. Continue?",Confirm="Buy",Callback=function()notify(invokeRemote("BlackbeardReward",_hh[2],"2")and "Request sent"or "Failed")
end})
end})
end 
local _hi=window:CreateTab("PvP")_hi:Section("Aim")_gc(_hi,"aimCam","Camera Aim","Turns your camera to the closest player")_gc(_hi,"teamSkip","Ignore My Team","Skips players on your team")_hi:Section("Player hunter")_gc(_hi,"hunter2","Auto Player Quest","Asks 
for a player hunter quest")_gc(_hi,"pvpOn","Auto Enable PvP","Turns PvP on when it's off")_gc(_hi,"allies","Auto Accept Allies","Accepts everyone as an ally")
local _hj=window:CreateTab("Teleport")
local _hk,_hl,_hm 
local 
function _hn()_hl={}
local _ho={}
local _hp=workspace:FindFirstChild("_WorldOrigin")
local _hq=_hp and _hp:FindFirstChild("Locations")
for _hr,_hs in ipairs(_hq and _hq:GetChildren()or{})
do 
local _ht=getPosition(_hs)
if _ht and not _hl[_hs.Name]then _hl[_hs.Name]=_ht _ho[#_ho+1]=_hs.Name 
end 
end table.sort(_ho)
return _ho 
end _hj:Section("Islands")
local _hu=_hn()_hm=_hu[1]
local _hw=_hj:Dropdown({Name="Island",Desc="Islands in this sea",Options=_hu,Default=_hm or"",Callback=function(_hv)_hm=_hv 
end})_hj:Button({Name="Travel",Desc="Flies to the island",Action="Go",Callback=function()
local _hx=_hm and _hl[_hm]
if _hx then _hk=_hx+Vector3.new(0,60,0)
else notify("Pick an island first")
end 
end})_hj:Button({Name="Stop Traveling",Action="Stop",Desc="Cancels the trip",Callback=function()_hk=nil 
end})_hj:Button({Name="Refresh Islands",Desc="Updates the island list",Action="Refresh",Callback=function()_hw.SetOptions(_hn())
end})_hj:Section("People")
local _hy,_hz 
local 
function _hA()
local _hB,_hC={},{}
for _hD,_hE in ipairs({workspace:FindFirstChild("NPCs")or false,ReplicatedStorage:FindFirstChild("NPCs")or false})
do 
for _hF,_hG in ipairs(_hE and _hE:GetChildren()or{})
do 
local _hH=getPosition(_hG)
if _hH and not _hB[_hG.Name]then _hB[_hG.Name]=_hH _hC[#_hC+1]=_hG.Name 
end 
end 
end table.sort(_hC)
return _hC,_hB 
end 
local _hI,_hJ=_hA()
local _hL=_hj:Dropdown({Name="NPC",Desc="NPCs in this sea",Options=_hI,Default="",Callback=function(_hK)_hy=_hK 
end})_hj:Button({Name="Travel to NPC",Desc="Flies to the picked NPC",Action="Go",Callback=function()
if _hy and _hJ[_hy]then _hk=_hJ[_hy]+Vector3.new(0,4,0)
else notify("Pick an NPC first")
end 
end})
local 
function _hM()
local _hN={}
for _hO,_hP in ipairs(Players:GetPlayers())
do 
if _hP~=LocalPlayer then _hN[#_hN+1]=_hP.Name 
end 
end table.sort(_hN)
return _hN 
end 
local _hR=_hj:Dropdown({Name="Player",Desc="Players in this server",Options=_hM(),Default="",Callback=function(_hQ)_hz=_hQ 
end})_hj:Button({Name="Travel to Player",Desc="Flies to where they are now",Action="Go",Callback=function()
local _hS=_hz and Players:FindFirstChild(_hz)
local _hT=_hS and _hS.Character and _hS.Character:FindFirstChild("HumanoidRootPart")
if _hT then _hk=_hT.Position+Vector3.new(0,6,0)
else notify("That player isn't available")
end 
end})_hj:Toggle({Name="Spectate Player",Desc="Watches the picked player",Callback=function(_hU)
local _hV=_hU and _hz and Players:FindFirstChild(_hz)
local _hW=_hV and _hV.Character and _hV.Character:FindFirstChildOfClass("Humanoid")
local _hX,_hY=getCharacter()workspace.CurrentCamera.CameraSubject=_hW or _hY 
if _hU and not _hW then notify("Pick a player first")
end 
end})_hj:Button({Name="Refresh Lists",Desc="Updates NPCs and players",Action="Refresh",Callback=function()_hI,_hJ=_hA()_hL.SetOptions(_hI)_hR.SetOptions(_hM())
end})_hj:Button({Name="Set Spawn Point",Desc="Saves your spawn at this island",Action="Set",Callback=function()notify(invokeRemote("SetSpawnPoint")and "Spawn request sent"or "Could not set spawn")
end})_hj:Section("Seas")_gj(_hj,"Submerged Island","Third Sea, stand near the submarine worker at Tiki Outpost","Go",function()
return _gr("RF/SubmarineWorkerSpeak","TravelToSubmergedIsland")
end)
for _hZ,_ia in ipairs({{"First Sea","TravelMain"},{"Second Sea","TravelDressrosa"},{"Third Sea","TravelZou"}})
do _hj:Button({Name=_ia[1],Desc="Needs the sea unlocked",Action="Go",Callback=function()
local _ib,_ic=invokeRemote(_ia[2])
if not _ib then notify("Failed: "..tostring(_ic))
end 
end})
end 
local _id=window:CreateTab("Player")
local _ie stopFly=function()
local _if,_ig=getCharacter()
if _ig and _ie then _ig.WalkSpeed=_ie 
end _ie=nil 
end _id:Section("Movement")_id:Toggle({Name="Walk Speed",Desc="Uses the slider below",Callback=function(_ih)config.walk=_ih 
local _ii,_ij=getCharacter()
if _ih then _ie=_ie or(_ij and _ij.WalkSpeed)
else stopFly()
end 
end})_id:Slider({Name="Speed",Desc="Walk speed",Min=16,Max=150,Default=40,Callback=function(_ik)config.walkSpeed=_ik 
end})_id:Toggle({Name="Infinite Jump",Desc="Jump in mid-air",Callback=function(_il)config.jump=_il 
end})_id:Toggle({Name="Fly",Desc="WASD to move, Space up, Ctrl down",Callback=function(_im)config.fly=_im 
end})_id:Slider({Name="Fly Speed",Desc="How fast you fly",Min=20,Max=300,Default=80,Callback=function(_in)config.flySpeed=_in 
end})_id:Toggle({Name="Noclip",Desc="Walk through walls",Callback=function(_io)config.noclip=_io 
end})_id:Toggle({Name="Walk on Water",Desc="Stand on the sea",Callback=function(_ip)config.water=_ip 
end})_id:Section("Session")_id:Toggle({Name="Anti-AFK",Desc="Stops the 20 min idle kick",Default=true,Callback=function(_iq)config.antiAfk=_iq 
end})
for _ir,_is in ipairs({"Pirates","Marines"})
do _id:Button({Name="Join ".._is,Desc="Switches your team",Action="Join",Callback=function()invokeRemote("SetTeam",_is)
end})
end 
local _it=window:CreateTab("Visuals")_it:Section("ESP")
for _iu,_iv in ipairs({{"Player ESP","espPlayers"},{"Fruit ESP","espFruits"},{"Chest ESP","espChests"},{"Enemy ESP","espEnemies"},{"Island ESP","espIslands"}})
do _it:Toggle({Name=_iv[1],Desc="Shows names and distance",Callback=function(_iw)config[_iv[2]]=_iw 
end})
end 
local _ix=game:GetService("Lighting")
local _iy 
local 
function _iz(_iA)
if _iA and not _iy then _iy={_ix.Brightness,_ix.ClockTime,_ix.FogEnd,_ix.GlobalShadows}_ix.Brightness,_ix.ClockTime,_ix.FogEnd,_ix.GlobalShadows=2,14,1e6,false 
elseif not _iA and _iy then _ix.Brightness,_ix.ClockTime,_ix.FogEnd,_ix.GlobalShadows=_iy[1],_iy[2],_iy[3],_iy[4]_iy=nil 
end 
end _it:Section("World")_it:Toggle({Name="Full Bright",Desc="Lights up the map and clears fog",Callback=_iz})
local _iB=window:CreateTab("Server")
local _iC=game:GetService("TeleportService")_iB:Section("Server")_iB:Button({Name="Rejoin",Desc="Joins this server again",Action="Rejoin",Callback=function()pcall(_iC.TeleportToPlaceInstance,_iC,game.PlaceId,game.JobId,LocalPlayer)
end})
local _iD=false 
local 
function _iE()
if _iD then 
return 
end _iD=true 
local _iK,_iL=pcall(function()
local _iF="https://games.roblox.com/v1/games/"..game.PlaceId.."/servers/Public?sortOrder=Asc&limit=100"local _iG=game:GetService("HttpService"):JSONDecode(game:HttpGet(_iF)).data 
local _iH={}
for _iI,_iJ in ipairs(_iG or{})
do 
if _iJ.id~=game.JobId and _iJ.playing and _iJ.playing<_iJ.maxPlayers-1 then _iH[#_iH+1]=_iJ.id 
end 
end if#_iH==0 then error("no open servers found",0)
end _iC:TeleportToPlaceInstance(game.PlaceId,_iH[math.random(#_iH)],LocalPlayer)
end)
if not _iK then notify("Hop failed: "..tostring(_iL),4)
end task.delay(15,function()_iD=false 
end)
end _iB:Button({Name="Server Hop",Desc="Joins a different public server",Action="Hop",Callback=_iE})
local 
function _iM(_iN,_iO)task.spawn(function()
while running 
do 
local _iP,_iQ=pcall(_iO)
if not _iP and _dx~=tostring(_iQ)then _dx=tostring(_iQ)warn("[VyreBlox] ".._dx)
end task.wait(_iN)
end 
end)
end 
local _iR,_iS 
local 
function _iT(_iU)
if _iU~=_iS then _iS=_iU _ek.SetDesc(_iU)
end 
end 
local 
function _iV(_iW,_iX,_iY)_iT("Collecting ".._iY)
local _iZ=getPosition(_iW)
if _iZ and getDistance(_iZ,_iX)<2 then _dQ[_iW]=os.clock()+8
end 
end 
local _ja,_jb,_jc,_jd 
local _je=false 
local 
function _jf()
return config.dungeon or config.pirateRaid or bossHop()~=nil or config.sea or config.trial or config.material or config.elite or config.cake or config.farm or config.level or config.boss or config.raid 
end _iM(0.25,function()_jb=config.fruit and _dR(_dI())or nil _jc=config.chests and not _jb and _dR(_dM())or nil 
if _jf()then 
local _jg=_ja and _ja.Parent and flyToPosition(_ja)and _cV(_ja)
if _cS then _ja,_jd=nil,_cS 
else 
if not _jg then _ja=_db()
end _jd=not _ja and _dj()or nil 
end 
else _ja,_jd=nil,nil 
end 
local _jh,_ji=getCharacter()
local _jj=_ji and _ji.Health/_ji.MaxHealth*100or100
if not config.safe or _jj>math.min(config.safeHealth+30,95)then _je=false 
elseif _jj<config.safeHealth then _je=true 
end 
end)
local _jk,_jl=0,nil _iM(0.3,function()_cS=nil 
if not _cU()then 
return 
end 
local _jm,_jn=levelResult(),getCharacter()
if not _jm or not _jn then 
return 
end 
local _jo,_jp=_cC()
if _jo then _jl=nil 
if _jp~=""and not _jp:lower():find(_jm[2]:lower(),1,true)and os.clock()-_jk>3 then _jk=os.clock()invokeRemote("AbandonQuest")
end 
return 
end 
if os.clock()<_cT then 
return 
end 
local _jq=_cN()
if _jq and(_jq-_jn.Position).Magnitude>8 then _cS=_jq+Vector3.new(0,3,0)
end 
if not _jq or(_jq-_jn.Position).Magnitude<=12 then _cS=_jq and _jq+Vector3.new(0,3,0)_jl=_jl or os.clock()
if os.clock()-_jk>1 then _jk=os.clock()invokeRemote("StartQuest",_jm[3],_jm[4])
end 
if os.clock()-_jl>8 then _jl=nil _cT=os.clock()+45
end 
end 
end)addConnection(RunService.Heartbeat,function(_jr)
local _js,_jt=getCharacter()_iR=nil 
if _jt and _jt.Sit and(_je or _hk or _ja or _jb or _jc or statPoint or autoStats)then _jt.Sit=false 
end 
if not _js then 
return 
end 
if _je then _iT("Recovering health")getDistance(Vector3.new(_js.Position.X,math.max(_js.Position.Y,600),_js.Position.Z),_jr)
elseif _hk then _iT("Traveling")
if getDistance(_hk,_jr)<3 then _hk=nil notify("Arrived")
end 
elseif _jb and _jb.Parent then _iV(_jb,_jr,"a fruit")
elseif statPoint and statPoint.Parent then _iV(statPoint,_jr,"an item")
elseif _jc and _jc.Parent then _iV(_jc,_jr,"a chest")
elseif _ja then 
local _ju=flyToPosition(_ja)
if _ju then _iT("Farming ".._ja.Name)
local _jv=getDistance(_ju.Position+Vector3.new(0,config.height,0),_jr)
if _jv<5 then _iR=_ja 
end 
end 
elseif autoStats then _iT("Doing a quest step")getDistance(autoStats,_jr)
elseif _jd then _iT(_cS and "Getting a quest"or "Going to the spawn")getDistance(_jd,_jr)
elseif config.fly then _iT("Flying")
local _jw=workspace.CurrentCamera.CFrame 
local _jx=Vector3.zero 
if not UserInputService:GetFocusedTextBox()then 
local 
function _jy(_jz)
return UserInputService:IsKeyDown(_jz)and 1or0
end _jx=_jw.LookVector*(_jy(Enum.KeyCode.W)-_jy(Enum.KeyCode.S))+_jw.RightVector*(_jy(Enum.KeyCode.D)-_jy(Enum.KeyCode.A))+Vector3.yAxis*(_jy(Enum.KeyCode.Space)-_jy(Enum.KeyCode.LeftControl))
end _js.AssemblyLinearVelocity=_jx.Magnitude>0 and _jx.Unit*config.flySpeed or Vector3.zero 
else _iT(_jf()and "Looking 
for enemies"or "Off")
end 
end)addConnection(RunService.Stepped,function()
local _jA,_jB,_jC=getCharacter()
if not _jB then 
return 
end 
if config.noclip or config.fly or _je or _hk or _jb or _jc or statPoint or autoStats or _ja or _jd then 
for _jD,_jE in ipairs(_jC:GetDescendants())
do 
if _jE:IsA("BasePart")and _jE.CanCollide then _jE.CanCollide=false 
end 
end 
end 
if config.walk then _jB.WalkSpeed=config.walkSpeed 
end 
end)
local 
function _jF(_jG)
local _jH=ReplicatedStorage:FindFirstChild("Modules")_jH=_jH and _jH:FindFirstChild("Net")
return _jH and _jH:FindFirstChild(_jG)
end 
local 
function _jI(_jJ)
local _jK,_jL={},nil 
for _jM,_jN in ipairs(enemy())
do 
local _jO=flyToPosition(_jN)
if _jO and(_jO.Position-_jJ.Position).Magnitude<=60 and not _jN:GetAttribute("IsBoat")then 
local _jP=_jN:FindFirstChild("Head")or _jO _jK[#_jK+1]={_jN,_jP}
if _jN==_iR then _jL=_jP 
end 
end 
end 
return _jK,_jL or(_jK[1]and _jK[1][2])
end 
local 
function _jQ(_jR)
local _jS,_jT=_jF("RE/RegisterAttack"),_jF("RE/RegisterHit")
if not _jS or not _jT then 
return 
end 
local _jU,_jV=_jI(_jR)
if not _jV then 
return 
end _jS:FireServer(0)_jT:FireServer(_jV,_jU)
end 
local 
function _jW(_jX)
if not config.bring or not _iR or not _iR.Parent then 
return 
end 
local _jY=flyToPosition(_iR)
if not _jY then 
return 
end 
for _jZ,_ka in ipairs(enemy())
do 
local _kb=_ka~=_iR and _ka.Name==_iR.Name and flyToPosition(_ka)
if _kb and(_kb.Position-_jY.Position).Magnitude<300 and(not isnetworkowner or isnetworkowner(_kb))then _kb.CFrame=_jY.CFrame _kb.CanCollide=false 
end 
end 
end _iM(0.1,function()
local _kc=getCharacter()
if not _iR or not _kc then 
return 
end 
local _kd=_dy()
if not _kd then 
if os.clock()>(_dQ.weapon or 0)then _dQ.weapon=os.clock()+15_x("You have no "..config.weapon.." to attack with. Pick another weapon in Farm.",5)
end 
return 
end _jW(_kc)
if config.hits then _jQ(_kc)
end _kd:Activate()
if not config.hits then VirtualUser:CaptureController()VirtualUser:ClickButton1(Vector2.new(900,500))
end 
end)_iM(1,function()
if not config.stats or not next(config.statList)then 
return 
end 
local _ke=LocalPlayer:FindFirstChild("Data")
local _kf=_ke and _ke:FindFirstChild("Points")
for _kg in pairs(config.statList)
do 
if _kf and _kf.Value>0 then invokeRemote("AddPoint",_kg,math.min(config.statAmount,_kf.Value))
end 
end 
end)_iM(3,function()
if config.store then 
local _kh=_dZ()
if _kh>0 then notify("Stored ".._kh.." fruits")
end 
end 
end)_dw=function()
local _ki=_iR and _iR:FindFirstChildOfClass("Humanoid")
return _ki~=nil and _ki.Health/math.max(_ki.MaxHealth,1)*100<=config.finishAt 
end _iM(0.35,function()
if not _iR or UserInputService:GetFocusedTextBox()then 
return 
end 
local _kj=_iR.Parent and _iR.Parent.Name=="SeaBeasts"local _kk=config.finisher and _dw()
if not(config.skillSpam or _kj or _kk)then 
return 
end 
local _kl=game:GetService("VirtualInputManager")
for _km in pairs((_kj or _kk or not next(config.skills))and{Z=true,X=true,C=true,V=true}or config.skills)
do _kl:SendKeyEvent(true,Enum.KeyCode[_km],false,game)task.wait(0.05)_kl:SendKeyEvent(false,Enum.KeyCode[_km],false,game)
end 
end)_iM(2,function()
local _kn,_ko,_kp=getCharacter()
if config.buso and _kp and not _kp:FindFirstChild("HasBuso")then invokeRemote("Buso")
end 
end)_iM(60,function()
if config.randomFruit then invokeRemote("Cousin","Buy")
end 
end)
local _kq=Instance.new("Part")_kq.Size,_kq.Anchored,_kq.Transparency,_kq.CanCollide=Vector3.new(14,1,14),true,1,false _kq.Parent=workspace addConnection(RunService.Heartbeat,function()
local _kr=getCharacter()
local _ks=workspace:FindFirstChild("Map")
local _kt=_ks and _ks:FindFirstChild("WaterBase-Plane")
local _ku=config.water and _kr~=nil and _kt~=nil 
if _ku then 
local _kv=_kt.Position.Y+_kt.Size.Y/2_ku=_kr.Position.Y>_kv-2_kq.CFrame=CFrame.new(_kr.Position.X,_kv,_kr.Position.Z)
end _kq.CanCollide=_ku 
end)stopNoclip=function()_iz(false)_kq:Destroy()
local _kw,_kx=getCharacter()
if _kx then workspace.CurrentCamera.CameraSubject=_kx 
end 
end _iM(5,function()
if config.elite and not _ja then invokeRemote("EliteHunter")
end 
end)
local _ky=0_iM(1,function()
if config.boss and config.bossHop and not _ja then _ky=_ky+1
if _ky>=25 then _ky=0_x("Boss not here, hopping")_iE()
end 
else _ky=0
end 
end)
local _kz={}_iM(3,function()
for _kA,_kB in ipairs(_fC)
do 
local _kC,_kD=_fD(_kB)
if _kC and not _kz[_kB]then 
if config.seekAlert then notify(_kB.." has appeared!",8)
end 
if config.seek[_kB]and _kD then _hk=_kD+Vector3.new(0,120,0)
end 
end _kz[_kB]=_kC~=nil 
end 
end)addConnection(RunService.RenderStepped,function()
if config.moon then 
local _kE=workspace.CurrentCamera _kE.CFrame=CFrame.lookAt(_kE.CFrame.Position,_kE.CFrame.Position+_ix:GetMoonDirection())
end 
end)
local 
function _kF(_kG)
local _kH=game:GetService("VirtualInputManager")_kH:SendKeyEvent(true,_kG,false,game)task.wait(0.05)_kH:SendKeyEvent(false,_kG,false,game)
end _iM(2,function()
local _kI,_kJ,_kK=getCharacter()
if not _kK then 
return 
end 
if config.v3 then 
local _kL=ReplicatedStorage:FindFirstChild("Remotes")
local _kM=_kL and _kL:FindFirstChild("CommE")
if _kM then _kM:FireServer("ActivateAbility")
end 
end 
if config.v4 and not UserInputService:GetFocusedTextBox()then 
local _kN=_kK:FindFirstChild("RaceEnergy")
local _kO=_kK:FindFirstChild("RaceTransformed")
if _kN and _kN.Value>=1 and not(_kO and _kO.Value)then _kF(Enum.KeyCode.Y)
end 
end 
end)addConnection(RunService.Heartbeat,function()
local _kP,_kQ=getCharacter()
local _kR=_kQ and _kQ.SeatPart 
if config.sail and _kR and _kR:IsA("VehicleSeat")then 
local _kS=_kR.CFrame.LookVector*Vector3.new(1,0,1)
if _kS.Magnitude>0 then 
local _kT=_kS.Unit*config.sailSpeed _kR.AssemblyLinearVelocity=Vector3.new(_kT.X,_kR.AssemblyLinearVelocity.Y,_kT.Z)
end 
end 
end)
local _kU=setmetatable({},{__mode="k"})_iM(2,function()
for _kV,_kW in ipairs(_dI())
do 
if not _kU[_kW]then _kU[_kW]=true 
if config.fruitAlert then notify(_kW.Name.." is on the ground",6)
end 
end 
end 
end)addConnection(UserInputService.JumpRequest,function()
local _kX,_kY=getCharacter()
if config.jump and _kY then _kY:ChangeState(Enum.HumanoidStateType.Jumping)
end 
end)addConnection(LocalPlayer.Idled,function()
if config.antiAfk then VirtualUser:CaptureController()VirtualUser:ClickButton2(Vector2.zero)
end 
end)
local _kZ={}
local 
function _la(_lb,_lc)
local _ld=_kZ[_lb]
if not _ld then 
local _le=_lb:IsA("BasePart")and _lb or _lb:FindFirstChild("HumanoidRootPart")or _lb:FindFirstChildWhichIsA("BasePart",true)
if not _le then 
return nil 
end 
local _lf=Instance.new("BillboardGui")_lf.Adornee,_lf.AlwaysOnTop,_lf.Size=_le,true,UDim2.fromOffset(180,34)_lf.StudsOffset=Vector3.new(0,3,0)
local _lg=Instance.new("TextLabel")_lg.Size,_lg.BackgroundTransparency=UDim2.fromScale(1,1),1_lg.Font,_lg.TextSize,_lg.TextColor3,_lg.TextStrokeTransparency=Enum.Font.BuilderSansBold,14,_lc,0.4 _lg.Parent=_lf _lf.Parent=espFolder _ld={board=_lf,text=_lg,adornee=_le}_kZ[_lb]=_ld 
end 
return _ld 
end _iM(0.3,function()
local _lh=getCharacter()
local _li={}
local 
function _lj(_lk,_ll,_lm)
local _ln=_la(_lk,_lm)
if _ln then _li[_lk]=true 
local _lo=_lh and math.floor((_ln.adornee.Position-_lh.Position).Magnitude)or 0_ln.text.Text=_ll.." [".._lo.."]"end 
end 
if config.espPlayers then 
for _lp,_lq in ipairs(Players:GetPlayers())
do 
if _lq~=LocalPlayer and _lq.Character then _lj(_lq.Character,_lq.DisplayName,Color3.fromRGB(255,130,108))
end 
end 
end 
if config.espFruits then 
for _lr,_ls in ipairs(_dI())
do _lj(_ls,_ls.Name,Color3.fromRGB(122,226,160))
end 
end 
if config.espChests then 
for _lt,_lu in ipairs(_dM())
do _lj(_lu,"Chest",Color3.fromRGB(255,209,138))
end 
end 
if config.espEnemies then 
local _lv=workspace:FindFirstChild("Enemies")
for _lw,_lx in ipairs(_lv and _lv:GetChildren()or{})
do 
if flyToPosition(_lx)then _lj(_lx,_lx.Name,Color3.fromRGB(70,216,214))
end 
end 
end 
if config.espIslands then 
local _ly=workspace:FindFirstChild("_WorldOrigin")
local _lz=_ly and _ly:FindFirstChild("Locations")
for _lA,_lB in ipairs(_lz and _lz:GetChildren()or{})
do _lj(_lB,_lB.Name,Color3.fromRGB(234,249,251))
end 
end 
for _lC,_lD in pairs(_kZ)
do 
if not _li[_lC]or not _lD.adornee.Parent then _lD.board:Destroy()_kZ[_lC]=nil 
end 
end 
end)
local 
function _lE(_lF)
local _lG=workspace:FindFirstChild("_WorldOrigin")
local _lH=_lG and _lG:FindFirstChild("Locations")
return _lH and _lH:FindFirstChild(_lF)
end 
local 
function _lI(_lJ)
local _lK=_lJ and(_lJ:IsA("ProximityPrompt")and _lJ or _lJ:FindFirstChildWhichIsA("ProximityPrompt",true))
if _lK and fireproximityprompt then pcall(fireproximityprompt,_lK)
end 
end 
local 
function _lL(_lM)
local _lN=_lM and _lM:FindFirstChildWhichIsA("ClickDetector",true)
if _lN and fireclickdetector then pcall(fireclickdetector,_lN)
end 
end 
local 
function _lO(_lP)
local _lQ=getCharacter()
return _lQ and(_lP-_lQ.Position).Magnitude or math.huge 
end 
local 
function _lR(_lS)
for _lT,_lU in ipairs(enemy())
do 
if chestList(_lU.Name)==_lS and flyToPosition(_lU)then 
return _lU 
end 
end 
end 
local 
function _lV()
local _lW={}
local 
function _lX(_lY)
if _lY and getPosition(_lY)then _lW[#_lW+1]=_lY 
end 
end 
if config.bones then 
for _lZ,_ma in ipairs(workspace:GetChildren())
do 
if _ma.Name=="DinoBone"then _lX(_ma)
end 
end 
end 
if config.ember then 
for _mb,_mc in ipairs(workspace:GetChildren())
do 
if _mc.Name=="EmberTemplate"or _mc.Name=="AttachedAzureEmber"then _lX(_mc)
end 
end 
end 
if config.eggs then 
local _md=_gv("PrehistoricIsland","Core","SpawnedDragonEggs")
for _me,_mf in ipairs(_md and _md:GetChildren()or{})
do _lX(_mf:FindFirstChild("Molten")or _mf)
end 
end 
if config.gear then 
local _mg=_gv("MysticIsland")
for _mh,_mi in ipairs(_mg and _mg:GetChildren()or{})
do 
if _mi.Name=="Part"and _mi:IsA("MeshPart")then _lX(_mi)
end 
end 
end 
if config.berries then 
for _mj,_mk in ipairs(CollectionService:GetTagged("BerryBush"))
do 
local _ml=next(_mk:GetAttributes())~=nil 
if _ml and _mk:IsDescendantOf(workspace)then _lX(_mk:IsA("BasePart")and _mk or _mk.Parent)
end 
end 
end 
return _lW 
end _iM(0.3,function()statPoint=not _jb and _dR(_lV())or nil 
if statPoint and _lO(getPosition(statPoint))<12 then _lI(statPoint)
end 
end)
local _mm,_mn _iM(1,function()autoStats,targetServer=nil,nil 
local _mo=LocalPlayer:FindFirstChild("Data")
local _mp=_mo and _mo:FindFirstChild("Level")and _mo.Level.Value or 0
if config.sea2 and _mp>=700 then 
local _mq=_gv("Ice","Door")
if _mq and _mq.CanCollide then invokeRemote("DressrosaQuestProgress","Detective")
local _mr,_ms,_mt=_gz("Key"),getCharacter()
if _mr and _mt and _mr.Parent~=LocalPlayer.Character then _mt:EquipTool(_mr)
end autoStats=Vector3.new(1347,37,-1325)
elseif _mq then 
if _lR("Ice Admiral")then targetServer={"Ice Admiral"}
else invokeRemote("TravelDressrosa")autoStats=Vector3.new(1347,37,-1325)
end 
end 
elseif config.bartilo and _mp>=850 then 
local _mu,_mv=invokeRemote("BartiloQuestProgress","Bartilo")_mm=_mu and _mv or nil 
if _mm==0 then 
local _mw=LocalPlayer.PlayerGui:FindFirstChild("Main")_mw=_mw and _mw:FindFirstChild("Quest")
if _mw and _mw.Visible then targetServer={"Swan Pirate"}
else autoStats=Vector3.new(-461,72,300)
if _lO(autoStats)<15 then invokeRemote("StartQuest","BartiloQuest",1)
end 
end 
elseif _mm==1 then targetServer={"Jeremy"}
elseif _mm==2 then autoStats=Vector3.new(-1830,11,1680)
local _mx=_gv("Dressrosa","BartiloPlates")
if _mx and _lO(autoStats)<60 then 
for _my=1,8
do 
local _mz,_mA=_mx:FindFirstChild("Plate".._my),getCharacter()
if _mz and _mA and config.bartilo then autoStats=_mz.Position+Vector3.new(0,2,0)
local _mB=os.clock()+3
while running and _lO(autoStats)>3 and os.clock()<_mB 
do task.wait()
end task.wait(0.3)
end 
end 
end 
end 
elseif config.raceV2 then 
local _mC,_mD=invokeRemote("Alchemist","1")_mn=_mC and _mD or nil 
if _mn==0 then invokeRemote("Alchemist","2")
elseif _mn==1 then 
local _mE=not _gz("Flower 1")and workspace:FindFirstChild("Flower1")or not _gz("Flower 2")and workspace:FindFirstChild("Flower2")or nil 
if _mE then autoStats=getPosition(_mE)
elseif not _gz("Flower 3")then targetServer={"Swan Pirate"}
end 
elseif _mn==2 then invokeRemote("Alchemist","3")
end 
elseif config.yama then 
local _mF,_mG=invokeRemote("EliteHunter","Progress")
if _mF and tonumber(_mG)and tonumber(_mG)>=30 then 
local _mH=_gv("Waterfall","SealedKatana","Handle")
if _mH then autoStats=_mH.Position 
if _lO(autoStats)<20 then _lL(_mH)
end 
if _lR("Ghost")then targetServer={"Ghost"}
end 
end 
else targetServer=espUpdate 
if not _ja then invokeRemote("EliteHunter")
end 
end 
elseif config.reaper and not _lR("Soul Reaper")then 
local _mI,_mJ,_mK=_gz("Hallow Essence"),getCharacter()
if _mI and _mK then 
if _mI.Parent~=LocalPlayer.Character then _mK:EquipTool(_mI)
end autoStats=Vector3.new(-8932,146,6062)
end 
elseif config.volcano then 
local _mL=_gv("PrehistoricIsland","Core")
local _mM=_mL and _mL:FindFirstChild("ActivationPrompt",true)
if _lR("Lava Golem")then targetServer={"Lava Golem"}
elseif _mL then 
local _mN=_mL:FindFirstChild("VolcanoRocks")
for _mO,_mP in ipairs(_mN and _mN:GetChildren()or{})
do 
local _mQ=_mP:FindFirstChild("VFXLayer")
local _mR=_mQ and _mQ:FindFirstChild("Glow",true)
if _mR and _mR.Enabled then autoStats=_mQ.Position break 
end 
end 
if not autoStats and _mM and getPosition(_mM)then autoStats=getPosition(_mM)
if _lO(autoStats)<20 then _lI(_mM)
end 
end 
end 
elseif config.hunter then _gr("RF/DragonHunter",{Context="RequestQuest"})
local _mS,_mT=_gr("RF/DragonHunter",{Context="Check"})
local _mU=_mS and type(_mT)=="table"and tostring(_mT.Text or"")or""for _mV,_mW in ipairs({"Hydra Enforcer","Venomous Assailant"})
do 
if _mU:find(_mW,1,true)then targetServer={_mW}
end 
end 
elseif config.raidStart and _gz("Special Microchip")then 
local _mX=_gv("CircleIsland","RaidSummon2")or _gv("Boat Castle","RaidSummon2")
local _mY=LocalPlayer.PlayerGui:FindFirstChild("RaidTimer",true)
if _mX and not(_mY and _mY.Visible)then autoStats=getPosition(_mX)
if autoStats and _lO(autoStats)<40 then _lL(_mX)
end 
end 
elseif config.factory and not _lR("Core")then autoStats=Vector3.new(448,199,-441)
elseif config.pirateRaid then autoStats=Vector3.new(-5496,330,-2841)
elseif config.door then autoStats=_mo and _mo:FindFirstChild("Race")and _gT[_mo.Race.Value]or nil 
end 
end)_iM(0.6,function()
if not(config.volcano and autoStats)or _lO(autoStats)>15 or UserInputService:GetFocusedTextBox()then 
return 
end _dy()
for _mZ,_na in ipairs({"Z","X","C"})
do _kF(Enum.KeyCode[_na])task.wait(0.2)
end 
end)_iM(5,function()
if config.cakeSummon then invokeRemote("CakePrinceSpawner",true)
end 
if config.boneRoll then invokeRemote("Bones","Buy",1,1)
end 
if config.luck then invokeRemote("gravestoneEvent",1)
end 
if config.pray then invokeRemote("gravestoneEvent",2)
end 
if config.styles then invokeRemote(_gJ[config.styleName])
end 
if config.legendary then 
for _nb=1,3
do invokeRemote("LegendarySwordDealer",tostring(_nb))
end 
end 
if config.hakiColor then invokeRemote("ColorsDealer","2")
end 
if config.awaken then invokeRemote("Awakener","Awaken")
end 
if config.raidBuy and not _gz("Special Microchip")then invokeRemote("RaidsNpc","Select",_fn)
end 
if config.lawChip and not _gz("Microchip")then invokeRemote("BlackbeardReward","Microchip","2")
end 
if config.lawStart and _gz("Microchip")then _lL(_gv("CircleIsland","RaidSummon"))
end 
if config.emberTrade and _lE("Kitsune Island")then _gr("RF/KitsuneStatuePray")
end 
if config.hunter2 then invokeRemote("PlayerHunter")
end 
if config.pvpOn then 
local _nc=LocalPlayer.PlayerGui:FindFirstChild("PvpDisabled",true)
if _nc and _nc:IsA("GuiObject")and _nc.Visible then invokeRemote("EnablePvp")
end 
end 
if config.allies then 
for _nd,_ne in ipairs(Players:GetPlayers())
do 
if _ne~=LocalPlayer then invokeRemote("AcceptAlly",_ne.Name)
end 
end 
end 
if config.baitBuy then _gr("RF/Craft","Craft",config.bait,{})
end 
if config.fishQuest then _gr("RF/JobsRemoteFunction","FishingNPC","FinishQuest")_gr("RF/JobsRemoteFunction","FishingNPC","Angler","AskQuest")
end 
if config.fishSell then _gr("RF/JobsRemoteFunction","FishingNPC","SellFish")
end 
end)_iM(1,function()
if config.lever then 
local _nf=_gv("Temple of Time")
for _ng,_nh in ipairs(_nf and _nf:GetDescendants()or{})
do 
if _nh:IsA("ProximityPrompt")then _lI(_nh)
end 
end 
end 
if config.stopItems and config.chests then 
for _ni,_nj in ipairs({"Fist of Darkness","God's Chalice"})
do 
if _gz(_nj)then config.chests=false notify("You got a ".._nj..", chests stopped. Turn Auto Chests off and on to go again.",8)
end 
end 
end 
if config.dropFruit and LocalPlayer.Character then 
for _nk,_nl in ipairs(LocalPlayer.Backpack:GetChildren())
do 
local _nm,_nn=getCharacter()
if _dG(_nl)and _nn then _nn:EquipTool(_nl)task.wait(0.2)
local _no=_nl:FindFirstChild("EatRemote")
if _no then pcall(_no.InvokeServer,_no,"Drop")
end 
end 
end 
end 
end)_iM(0.4,function()
if not config.fish or _jf()then 
return 
end 
local _np,_nq,_nr=getCharacter()
local _ns=ReplicatedStorage:FindFirstChild("FishReplicated")
local _nt=_ns and _ns:FindFirstChild("FishingRequest")
local _nu=_gz(config.rod)
if not _np or not _nt or not _nu then 
return 
end 
if _nu.Parent~=_nr then _nq:EquipTool(_nu)task.wait(0.3)
end 
local _nv,_nw=_nu:GetAttribute("State"),_nu:GetAttribute("ServerState")
if _nw=="Biting"then _nt:InvokeServer("Catching",true)task.wait(0.1)_nt:InvokeServer("Catch",1)
elseif _nv=="ReeledIn"or _nw=="ReeledIn"then 
local _nx=_gv("WaterBase-Plane")
local _ny=_nx and _nx.Position.Y+_nx.Size.Y/2or0
local _nz=_np.Position+_np.CFrame.LookVector*35_nt:InvokeServer("StartCasting")task.wait()_nt:InvokeServer("CastLineAtLocation",Vector3.new(_nz.X,_ny,_nz.Z),100,true)
end 
end)addConnection(RunService.RenderStepped,function()
if not config.aimCam then 
return 
end 
local _nA=getCharacter()
local _nB,_nC=nil,300
for _nD,_nE in ipairs(Players:GetPlayers())
do 
local _nF=_nE~=LocalPlayer and not(config.teamSkip and _nE.Team==LocalPlayer.Team)and _nE.Character 
local _nG,_nH=_nF and _nF:FindFirstChild("HumanoidRootPart"),_nF and _nF:FindFirstChildOfClass("Humanoid")
local _nI=_nA and _nG and _nH and _nH.Health>0 and(_nG.Position-_nA.Position).Magnitude or math.huge 
if _nI<_nC then _nB,_nC=_nG,_nI 
end 
end 
local _nJ=workspace.CurrentCamera 
if _nB then _nJ.CFrame=CFrame.lookAt(_nJ.CFrame.Position,_nB.Position)
end 
end)_iM(3,function()
local _nK={}
for _nL,_nM in ipairs(_fC)
do 
if _fD(_nM)then _nK[#_nK+1]=_nM 
end 
end 
if _lR("Core")then _nK[#_nK+1]="Factory raid"end _gC.SetDesc(#_nK>0 and table.concat(_nK,", ")or "Nothing special right now")
local _nN={}
for _nO,_nP in ipairs(enemy())
do 
local _nQ=chestList(_nP.Name)
if bossCheck[_nQ]and flyToPosition(_nP)and not espEnemy(_nN,_nQ)then _nN[#_nN+1]=_nQ 
end 
end _gD.SetDesc(#_nN>0 and table.concat(_nN,", ")or "None loaded near you")
end)window.Home:Section("Help")window.Home:Button({Name="Check Script",Desc="Copies a report to send 
if something doesn't work",Action="Check",Callback=function()
local _nR,_nS,_nT=levelResult(),_cC()
local _nU=getCharacter()
local _nV=0
for _nW in pairs(seaEvent())
do _nV=_nV+1
end 
local _nX=ReplicatedStorage:FindFirstChild("Remotes")
local _nY={"Place "..game.PlaceId..", sea "..tostring(currentSea),"Character "..tostring(_nU~=nil),"CommF_ "..tostring(_nX~=nil and _nX:FindFirstChild("CommF_")~=nil),"Attack remotes "..tostring(_jF("RE/RegisterAttack")~=nil).."/"..tostring(_jF("RE/RegisterHit")~=nil),"Enemies near "..#enemy()..", spawns ".._nV,"Weapon "..config.weapon.." "..tostring(_dy()~=nil),"Quest list "..#tool..", wanted "..(_nR and _nR[2].." / ".._nR[3]or "none"),"Quest active "..tostring(_nS).." "..tostring(_nT),"Quest giver "..tostring(_cN()~=nil),"Status "..tostring(_iS),"Last error ".._dx,}
local _nZ=UI.Copy(table.concat(_nY,string.char(10)))notify(_nZ and "Report copied"or table.concat(_nY,", "),6)
end})notify("VyreBlox loaded",3)