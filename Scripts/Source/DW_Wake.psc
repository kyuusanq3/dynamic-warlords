Scriptname DW_Wake extends DW_Scale
{Enable, dismiss, and clean up garrison and raid actors.}

Function WakeActive()
	fighters += WakeMixed(WallEast, WallEastF, false)
	fighters += WakeMixed(WallWest, WallWestF, false)
	fighters += WakeMixed(YardFire, YardFireF, false)
	fighters += WakeMixed(YardChair, YardChairF, false)
	fighters += WakeMixed(HallBench, HallBenchF, false)
	fighters += WakeMixedReinforcements()
EndFunction

int Function WakeMixed(Actor male, Actor female, bool isBoss)
	bool woman = Utility.RandomInt(0, 1) == 1
	if isBoss && FemalesOnly
		woman = true
	endif
	Actor pick = male
	Actor other = female
	if woman
		pick = female
		other = male
	endif
	if !pick
		pick = other
		other = None
		woman = (pick == female)
	endif
	if pick == keptFollower && other && other != keptFollower
		Actor swap = pick
		pick = other
		other = swap
		woman = (pick == female)
	endif
	if other && other != keptFollower
		Dismiss(other)
		Utility.Wait(0.1)
	endif
	if !pick || pick == keptFollower
		return 0
	endif
	int woken = Wake(pick, isBoss, woman)
	if woken > 0
		Utility.Wait(0.15)
	endif
	return woken
EndFunction

int Function WakeMixedReinforcements()
	; 0..3 fill the keep out to five, with HallBench. 4..9 fill the outer
	; watch out to ten, with the walls and courtyard. Anything after that
	; is still outside.
	int woken = 0
	woken += WakeRange(0, 4)
	woken += WakeRange(4, 6)
	woken += WakeRange(10, ExtraWatch())
	return woken
EndFunction

int Function WakeRange(int start, int count)
	if count <= 0
		return 0
	endif
	FormList males = Game.GetFormFromFile(0x00000832, "DynamicWarlords.esp") as FormList
	FormList females = Game.GetFormFromFile(0x00000833, "DynamicWarlords.esp") as FormList
	if !males || !females
		Debug.Trace("[DW] reinforcement lists missing.")
		return 0
	endif
	int n = males.GetSize()
	if females.GetSize() < n
		n = females.GetSize()
	endif
	int i = start
	int end = start + count
	if i < 0
		i = 0
	endif
	if end > n
		end = n
	endif
	int woken = 0
	while i < end
		woken += WakeMixed(males.GetAt(i) as Actor, females.GetAt(i) as Actor, false)
		i += 1
	endwhile
	return woken
EndFunction

int Function Wake(Actor garrison, bool isBoss, bool woman, bool raidLine = false)
	if !garrison || garrison == keptFollower
		return 0
	endif
	; Already in the world. Tearing the skeleton down just to rebuild it is
	; what dropped the raid: the player was standing on the bodies, the model
	; never unloaded, and Wake gave up after the horn had already sounded.
	if !garrison.IsDead() && !garrison.IsDisabled() && garrison.Is3DLoaded()
		if isBoss && wakingRaid
			raidBoss = garrison
			HoldDown(garrison)
			if raidBossName != ""
				garrison.SetDisplayName(raidBossName, true)
			endif
			HoldRaidBoss(garrison)
		elseif isBoss
			liveBoss = garrison
			HoldDown(garrison)
		endif
		Debug.Trace("[DW] Wake kept a body that was already up.")
		return 1
	endif
	; A fresh corpse is still the skeleton HDT-SMP is stepping. Leave it.
	if garrison.IsDead() && garrison.Is3DLoaded()
		Debug.Trace("[DW] Wake skipped, corpse still loaded.")
		return 0
	endif
	; Resurrect and Reset rebuild the skeleton. HDT-SMP crashes if either
	; runs while it is still stepping the old body. DropModel leaves that
	; ragdoll alone. If it is still drawn, skip the actor and let a later
	; wake try once the model is gone.
	bool safe = ModelIsDown(garrison)
	if !safe
		if !garrison.IsDead() && !garrison.IsDisabled()
			if isBoss && wakingRaid
				raidBoss = garrison
				HoldDown(garrison)
				if raidBossName != ""
					garrison.SetDisplayName(raidBossName, true)
				endif
				HoldRaidBoss(garrison)
			elseif isBoss
				liveBoss = garrison
				HoldDown(garrison)
			endif
			Debug.Trace("[DW] Wake kept a body that was already up.")
			return 1
		endif
		Debug.Trace("[DW] Wake skipped, model still loaded.")
		return 0
	endif
	; Reset enables the body, and the race swap below disables it again.
	; Inside the loaded area that is a skeleton built and torn down while
	; HDT-SMP is still attaching to it, once per raider. A living actor that
	; is already disabled has nothing for Reset to restore.
	if garrison.IsDead() || !garrison.IsDisabled()
		if garrison.IsDead()
			garrison.Resurrect()
		endif
		garrison.Reset()
		; Reset enables the body. A raid warlord's base AI is very aggressive
		; out to 5000, so pin her before the waits below or she charges alone.
		if isBoss && wakingRaid
			HoldRaidBoss(garrison)
		endif
		; Let SMP finish taking the new skeleton before it is put away.
		int spins = 0
		while !garrison.IsDisabled() && !garrison.Is3DLoaded() && spins < 10
			Utility.Wait(0.1)
			spins += 1
		endwhile
		if garrison.Is3DLoaded()
			Utility.Wait(0.5)
		endif
	endif
	garrison.MoveToMyEditorLocation()
	; A save that already loaded the old line keeps those wilderness coords.
	; The plugin now places them on the midpoint; this covers the old save.
	if raidLine || (isBoss && wakingRaid)
		PullTowardFort(garrison)
	endif
	; Reset enables the actor and can rebuild the skeleton. Put that model
	; away again before SetRace or a head swap. A warlord still has to rise:
	; skipping her left fighters in the fort and no quest.
	safe = ModelIsDown(garrison)
	if !safe && !isBoss
		; Disable on a body that is still drawn is the setSkeletonsActive
		; crash. If they are already standing, the raid can use them.
		if !garrison.IsDead() && !garrison.IsDisabled()
			Debug.Trace("[DW] Wake kept a raider that was already up.")
			return 1
		endif
		Debug.Trace("[DW] Wake skipped, model still loaded.")
		return 0
	endif
	if safe
		Race forceRace = None
		if isBoss && wakingRaid
			forceRace = raidBossRace
		endif
		ApplyRace(garrison, isBoss, forceRace)
	elseif isBoss
		Debug.Trace("[DW] boss body stayed loaded. Keeping the current race.")
	endif
	ScaleActor(garrison, isBoss)
	if isBoss && wakingRaid
		raidBoss = garrison
		HoldDown(garrison)
		if raidBossName != ""
			garrison.SetDisplayName(raidBossName, true)
		endif
		; Faction is what starts the march. Leave it off until the line is up.
		HoldRaidBoss(garrison)
	elseif isBoss
		liveBoss = garrison
		bossName = RollName(woman, garrison.GetRace())
		HoldDown(garrison)
		if bossName != ""
			garrison.SetDisplayName(bossName, true)
		endif
	endif
	if safe
		ApplyHair(garrison, woman)
	endif
	RaiseModel(garrison)
	if garrison && garrison.IsDisabled()
		int spins = 0
		while garrison.IsDisabled() && spins < 20
			Utility.Wait(0.1)
			spins += 1
		endwhile
	endif
	if !garrison || garrison.IsDisabled() || garrison.IsDead()
		if isBoss && wakingRaid && raidBoss == garrison
			raidBoss = None
			raidBossHeld = false
			garrison.SetDontMove(false)
		elseif isBoss && liveBoss == garrison
			liveBoss = None
		endif
		Debug.Trace("[DW] Wake enable failed.")
		return 0
	endif
	; Enable restores the base AI. Pin again or the raid warlord marches
	; on the first package eval, while the line is still waking.
	if isBoss && wakingRaid && raidBoss == garrison
		HoldRaidBoss(garrison)
	endif
	garrison.EvaluatePackage()
	if safe
		CorrectBeastBody(garrison)
	endif
	return 1
EndFunction

; Old saves still hold the line that stood 5000 past the outer post, about
; 7000 from the fort marker. The new line is about 4000 out. Halve whatever
; gap is still longer than that, and keep their height so they stay on the ground.
Function PullTowardFort(Actor who)
	ObjectReference marker = Game.GetFormFromFile(0x00000940, "DynamicWarlords.esp") as ObjectReference
	if !who || !marker
		return
	endif
	; GetDistance is 0 while the body is still disabled, so measure from positions.
	float dx = who.GetPositionX() - marker.GetPositionX()
	float dy = who.GetPositionY() - marker.GetPositionY()
	if (dx * dx + dy * dy) < 30250000.0
		return
	endif
	who.SetPosition((who.GetPositionX() + marker.GetPositionX()) * 0.5, (who.GetPositionY() + marker.GetPositionY()) * 0.5, who.GetPositionZ())
EndFunction

; The march and the 5000 aggro radius used to send her into the fort while
; the line was still waking, and the garrison killed her before it formed.
; Unaggressive, out of the raid faction, and not allowed to path.
Function HoldRaidBoss(Actor who)
	if !who
		return
	endif
	raidBossHeld = true
	Faction raidFac = RaidFaction()
	if raidFac && who.IsInFaction(raidFac)
		who.RemoveFromFaction(raidFac)
	endif
	who.SetDontMove(true)
	who.SetActorValue("Aggression", 0)
	who.SetActorValue("Confidence", 4)
	who.SetActorValue("Assistance", 0)
	who.StopCombat()
	who.StopCombatAlarm()
EndFunction

; Faction, aggression, and movement come back together so she steps off with
; the raiders instead of ahead of them.
Function ReleaseRaidBoss()
	Actor who = raidBoss
	raidBossHeld = false
	if !who || who.IsDead() || who.IsDisabled()
		return
	endif
	who.SetDontMove(false)
	Faction raidFac = RaidFaction()
	if raidFac && !who.IsInFaction(raidFac)
		who.AddToFaction(raidFac)
	endif
	SteelRaider(who)
	who.StopCombat()
	who.StopCombatAlarm()
	who.EvaluatePackage()
	Debug.Trace("[DW] raid boss released into the line.")
EndFunction

; Brave archers quit after the first deaths. Foolhardy and very aggressive
; keep a fighter in the attack instead of waiting to be approached.
; Raiders do not assist. One fight was pulling the whole wave off the march
; and into a combat state that only played idle. Defenders still help.
Function SteelRaider(Actor who)
	if !who
		return
	endif
	who.SetActorValue("Aggression", 2)
	who.SetActorValue("Confidence", 4)
	Faction raidFac = RaidFaction()
	if raidFac && who.IsInFaction(raidFac)
		who.SetActorValue("Assistance", 0)
	else
		who.SetActorValue("Assistance", 2)
	endif
EndFunction

; Several EnableNoWait calls in one burst leave a couple of skeletons in a
; T-pose. Wait until this body is actually drawn, then force the default idle,
; before the next raider is reset.
Function SettleBody(Actor who)
	Actor player = Game.GetPlayer()
	if !who || who.IsDisabled() || who.IsDead() || !player
		return
	endif
	if player.GetDistance(who) > 12000.0
		return
	endif
	int spins = 0
	while !who.Is3DLoaded() && spins < 10
		Utility.Wait(0.1)
		spins += 1
	endwhile
	if who.Is3DLoaded()
		Debug.SendAnimationEvent(who, "IdleForceDefaultState")
		Utility.Wait(0.15)
	endif
EndFunction

Function DismissList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	int n = refs.GetSize()
	while i < n
		Dismiss(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function DismissGarrison()
	DismissFighters()
	Dismiss(BossRef)
	Dismiss(BossRefF)
EndFunction

Function DismissFighters()
	Dismiss(WallEast)
	Dismiss(WallWest)
	Dismiss(YardFire)
	Dismiss(YardChair)
	Dismiss(HallBench)
	Dismiss(WallEastF)
	Dismiss(WallWestF)
	Dismiss(YardFireF)
	Dismiss(YardChairF)
	Dismiss(HallBenchF)
	DismissList(0x00000832)
	DismissList(0x00000833)
EndFunction

Function DismissRaid()
	if raidBoss
		raidBoss.SetDontMove(false)
	endif
	raidBossHeld = false
	Dismiss(RaidBossActor(false))
	Dismiss(RaidBossActor(true))
	DeleteRaidMooks()
	raidBoss = None
	raidSpawned = false
	raidAttacking = false
	EaseDefenders()
EndFunction

; Spawned fresh for this raid, deleted when the raid ends. Delete marks the
; ref for cleanup; if the body is still a loaded ragdoll the engine finishes
; the removal once the cell detaches, so no corpse carries into the next raid.
Function DeleteRaidMooks()
	if !raidMooks
		return
	endif
	int i = 0
	while i < raidMooks.Length
		Actor who = raidMooks[i]
		if who
			if !who.IsDisabled()
				who.Disable(false)
			endif
			who.Delete()
		endif
		raidMooks[i] = None
		i += 1
	endwhile
	raidMooks = None
EndFunction

; Foolhardy was only for the raid. Brave again, and sheath anyone the fight
; left holding a weapon outside combat.
Function EaseDefenders()
	EaseDefender(allyBoss)
	EaseDefender(WallEast)
	EaseDefender(WallWest)
	EaseDefender(YardFire)
	EaseDefender(YardChair)
	EaseDefender(HallBench)
	EaseDefender(BossRef)
	EaseDefender(WallEastF)
	EaseDefender(WallWestF)
	EaseDefender(YardFireF)
	EaseDefender(YardChairF)
	EaseDefender(HallBenchF)
	EaseDefender(BossRefF)
	EaseDefenderList(0x00000832)
	EaseDefenderList(0x00000833)
	if !fortGuards
		return
	endif
	int i = 0
	while i < fortGuards.Length
		EaseDefender(fortGuards[i])
		i += 1
	endwhile
EndFunction

Function EaseDefenderList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		EaseDefender(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function EaseDefender(Actor who)
	if !who || who.IsDead() || who.IsDisabled()
		return
	endif
	who.SetActorValue("Confidence", 3)
	Actor foe = who.GetCombatTarget()
	if who.IsInCombat() && foe && !foe.IsDead() && !foe.IsDisabled() && !foe.IsBleedingOut()
		return
	endif
	who.StopCombat()
	who.StopCombatAlarm()
	SheathDrawn(who)
EndFunction

Function Dismiss(Actor garrison)
	if garrison && garrison != keptFollower
		DropModel(garrison)
	endif
EndFunction

bool Function IsFortGuard(Actor who)
	if !who || !fortGuards
		return false
	endif
	int i = 0
	while i < fortGuards.Length
		if fortGuards[i] == who
			return true
		endif
		i += 1
	endwhile
	return false
EndFunction

bool Function ClearFortCorpses()
	bool leftLoaded = false
	Actor player = Game.GetPlayer()
	if player
		leftLoaded = ClearCorpses(player.GetParentCell()) || leftLoaded
	endif
	if allyBoss
		leftLoaded = ClearCorpses(allyBoss.GetParentCell()) || leftLoaded
	endif
	if liveBoss
		leftLoaded = ClearCorpses(liveBoss.GetParentCell()) || leftLoaded
	endif
	return leftLoaded
EndFunction

bool Function ClearCorpses(Cell here)
	if !here
		return false
	endif
	int refKind = 62
	int n = here.GetNumRefs(62)
	if n <= 0
		refKind = 43
		n = here.GetNumRefs(43)
	endif
	bool leftLoaded = false
	int i = 0
	while i < n
		Actor who = here.GetNthRef(i, refKind) as Actor
		if who && who != Game.GetPlayer() && who != allyBoss && who != keptFollower && who != liveBoss && who != raidBoss && !IsFortGuard(who)
			if who.IsDead() && !who.IsDisabled()
				ActorBase base = who.GetActorBase()
				if base && !base.IsEssential() && !base.IsUnique()
					; The ragdoll is still the skeleton HDT-SMP is stepping.
					; Disable here frees those nodes mid-step. Try again once
					; the model has unloaded on its own.
					if who.Is3DLoaded()
						leftLoaded = true
					else
						DropModel(who)
					endif
				endif
			endif
		endif
		i += 1
	endwhile
	return leftLoaded
EndFunction

Function EnforceOneWarlord()
	Actor keep = None
	if alliance && raidSpawned && raidBoss && !raidBoss.IsDead() && !raidBoss.IsDisabled()
		keep = raidBoss
	elseif liveBoss && !liveBoss.IsDead() && !liveBoss.IsDisabled()
		keep = liveBoss
	elseif raidSpawned && raidBoss && !raidBoss.IsDead() && !raidBoss.IsDisabled()
		keep = raidBoss
	endif
	if !keep
		return
	endif
	DisableIfOther(BossRef, keep)
	DisableIfOther(BossRefF, keep)
	DisableIfOther(RaidBossActor(false), keep)
	DisableIfOther(RaidBossActor(true), keep)
EndFunction

Function DisableIfOther(Actor who, Actor keep)
	if !who || who == keep || who == keptFollower || who == allyBoss
		return
	endif
	if !who.IsDisabled() || who.Is3DLoaded()
		DropModel(who)
	endif
EndFunction

Function ScrubBeastRaces()
	ScrubBeast(WallEast)
	ScrubBeast(WallWest)
	ScrubBeast(YardFire)
	ScrubBeast(YardChair)
	ScrubBeast(HallBench)
	ScrubBeast(BossRef, true)
	ScrubBeast(WallEastF)
	ScrubBeast(WallWestF)
	ScrubBeast(YardFireF)
	ScrubBeast(YardChairF)
	ScrubBeast(HallBenchF)
	ScrubBeast(BossRefF, true)
	ScrubBeast(RaidBossActor(false), true)
	ScrubBeast(RaidBossActor(true), true)
	ScrubBeastList(0x00000832)
	ScrubBeastList(0x00000833)
	ScrubBeastArray(raidMooks)
	FormList bearers = BannerBearers()
	if bearers
		int i = 0
		while i < bearers.GetSize()
			ScrubBeast(bearers.GetAt(i) as Actor, true)
			i += 1
		endwhile
	endif
EndFunction

; The outfit is applied when the body first loads. A reload does not put it
; back, and SetOutfit of the outfit they already have does nothing. An empty
; outfit in between makes the second call add the pieces and equip them.
int Function Redress(Actor who)
	if !who || who.IsDead() || who.IsDisabled() || who == keptFollower || who == allyBoss
		return 0
	endif
	if IsSwornActor(who)
		return 0
	endif
	ActorBase leveled = who.GetLeveledActorBase()
	Outfit gear = None
	if leveled
		gear = leveled.GetOutfit()
	endif
	if !gear
		ActorBase base = who.GetActorBase()
		if base
			gear = base.GetOutfit()
		endif
	endif
	if !gear
		return 0
	endif
	Outfit empty = Game.GetFormFromFile(0x00000961, "DynamicWarlords.esp") as Outfit
	if !empty || empty == gear
		return 0
	endif
	who.SetOutfit(empty)
	who.SetOutfit(gear)
	return 1
EndFunction

int Function RedressArray(Actor[] refs)
	if !refs
		return 0
	endif
	int n = 0
	int i = 0
	while i < refs.Length
		n += Redress(refs[i])
		i += 1
	endwhile
	return n
EndFunction

int Function RedressList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return 0
	endif
	int n = 0
	int i = 0
	int count = refs.GetSize()
	while i < count
		n += Redress(refs.GetAt(i) as Actor)
		i += 1
	endwhile
	return n
EndFunction

Function RedressHostiles()
	int n = 0
	if raidSpawned
		n += Redress(raidBoss)
		n += RedressArray(raidMooks)
	endif
	if occupied && !alliance
		n += Redress(liveBoss)
		n += Redress(WallEast)
		n += Redress(WallWest)
		n += Redress(YardFire)
		n += Redress(YardChair)
		n += Redress(HallBench)
		n += Redress(WallEastF)
		n += Redress(WallWestF)
		n += Redress(YardFireF)
		n += Redress(YardChairF)
		n += Redress(HallBenchF)
		n += RedressList(0x00000832)
		n += RedressList(0x00000833)
	endif
	Debug.Trace("[DW] redressed " + n)
EndFunction
