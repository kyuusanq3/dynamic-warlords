Scriptname DW_Siege extends DW_Ally
{Spawn the raid and walk it into the fort.}

; Raid lifecycle:
;   SpawnRaid wakes the persistent raid boss ref, then PlaceActorAtMes the
;   mook rank on her location. Those mooks live in raidMooks for this raid
;   only. DismissRaid (in DW_Wake) deletes them. No pre-placed raider refs,
;   no pre-styling across ticks, no loaded-corpse reuse.

int Property RaidMookCap = 32 AutoReadOnly

Function RepelRaid()
	AbortRaid()
	DismissRaid()
	raidAtGameTime = Utility.GetCurrentGameTime() + RespawnDays
	; Before the waits in a refill, so a tick during them does not start the next raid.
	FillFortGuards()
	corpsesCleared = false
	; After the raider is gone, so the muster effect cannot drag them back.
	SendSwornHome()
	KeepAllies()
	Note("The raid is broken. " + allyName + " holds the fort.")
EndFunction

Function SpawnRaid()
	if spawning || raidSpawned
		return
	endif
	spawning = true
	spawnStarted = Utility.GetCurrentRealTime()
	Debug.Trace("[DW] raid due. spawning.")
	bool woman = FemalesOnly
	if !FemalesOnly
		woman = Utility.RandomInt(0, 1) == 1
	endif
	int savedTrait = bossTrait
	string savedName = bossName
	; The raid warlord is Nord, same as the fort warlord.
	raidBossRace = NordRace()
	Actor boss = ChooseRaidBoss(woman)
	if boss
		woman = (boss == RaidBossActor(true))
	endif
	int rose = 0
	if boss
		raidBossName = RollName(woman, raidBossRace)
		int raidTrait = bossTrait
		bossName = savedName
		raidBossTrait = raidTrait
		raidTraitKnown = true
		bossTrait = raidTrait
		; Boss first. The horn only plays when her model is up.
		wakingRaid = true
		Actor other = RaidBossActor(!woman)
		if other && other != boss && !other.Is3DLoaded()
			Dismiss(other)
		endif
		rose = Wake(boss, true, woman)
	endif
	wakingRaid = false
	bossTrait = savedTrait
	bossName = savedName
	if rose < 1 || !raidBoss || raidBoss.IsDead() || raidBoss.IsDisabled()
		if raidBoss
			raidBoss.SetDontMove(false)
		elseif boss
			boss.SetDontMove(false)
		endif
		raidBossHeld = false
		raidBoss = None
		if boss && !boss.Is3DLoaded()
			Dismiss(boss)
		endif
		spawning = false
		spawnStarted = 0.0
		Debug.Trace("[DW] raid boss did not rise. Will retry.")
		return
	endif
	; The horn used to play before she existed. A failed wake still set the
	; raid as spawned, skipped every raider, and the next tick deleted her.
	Debug.Notification("War horns sound beyond the walls.")
	raidSpawned = true
	raidSpawnedAt = Utility.GetCurrentGameTime()
	EnforceOneWarlord()
	Debug.Trace("[DW] raid: boss up after " + (Utility.GetCurrentRealTime() - spawnStarted) + "s")
	; She is still held. The horn plays in place, then the mooks spawn below.
	SoundRaidHorn(raidBoss)
	; Marker goes up with her. She stays put through the spawn below.
	TryBeginRaid()
	int count = RaidHeadcount()
	int spawned = SpawnRaidMooks(count)
	Debug.Trace("[DW] raid spawned " + spawned + " raiders in " + (Utility.GetCurrentRealTime() - spawnStarted) + "s")
	spawning = false
	spawnStarted = 0.0
	TryBeginRaid()
	BeginRaidAttack()
EndFunction

; A persistent boss ref that is standing, bleeding-out in the field, or
; sitting disabled is fine. PlaceActorAtMe does not care about corpses on
; the mook side any more, but the boss ref is reused and still must be
; something Wake can resurrect or adopt.
Actor Function ChooseRaidBoss(bool woman)
	Actor preferred = RaidBossActor(woman)
	if BossReady(preferred)
		return preferred
	endif
	Actor other = RaidBossActor(!woman)
	if BossReady(other)
		return other
	endif
	return None
EndFunction

bool Function BossReady(Actor who)
	if !who
		return false
	endif
	if !who.IsDead() && !who.IsDisabled()
		return true
	endif
	; Resurrect fights HDT-SMP while the old ragdoll is still being stepped.
	; If the corpse's model is loaded, leave her and let the other sex rise.
	return !who.Is3DLoaded()
EndFunction

int Function RaidHeadcount()
	int count = (6 + occupationRank + PartySize()) * 2
	if count < 12
		count = 12
	endif
	if count > RaidMookCap
		count = RaidMookCap
	endif
	return count
EndFunction

; Spawn fresh raider actors on the raid boss. Four bases (archer / warrior
; male / female) cover the mix. On delete the engine cleans up the actor
; even if the body is still a loaded ragdoll; corpses do not linger across
; raids the way the pre-placed refs did.
int Function SpawnRaidMooks(int count)
	raidMooks = new Actor[64]
	if count < 1 || !raidBoss
		return 0
	endif
	if count > raidMooks.Length
		count = raidMooks.Length
	endif
	ActorBase archerM = Game.GetFormFromFile(0x00000943, "DynamicWarlords.esp") as ActorBase
	ActorBase warriorM = Game.GetFormFromFile(0x00000944, "DynamicWarlords.esp") as ActorBase
	ActorBase archerF = Game.GetFormFromFile(0x00000945, "DynamicWarlords.esp") as ActorBase
	ActorBase warriorF = Game.GetFormFromFile(0x00000946, "DynamicWarlords.esp") as ActorBase
	if !archerM || !warriorM || !archerF || !warriorF
		Debug.Trace("[DW] raid mook bases missing.")
		return 0
	endif
	Faction raidFac = RaidFaction()
	int spawned = 0
	int i = 0
	while i < count
		bool woman = Utility.RandomInt(0, 1) == 1
		if FemalesOnly
			woman = true
		endif
		; Roughly half archers, half melee. The ranks in the old pre-placed
		; line were two melee, two archer, so keep the same mix.
		bool ranged = (i % 2) == 0
		ActorBase pick = warriorM
		if woman && ranged
			pick = archerF
		elseif woman
			pick = warriorF
		elseif ranged
			pick = archerM
		endif
		Actor mook = raidBoss.PlaceActorAtMe(pick, 1) as Actor
		if mook
			if raidFac && !mook.IsInFaction(raidFac)
				mook.AddToFaction(raidFac)
			endif
			SteelRaider(mook)
			ScaleActor(mook, false)
			raidMooks[spawned] = mook
			spawned += 1
		endif
		i += 1
	endwhile
	return spawned
EndFunction

bool Function RaidBossLeads()
	if !raidBoss || raidBoss.IsDead() || raidBoss.IsDisabled() || raidBoss.IsBleedingOut()
		return false
	endif
	return true
EndFunction

; Same horn as Call to Arms. Only when her model can come up nearby, so a
; raid that spawns while the player is away does not sit on a 3D wait.
Function SoundRaidHorn(Actor who)
	if !who || who.IsDead() || who.IsDisabled()
		return
	endif
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	float dist = player.GetDistance(who)
	if dist <= 0.0 || dist > 12000.0
		return
	endif
	int spins = 0
	while !who.Is3DLoaded() && spins < 15
		Utility.Wait(0.1)
		spins += 1
	endwhile
	if !who.Is3DLoaded()
		Debug.Trace("[DW] raid horn skipped, model not loaded.")
		return
	endif
	; HDT-SMP is still attaching. The summon path uses the same pause.
	Utility.Wait(0.3)
	if who.IsDead() || who.IsDisabled()
		return
	endif
	; The shipped Actor script has no SheathWeapon. A drawn weapon also
	; keeps the blow-horn idle out of the graph, so put it away first.
	if who.IsWeaponDrawn()
		Debug.SendAnimationEvent(who, "SheathWeapon")
		Utility.Wait(0.4)
		if who.IsDead() || who.IsDisabled()
			return
		endif
	endif
	BlowHorn(who)
EndFunction

; Still standing where the raid spawned, and not fighting. A warband that
; broke off from the fort should still read as near the anchor. A fresh
; spawn gets half an hour of game time to march before this can clear it.

bool Function RaidBossIsLost(Actor who)
	if !who || who.IsDead() || who.IsDisabled() || who.IsBleedingOut() || who.IsInCombat()
		return false
	endif
	if raidSpawnedAt > 0.0 && Utility.GetCurrentGameTime() - raidSpawnedAt < 0.02
		return false
	endif
	ObjectReference marker = RaidMarker()
	if !marker
		return false
	endif
	float dx = who.GetPositionX() - marker.GetPositionX()
	float dy = who.GetPositionY() - marker.GetPositionY()
	return (dx * dx + dy * dy) > 30250000.0
EndFunction

bool Function RaidAtFort()
	if !raidBoss || raidBoss.IsDead() || raidBoss.IsDisabled()
		return false
	endif
	if !allyBoss || allyBoss.IsDead() || allyBoss.IsDisabled()
		return false
	endif
	float dist = raidBoss.GetDistance(allyBoss)
	return dist > 100.0 && dist < 2500.0
EndFunction

bool Function PlayerNearFort()
	Actor player = Game.GetPlayer()
	if !player
		return false
	endif
	if IsFortLocation(player.GetCurrentLocation())
		return true
	endif
	if allyBoss
		float dist = player.GetDistance(allyBoss)
		if dist > 100.0 && dist < 8000.0
			return true
		endif
	endif
	return false
EndFunction

Function BeginRaidAttack()
	if !RaidBossLeads()
		Debug.Trace("[DW] raid attack skipped, boss is not up.")
		return
	endif
	; Her raiders are already moving. Let her path and fight with them.
	ReleaseRaidBoss()
	raidAttacking = true
	CalmFortFriends(true)
	PressRaid()
	Debug.Notification(raidBossName + " attacks " + allyName + ".")
	Note("raid attack started.")
EndFunction

Function PressRaid()
	PressFight()
EndFunction

; StartCombat is the only draw, and only once they are in reach. Sheathing,
; clearing the alarm, or forcing detection here plays the idle and the swing
; never starts. Four attackers on one body is full. A same-cell foe still
; wins, because a target in the keep cannot be pathed from the field.

Function PressFight()
	Actor[] raiders = new Actor[64]
	int raiderN = 0
	raiderN = PushRaider(raiders, raiderN, raidBoss)
	raiderN = PushRaiderArray(raiders, raiderN, raidMooks)
	Actor[] guards = new Actor[64]
	int guardN = 0
	guardN = PushCombatant(guards, guardN, allyBoss)
	guardN = PushCombatant(guards, guardN, WallEast)
	guardN = PushCombatant(guards, guardN, WallWest)
	guardN = PushCombatant(guards, guardN, YardFire)
	guardN = PushCombatant(guards, guardN, YardChair)
	guardN = PushCombatant(guards, guardN, HallBench)
	guardN = PushCombatant(guards, guardN, BossRef)
	guardN = PushCombatant(guards, guardN, WallEastF)
	guardN = PushCombatant(guards, guardN, WallWestF)
	guardN = PushCombatant(guards, guardN, YardFireF)
	guardN = PushCombatant(guards, guardN, YardChairF)
	guardN = PushCombatant(guards, guardN, HallBenchF)
	guardN = PushCombatant(guards, guardN, BossRefF)
	guardN = PushCombatList(guards, guardN, 0x00000832)
	guardN = PushCombatList(guards, guardN, 0x00000833)
	if fortGuards
		int g = 0
		while g < fortGuards.Length
			guardN = PushCombatant(guards, guardN, fortGuards[g])
			g += 1
		endwhile
	endif
	int[] raiderLoad = new int[64]
	int[] guardLoad = new int[64]
	CountLoads(raiders, raiderN, guards, guardN, guardLoad)
	CountLoads(guards, guardN, raiders, raiderN, raiderLoad)
	AssignSide(raiders, raiderN, guards, guardLoad, guardN)
	AssignSide(guards, guardN, raiders, raiderLoad, raiderN)
EndFunction

int Function PushRaider(Actor[] side, int n, Actor who)
	if raidBossHeld && who == raidBoss
		return n
	endif
	return PushCombatant(side, n, who)
EndFunction

int Function PushRaiderArray(Actor[] side, int n, Actor[] mooks)
	if !mooks
		return n
	endif
	int i = 0
	while i < mooks.Length
		n = PushRaider(side, n, mooks[i])
		i += 1
	endwhile
	return n
EndFunction

int Function PushCombatList(Actor[] side, int n, int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return n
	endif
	int i = 0
	while i < refs.GetSize()
		n = PushCombatant(side, n, refs.GetAt(i) as Actor)
		i += 1
	endwhile
	return n
EndFunction

int Function PushCombatant(Actor[] side, int n, Actor who)
	if !who || !side || n >= side.Length || who.IsDead() || who.IsDisabled() || who.IsBleedingOut()
		return n
	endif
	if side.Find(who) >= 0
		return n
	endif
	side[n] = who
	return n + 1
EndFunction

bool Function Fighting(Actor who)
	if !who || !who.IsInCombat()
		return false
	endif
	Actor foe = who.GetCombatTarget()
	if !foe || foe.IsDead() || foe.IsDisabled() || foe.IsBleedingOut()
		return false
	endif
	return true
EndFunction

Function CountLoads(Actor[] side, int sideN, Actor[] foes, int foeN, int[] load)
	int i = 0
	while i < sideN
		Actor who = side[i]
		if Fighting(who)
			int slot = FoeSlot(foes, foeN, who.GetCombatTarget())
			if slot >= 0
				load[slot] = load[slot] + 1
			endif
		endif
		i += 1
	endwhile
EndFunction

int Function FoeSlot(Actor[] foes, int n, Actor foe)
	int i = 0
	while i < n
		if foes[i] == foe
			return i
		endif
		i += 1
	endwhile
	return -1
EndFunction

Actor Function PickOpen(Actor who, Actor[] foes, int[] load, int n)
	Actor best = None
	int bestLoad = 4
	float bestDist = 0.0
	bool bestSame = false
	Cell here = who.GetParentCell()
	int i = 0
	while i < n
		Actor foe = foes[i]
		if foe && foe != who && !foe.IsDead() && !foe.IsDisabled() && !foe.IsBleedingOut() && load[i] < 4
			float dist = who.GetDistance(foe)
			if dist > 0.0 && dist < 8000.0
				bool same = here && foe.GetParentCell() == here
				bool take = false
				if !best
					take = true
				elseif same && !bestSame
					take = true
				elseif same == bestSame && load[i] < bestLoad
					take = true
				elseif same == bestSame && load[i] == bestLoad && dist < bestDist
					take = true
				endif
				if take
					best = foe
					bestLoad = load[i]
					bestDist = dist
					bestSame = same
				endif
			endif
		endif
		i += 1
	endwhile
	return best
EndFunction

Function AssignSide(Actor[] side, int sideN, Actor[] foes, int[] load, int foeN)
	int i = 0
	while i < sideN
		Actor who = side[i]
		if who && !Fighting(who)
			Actor foe = PickOpen(who, foes, load, foeN)
			if Commit(who, foe)
				int slot = FoeSlot(foes, foeN, foe)
				if slot >= 0
					load[slot] = load[slot] + 1
				endif
			endif
		endif
		i += 1
	endwhile
EndFunction

bool Function Commit(Actor who, Actor foe)
	if !who || !foe || foe.IsDead() || foe.IsDisabled() || foe.IsBleedingOut()
		return false
	endif
	; Still on the road. Leave the march alone. Starting combat out here is
	; what dropped the package and left them standing.
	float dist = who.GetDistance(foe)
	if dist <= 0.0 || dist > 1800.0
		return false
	endif
	if who.IsInCombat() && who.GetCombatTarget() == foe
		return true
	endif
	SteelRaider(who)
	who.StartCombat(foe)
	if !foe.IsInCombat()
		foe.StartCombat(who)
	endif
	return true
EndFunction

ObjectReference Function RaidMarker()
	return Game.GetFormFromFile(0x00000940, "DynamicWarlords.esp") as ObjectReference
EndFunction
