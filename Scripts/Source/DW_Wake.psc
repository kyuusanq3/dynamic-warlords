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

int Function Wake(Actor garrison, bool isBoss, bool woman)
	if !garrison || garrison == keptFollower
		return 0
	endif
	if garrison.IsDead()
		garrison.Resurrect()
	endif
	garrison.Reset()
	garrison.MoveToMyEditorLocation()
	; Reset enables the actor and can rebuild the skeleton. Put that model
	; away again before SetRace or a head swap. HDT-SMP crashes if those run
	; while it is still walking the old body. A warlord still has to rise:
	; skipping her left fighters in the fort and no quest.
	bool safe = ModelIsDown(garrison)
	if !safe && !isBoss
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
		Faction raidFac = RaidFaction()
		if raidFac
			garrison.AddToFaction(raidFac)
		endif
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
		Utility.Wait(0.1)
	endif
	if !garrison || garrison.IsDisabled() || garrison.IsDead()
		if isBoss && wakingRaid && raidBoss == garrison
			raidBoss = None
		elseif isBoss && liveBoss == garrison
			liveBoss = None
		endif
		Debug.Trace("[DW] Wake enable failed.")
		return 0
	endif
	garrison.EvaluatePackage()
	if safe
		CorrectBeastBody(garrison)
	endif
	return 1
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
	Dismiss(RaidBossActor(false))
	Dismiss(RaidBossActor(true))
	DismissList(0x0000085B)
	DismissList(0x0000085C)
	raidBoss = None
	raidSpawned = false
	raidAttacking = false
EndFunction

Function Dismiss(Actor garrison)
	if garrison && garrison != keptFollower
		DropModel(garrison)
	endif
EndFunction

Function ClearFortCorpses()
	Actor player = Game.GetPlayer()
	if player
		ClearCorpses(player.GetParentCell())
	endif
	if allyBoss
		ClearCorpses(allyBoss.GetParentCell())
	endif
	if liveBoss
		ClearCorpses(liveBoss.GetParentCell())
	endif
EndFunction

Function ClearCorpses(Cell here)
	if !here
		return
	endif
	int refKind = 62
	int n = here.GetNumRefs(62)
	if n <= 0
		refKind = 43
		n = here.GetNumRefs(43)
	endif
	int i = 0
	while i < n
		Actor who = here.GetNthRef(i, refKind) as Actor
		if who && who != Game.GetPlayer() && who != allyBoss && who != keptFollower && who != liveBoss && who != raidBoss
			if who.IsDead() && !who.IsDisabled()
				ActorBase base = who.GetActorBase()
				if base && !base.IsEssential() && !base.IsUnique()
					DropModel(who)
				endif
			endif
		endif
		i += 1
	endwhile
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
	ScrubBeastList(0x0000085B)
	ScrubBeastList(0x0000085C)
	FormList bearers = BannerBearers()
	if bearers
		int i = 0
		while i < bearers.GetSize()
			ScrubBeast(bearers.GetAt(i) as Actor, true)
			i += 1
		endwhile
	endif
EndFunction
