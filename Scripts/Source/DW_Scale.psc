Scriptname DW_Scale extends DW_Garrison
{Health, damage, and how many fighters the fort fields.}

float Function GetCombatScale()
	if CombatScale <= 0.0
		CombatScale = 1.0
	elseif CombatScale < 0.25
		CombatScale = 0.25
	elseif CombatScale > 3.0
		CombatScale = 3.0
	endif
	return CombatScale
EndFunction

Function SetCombatScale(float scale)
	if scale < 0.25
		scale = 0.25
	endif
	if scale > 3.0
		scale = 3.0
	endif
	CombatScale = scale
	if !spawning && !downing && !fateOpen
		RescaleHostiles()
	endif
	Debug.Trace("[DW] combat scale " + CombatScale + " difficulty " + Game.GetDifficulty())
EndFunction

Function NoteDifficulty()
	int now = Game.GetDifficulty()
	if hostilesScaled && now == armedDifficulty
		return
	endif
	if spawning || downing || fateOpen
		return
	endif
	armedDifficulty = now
	hostilesScaled = true
	RescaleHostiles()
EndFunction

int Function ExtraWatch()
	; Ten already stand watch outside. Rank and the player's party add more
	; on the outer posts only. The keep stays at five.
	int extra = (occupationRank - 1) + PartySize()
	if extra < 0
		extra = 0
	endif
	if extra > 4
		extra = 4
	endif
	int room = ReinforcementSlots() - 10
	if room < 0
		room = 0
	endif
	if extra > room
		extra = room
	endif
	return extra
EndFunction

Function RefreshParty()
	cachedParty = CountFollowers()
	partyCached = true
	Debug.Trace("[DW] party size " + cachedParty)
EndFunction

int Function PartySize()
	if !partyCached
		RefreshParty()
	endif
	return cachedParty
EndFunction

int Function CountFollowers()
	Actor player = Game.GetPlayer()
	if !player
		return 0
	endif
	Faction followers = FollowerFaction()
	Cell[] cells = new Cell[5]
	int n = 0
	n = PushCell(cells, n, player.GetParentCell())
	n = PushCell(cells, n, CellOf(BossRef))
	n = PushCell(cells, n, CellOf(WallEast))
	n = PushCell(cells, n, CellOf(HallBench))
	n = PushCell(cells, n, CellOf(YardFire))
	int count = 0
	int i = 0
	while i < n
		count += CountFollowersIn(cells[i], player, followers)
		i += 1
	endwhile
	return count
EndFunction

int Function CountFollowersIn(Cell here, Actor player, Faction followers)
	if !here
		return 0
	endif
	int refKind = 62
	int n = here.GetNumRefs(62)
	if n <= 0
		refKind = 43
		n = here.GetNumRefs(43)
	endif
	int count = 0
	int i = 0
	while i < n
		Actor who = here.GetNthRef(i, refKind) as Actor
		if IsPartyMember(who, player, followers)
			count += 1
		endif
		i += 1
	endwhile
	return count
EndFunction

bool Function IsPartyMember(Actor who, Actor player, Faction followers)
	if !who || who == player || who.IsDead() || who.IsDisabled()
		return false
	endif
	if who == keptFollower || who == allyBoss || who == liveBoss || who == raidBoss
		return false
	endif
	if who.IsPlayerTeammate()
		return true
	endif
	if followers && who.IsInFaction(followers)
		return true
	endif
	return false
EndFunction

float Function RankScale()
	int rank = occupationRank
	if rank < 1
		rank = 1
	endif
	if rank > 8
		rank = 8
	endif
	return 1.0 + ((rank - 1) * 0.30)
EndFunction

float Function ThreatScale()
	int followers = PartySize()
	int level = 1
	Actor player = Game.GetPlayer()
	if player
		level = player.GetLevel()
	endif
	if level < 1
		level = 1
	endif
	; The previous line sat near double damage plus a large skill bump, which
	; was deleting players in one hit. Stay near the bandit template.
	float threat = RankScale() * (0.95 + (followers * 0.20) + ((level - 1) * 0.008))
	if threat < 0.75
		threat = 0.75
	endif
	if threat > 1.75
		threat = 1.75
	endif
	return threat
EndFunction

Function ScaleActor(Actor garrison, bool isBoss, bool fillHealth = true)
	if !garrison
		return
	endif
	int followers = PartySize()
	float threat = ThreatScale()
	float healthMult = 1.20 + ((threat - 1.0) * 0.40)
	float damageMult = threat
	float speed = 100.0 + ((occupationRank - 1) * 2.0) + (followers * 1.5)
	if speed > 118.0
		speed = 118.0
	endif
	if speed < 100.0
		speed = 100.0
	endif
	int trait = bossTrait
	if raidTraitKnown && raidBoss && garrison == raidBoss
		trait = raidBossTrait
	endif
	if isBoss
		healthMult *= 1.65
		if trait == 0 || trait == 11
			healthMult *= 1.25
		elseif trait == 3 || trait == 9
			healthMult *= 1.15
		elseif trait == 5
			healthMult *= 1.20
			damageMult *= 1.08
		elseif trait == 6
			healthMult *= 1.10
		elseif trait == 7
			healthMult *= 1.10
		endif
		if trait == 1
			damageMult *= 1.10
		elseif trait == 4 || trait == 7
			damageMult *= 1.05
		elseif trait == 8
			damageMult *= 1.06
		elseif trait == 10
			damageMult *= 1.08
		elseif trait == 11
			damageMult *= 1.04
		endif
		if damageMult > 1.9
			damageMult = 1.9
		endif
		; Twice the tuned warlord, garrison chief and raid chief both.
		; The cap above still bounds the trait stack before this double.
		healthMult *= 2.0
		damageMult *= 2.0
		if trait == 2
			speed = 140.0
		endif
	endif
	; Built-in threat stops at the cap above. The slider, and the game's
	; difficulty for health, are applied after that on purpose.
	float scale = GetCombatScale()
	healthMult *= scale * GameHealthScale()
	damageMult *= scale
	float pct = 1.0
	if !fillHealth
		float cur = garrison.GetActorValue("Health")
		float maxh = garrison.GetActorValueMax("Health")
		if maxh > 1.0
			pct = cur / maxh
			if pct < 0.0
				pct = 0.0
			endif
			if pct > 1.0
				pct = 1.0
			endif
		endif
	endif
	float baseHealth = garrison.GetBaseActorValue("Health")
	if baseHealth < 1.0
		baseHealth = 100.0
	endif
	float want = baseHealth * healthMult
	float have = garrison.GetActorValueMax("Health")
	if have < 1.0
		have = baseHealth
	endif
	float delta = want - have
	if delta > 1.0 || delta < -1.0
		garrison.ModActorValue("Health", delta)
	endif
	garrison.SetActorValue("Health", want * pct)
	garrison.SetActorValue("AttackDamageMult", damageMult)
	float skill = 8.0 + ((occupationRank - 1) * 3.0) + (followers * 2.0)
	if skill < 8.0
		skill = 8.0
	endif
	if skill > 24.0
		skill = 24.0
	endif
	garrison.SetActorValue("OneHanded", garrison.GetBaseActorValue("OneHanded") + skill)
	garrison.SetActorValue("TwoHanded", garrison.GetBaseActorValue("TwoHanded") + skill)
	garrison.SetActorValue("Block", garrison.GetBaseActorValue("Block") + skill)
	float marks = skill
	if isBoss && trait == 4
		marks += 8.0
	endif
	garrison.SetActorValue("Marksman", garrison.GetBaseActorValue("Marksman") + marks)
	garrison.SetActorValue("SpeedMult", speed)
EndFunction

Function RescaleHostiles()
	if occupied && !alliance
		RescaleIfUp(liveBoss, true)
		RescaleIfUp(WallEast, false)
		RescaleIfUp(WallWest, false)
		RescaleIfUp(YardFire, false)
		RescaleIfUp(YardChair, false)
		RescaleIfUp(HallBench, false)
		RescaleIfUp(WallEastF, false)
		RescaleIfUp(WallWestF, false)
		RescaleIfUp(YardFireF, false)
		RescaleIfUp(YardChairF, false)
		RescaleIfUp(HallBenchF, false)
		RescaleList(0x00000832)
		RescaleList(0x00000833)
	endif
	if raidSpawned
		RescaleIfUp(raidBoss, true)
		RescaleArray(raidMooks)
	endif
	Debug.Trace("[DW] rescaled hostiles. strength " + GetCombatScale() + " health x" + GameHealthScale())
EndFunction

Function RescaleIfUp(Actor who, bool isBoss)
	if !who || who.IsDisabled() || who.IsDead() || who == keptFollower || who == allyBoss
		return
	endif
	if IsSwornActor(who)
		return
	endif
	ScaleActor(who, isBoss, false)
EndFunction

Function RescaleList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		RescaleIfUp(refs.GetAt(i) as Actor, false)
		i += 1
	endwhile
EndFunction

Function RescaleArray(Actor[] refs)
	if !refs
		return
	endif
	int i = 0
	while i < refs.Length
		RescaleIfUp(refs[i], false)
		i += 1
	endwhile
EndFunction
