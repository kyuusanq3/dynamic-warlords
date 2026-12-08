Scriptname DW_Records extends DW_Catalog
{Form lookups shared by the fort, the company, and the face scripts.}

string Function LocName(Location loc)
	if !loc
		return "none"
	endif
	string name = loc.GetName()
	if name == ""
		return "unnamed " + loc.GetFormID()
	endif
	return name
EndFunction

Function Note(string msg)
	Debug.Trace("[DW] " + msg)
	Debug.Notification("DW: " + msg)
EndFunction

float Function GameHealthScale()
	int d = Game.GetDifficulty()
	if d <= 0
		return 0.75
	elseif d == 1
		return 0.85
	elseif d == 2
		return 1.0
	elseif d == 3
		return 1.25
	elseif d == 4
		return 1.5
	endif
	return 2.0
EndFunction

Race Function NordRace()
	return Game.GetFormFromFile(0x00013746, "Skyrim.esm") as Race
EndFunction

Race Function ImperialRace()
	return Game.GetFormFromFile(0x00013744, "Skyrim.esm") as Race
EndFunction

Race Function BretonRace()
	return Game.GetFormFromFile(0x00013741, "Skyrim.esm") as Race
EndFunction

Race Function RedguardRace()
	return Game.GetFormFromFile(0x00013748, "Skyrim.esm") as Race
EndFunction

bool Function IsHumanRace(Race body)
	if !body
		return false
	endif
	if SameRace(body, 0x00013746)
		return true
	endif
	if SameRace(body, 0x00013744)
		return true
	endif
	if SameRace(body, 0x00013741)
		return true
	endif
	return SameRace(body, 0x00013748)
EndFunction

FormList Function VanillaRaceHair(Race body, bool woman)
	; Per-race vanilla hair FormLists in Skyrim.esm. Falls back to the Nord
	; list so an unknown race still has hair to draw from.
	int id = 0x000A803D ; HairMaleNord
	if woman
		id = 0x000A803C ; HairFemaleNord
	endif
	if body
		int raceId = Math.LogicalAnd(body.GetFormID(), 0x00FFFFFF)
		if raceId == 0x00013744 ; Imperial
			if woman
				id = 0x000A803A
			else
				id = 0x000A803B
			endif
		elseif raceId == 0x00013741 ; Breton
			if woman
				id = 0x000A8036
			else
				id = 0x000A8037
			endif
		elseif raceId == 0x00013748 ; Redguard
			if woman
				id = 0x000A8042
			else
				id = 0x000A8043
			endif
		endif
	endif
	return Game.GetFormFromFile(id, "Skyrim.esm") as FormList
EndFunction

int Function ReinforcementSlots()
	FormList males = Game.GetFormFromFile(0x00000832, "DynamicWarlords.esp") as FormList
	FormList females = Game.GetFormFromFile(0x00000833, "DynamicWarlords.esp") as FormList
	if !males || !females
		return 0
	endif
	int n = males.GetSize()
	if females.GetSize() < n
		n = females.GetSize()
	endif
	return n
EndFunction

Cell Function CellOf(Actor who)
	if !who
		return None
	endif
	return who.GetParentCell()
EndFunction

int Function PushCell(Cell[] cells, int n, Cell candidate)
	if !candidate || n >= cells.Length
		return n
	endif
	int i = 0
	while i < n
		if cells[i] == candidate
			return n
		endif
		i += 1
	endwhile
	cells[n] = candidate
	return n + 1
EndFunction

bool Function LivingName(Actor who, string name)
	if !who || name == "" || who.IsDead()
		return false
	endif
	return who.GetDisplayName() == name
EndFunction

DW_Hunt Function HuntQuest()
	return Game.GetFormFromFile(0x00000822, "DynamicWarlords.esp") as DW_Hunt
EndFunction

DW_Raid Function RaidQuest()
	return Game.GetFormFromFile(0x00000823, "DynamicWarlords.esp") as DW_Raid
EndFunction

EffectShader Function SummonGlow()
	return Game.GetFormFromFile(0x0003F811, "Skyrim.esm") as EffectShader
EndFunction

Idle Function HornIdle()
	return Game.GetFormFromFile(0x000F6CCD, "Skyrim.esm") as Idle
EndFunction

Sound Function HornSound()
	return Game.GetFormFromFile(0x000F5FFE, "Skyrim.esm") as Sound
EndFunction

; Blast and blow-horn idle together, with no wait between them. The clip
; also plays this sound partway through. Callers that still own a cast
; must InterruptCast first, or the idle lands on a live behavior graph.
Function BlowHorn(Actor who)
	if !who
		return
	endif
	Sound blast = HornSound()
	if blast
		blast.Play(who)
	endif
	Idle pose = HornIdle()
	if pose && !who.PlayIdle(pose)
		Debug.Trace("[DW] blow horn idle refused.")
	endif
EndFunction

Faction Function SwornFaction()
	return Game.GetFormFromFile(0x000008C1, "DynamicWarlords.esp") as Faction
EndFunction

ActorBase Function SwornBase(Actor who)
	int id = 0x000008BF
	ActorBase base = who.GetActorBase()
	if base && base.GetSex() == 1
		id = 0x000008C0
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as ActorBase
EndFunction

ActorBase Function PoolBase(bool woman, int index)
	if index < 0 || index > 15
		return None
	endif
	int id = 0x000008D0 + index
	if woman
		id = 0x000008E0 + index
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as ActorBase
EndFunction

FormList Function SwornBases()
	return Game.GetFormFromFile(0x000008F0, "DynamicWarlords.esp") as FormList
EndFunction

string Function PartLabel(HeadPart part)
	if !part
		return "none"
	endif
	string name = part.GetPartName()
	if name == ""
		return "" + part.GetFormID()
	endif
	return name
EndFunction

bool Function SameRace(Race body, int id)
	if !body
		return false
	endif
	Race other = Game.GetFormFromFile(id, "Skyrim.esm") as Race
	return other && body == other
EndFunction

bool Function IsOrcRace(Race body)
	return SameRace(body, 0x00013747)
EndFunction

bool Function IsElfRace(Race body)
	if SameRace(body, 0x00013742)
		return true
	endif
	if SameRace(body, 0x00013743)
		return true
	endif
	return SameRace(body, 0x00013749)
EndFunction

FormList Function VanillaHairs(bool woman)
	int id = 0x000008F3
	if woman
		id = 0x000008F2
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as FormList
EndFunction

Spell Function PlantSpell()
	return Game.GetFormFromFile(0x000008B7, "DynamicWarlords.esp") as Spell
EndFunction

Spell Function CallSpell()
	return Game.GetFormFromFile(0x000008B9, "DynamicWarlords.esp") as Spell
EndFunction

Spell Function MusterAbility()
	return Game.GetFormFromFile(0x000008BB, "DynamicWarlords.esp") as Spell
EndFunction

Armor Function DominionRing()
	return Game.GetFormFromFile(0x000008B1, "DynamicWarlords.esp") as Armor
EndFunction

Activator Function BannerBase()
	return Game.GetFormFromFile(0x000008B2, "DynamicWarlords.esp") as Activator
EndFunction

Quest Function BannerHomeQuest()
	return Game.GetFormFromFile(0x00000824, "DynamicWarlords.esp") as Quest
EndFunction

FormList Function BannerBearers()
	return Game.GetFormFromFile(0x000008B3, "DynamicWarlords.esp") as FormList
EndFunction

FormList Function ActiveMuster()
	return Game.GetFormFromFile(0x000008B4, "DynamicWarlords.esp") as FormList
EndFunction

Faction Function MusterFaction()
	return Game.GetFormFromFile(0x000008B5, "DynamicWarlords.esp") as Faction
EndFunction

Keyword Function CallToken()
	return Game.GetFormFromFile(0x000008B0, "DynamicWarlords.esp") as Keyword
EndFunction

Keyword Function CityKeyword()
	return Game.GetFormFromFile(0x00013168, "Skyrim.esm") as Keyword
EndFunction

ObjectReference Function RallyMarker()
	return Game.GetFormFromFile(0x000008BE, "DynamicWarlords.esp") as ObjectReference
EndFunction

Message Function NoFortMessage()
	return Game.GetFormFromFile(0x000008BC, "DynamicWarlords.esp") as Message
EndFunction

Message Function NoOneMessage()
	return Game.GetFormFromFile(0x000008BD, "DynamicWarlords.esp") as Message
EndFunction

Idle Function ExecutionIdle(int index)
	FormList idles = Game.GetFormFromFile(0x00000854, "DynamicWarlords.esp") as FormList
	if !idles || index < 0 || index >= idles.GetSize()
		return None
	endif
	return idles.GetAt(index) as Idle
EndFunction

Actor Function RaidBossActor(bool woman)
	int id = 0x00000870
	if woman
		id = 0x00000871
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as Actor
EndFunction

FormList Function AllRaces()
	return Game.GetFormFromFile(0x00000852, "DynamicWarlords.esp") as FormList
EndFunction

FormList Function NonBeastRaces()
	return Game.GetFormFromFile(0x00000853, "DynamicWarlords.esp") as FormList
EndFunction

Faction Function AllyFaction()
	return Game.GetFormFromFile(0x00000850, "DynamicWarlords.esp") as Faction
EndFunction

Faction Function YieldFaction()
	return Game.GetFormFromFile(0x000008A4, "DynamicWarlords.esp") as Faction
EndFunction

Faction Function RaidFaction()
	return Game.GetFormFromFile(0x00000851, "DynamicWarlords.esp") as Faction
EndFunction

Faction Function FollowerFaction()
	; CurrentFollowerFaction. Anyone the player has following them right now.
	return Game.GetFormFromFile(0x0005C84E, "Skyrim.esm") as Faction
EndFunction

Faction Function PotentialFollowerFaction()
	return Game.GetFormFromFile(0x0005C84D, "Skyrim.esm") as Faction
EndFunction

Faction Function GuardFaction()
	return Game.GetFormFromFile(0x00000920, "DynamicWarlords.esp") as Faction
EndFunction

FormList Function FriendFactions()
	return Game.GetFormFromFile(0x00000962, "DynamicWarlords.esp") as FormList
EndFunction

ActorBase Function GuardBase(int role, bool woman)
	; 0 warrior, 1 archer, 2 mage. Sex comes from DW_GuardLooks, so woman is unused.
	int id = 0x0000090E
	if role == 1
		id = 0x0000090D
	elseif role == 2
		id = 0x0000090F
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as ActorBase
EndFunction

FormList Function GuardPosts(int listIndex)
	; 0 high outside, 1 low outside, 2 high keep, 3 low keep.
	int id = 0x00000925
	if listIndex == 1
		id = 0x00000926
	elseif listIndex == 2
		id = 0x00000927
	elseif listIndex == 3
		id = 0x00000928
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as FormList
EndFunction

Keyword Function GuardLinkKeyword()
	return Game.GetFormFromFile(0x0005D5E7, "Skyrim.esm") as Keyword
EndFunction

Message Function FateMenu()
	return Game.GetFormFromFile(0x00000855, "DynamicWarlords.esp") as Message
EndFunction

Message Function RaidFateMenu()
	return Game.GetFormFromFile(0x00000856, "DynamicWarlords.esp") as Message
EndFunction

Activator Function ContractPost(int kind)
	int id = 0x00000911
	if kind == 1
		id = 0x00000912
	elseif kind == 2
		id = 0x00000913
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as Activator
EndFunction

Potion Function ContractItem(int kind)
	int id = 0x00000903
	if kind == 1
		id = 0x00000904
	elseif kind == 2
		id = 0x00000905
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as Potion
EndFunction

Faction Function ContractVendorFaction()
	return Game.GetFormFromFile(0x00000918, "DynamicWarlords.esp") as Faction
EndFunction

ObjectReference Function ContractChest()
	return Game.GetFormFromFile(0x0000091E, "DynamicWarlords.esp") as ObjectReference
EndFunction

DW_Posts Function PostsQuest()
	return Game.GetFormFromFile(0x0000091A, "DynamicWarlords.esp") as DW_Posts
EndFunction

Message Function HirePostMenu()
	return Game.GetFormFromFile(0x00000919, "DynamicWarlords.esp") as Message
EndFunction

MiscObject Function GoldItem()
	return Game.GetFormFromFile(0x0000000F, "Skyrim.esm") as MiscObject
EndFunction

Function WaitSeconds(float seconds)
	if Utility.IsInMenuMode()
		Utility.WaitMenuMode(seconds)
	else
		Utility.Wait(seconds)
	endif
EndFunction

bool Function PartIsSmp(HeadPart hair)
	if !hair
		return true
	endif
	string part = hair.GetPartName()
	if part == ""
		return false
	endif
	if StringUtil.Find(part, "SMP") >= 0 || StringUtil.Find(part, "smp") >= 0
		return true
	endif
	if StringUtil.Find(part, "HDT") >= 0 || StringUtil.Find(part, "hdt") >= 0
		return true
	endif
	return false
EndFunction

bool Function IsBeastRace(Race actorRace)
	if !actorRace
		return false
	endif
	Race khajiit = Game.GetFormFromFile(0x00013745, "Skyrim.esm") as Race
	Race argonian = Game.GetFormFromFile(0x00013740, "Skyrim.esm") as Race
	Race khajiitVampire = Game.GetFormFromFile(0x0008883C, "Skyrim.esm") as Race
	Race argonianVampire = Game.GetFormFromFile(0x0008883A, "Skyrim.esm") as Race
	if actorRace == khajiit || actorRace == argonian || actorRace == khajiitVampire || actorRace == argonianVampire
		return true
	endif
	string name = actorRace.GetName()
	if name == ""
		return false
	endif
	if StringUtil.Find(name, "Khajiit") >= 0 || StringUtil.Find(name, "khajiit") >= 0
		return true
	endif
	if StringUtil.Find(name, "Argonian") >= 0 || StringUtil.Find(name, "argonian") >= 0
		return true
	endif
	return false
EndFunction
