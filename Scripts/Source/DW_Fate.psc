Scriptname DW_Fate extends DW_Siege
{Bleedout choice, alliance, and the raid that follows.}

bool resolvingFate

Function OnBossActivate(Actor who)
	if !who
		return
	endif
	; A living click must not stop her combat. That cancels the yield line.
	; A corpse still has to be cleared, or the raid stays open with nobody to judge.
	if fateOpen
		if who.IsDead()
			OnBossDown(who)
		endif
		return
	endif
	if who.IsBleedingOut()
		OnBossDown(who)
	endif
EndFunction

Function OnBossDown(Actor who)
	if !who || who == keptFollower
		return
	endif
	if fateOpen
		if who == raidBoss && who.IsDead()
			EndFateTalk(who)
			ReleaseMuster()
			RestoreCall()
			RepelRaid()
		elseif who == liveBoss && who.IsDead()
			fateOpen = false
			ReleaseMuster()
			RestoreCall()
			liveBoss = None
			occupied = false
			DismissGarrison()
			BeginWait("Boss died.")
		elseif who.IsBleedingOut() && (who == liveBoss || who == raidBoss)
			HoldForJudgment(who)
		endif
		return
	endif
	if downing
		return
	endif
	if alliance && who == allyBoss && who != raidBoss
		return
	endif
	bool raid = (who == raidBoss)
	if !raid && who != liveBoss
		return
	endif
	; Set this before anything that waits. ReleaseMuster moves actors, and a
	; second bleedout event during that wait was swearing the same boss twice.
	downing = true
	ReleaseMuster()
	who.SetNoBleedoutRecovery(true)
	who.StopCombat()
	if raid
		FinishRaid()
	else
		FinishHunt()
	endif
	Utility.Wait(1.2)
	if !who || who.IsDead()
		downing = false
		RestoreCall()
		if raid
			RepelRaid()
		else
			liveBoss = None
			occupied = false
			DismissGarrison()
			BeginWait("Boss died.")
		endif
		return
	endif
	if !OpenFateTalk(who)
		if raid
			ShowRaidFate(who)
		else
			ShowFortFate(who)
		endif
	endif
	downing = false
EndFunction

Function ShowRaidFate(Actor who)
	Message menu = RaidFateMenu()
	if !menu
		Debug.Notification("The fate menu is missing.")
		return
	endif
	fateOpen = true
	int choice = menu.Show()
	fateOpen = false
	if choice < 0
		return
	endif
	if choice == 0
		ResolveServitude(who, true)
	else
		ResolveSlay(who, true)
	endif
EndFunction

Function ShowFortFate(Actor who)
	Message menu = FateMenu()
	if !menu
		Debug.Notification("The fate menu is missing.")
		return
	endif
	fateOpen = true
	int choice = menu.Show()
	fateOpen = false
	if choice < 0
		return
	endif
	if choice == 0
		ResolveServitude(who, false)
	elseif choice == 1
		ResolveAlliance(who)
	else
		ResolveSlay(who, false)
	endif
EndFunction

bool Function OpenFateTalk(Actor who)
	Faction yield = YieldFaction()
	if !yield || !who
		return false
	endif
	if BanditFaction
		who.RemoveFromFaction(BanditFaction)
		who.SetFactionRank(BanditFaction, -1)
	endif
	; The raid boss is an enemy of the player through this faction. Dialogue
	; will not open on a hostile, same as the bandit rank above.
	Faction raiders = RaidFaction()
	if raiders
		who.RemoveFromFaction(raiders)
		who.SetFactionRank(raiders, -1)
	endif
	if !who.IsInFaction(yield)
		who.AddToFaction(yield)
	endif
	Actor player = Game.GetPlayer()
	if player
		who.SetRelationshipRank(player, 3)
		player.SetRelationshipRank(who, 3)
	endif
	HoldForJudgment(who)
	; The dialogue menu will not open while the player is still in the fight.
	QuietGarrison()
	; Mooks are deleted when the raid resolves, so leaving them quiet is enough.
	; Hired fort guards are not quieted: that sticks aggression 0 on them.
	if raidMooks
		int i = 0
		while i < raidMooks.Length
			Quiet(raidMooks[i])
			i += 1
		endwhile
	endif
	if player
		player.StopCombat()
	endif
	fateOpen = true
	; bossName during a raid is the ally, not the speaker.
	string name = who.GetDisplayName()
	if name == ""
		if who == raidBoss
			name = raidBossName
		else
			name = bossName
		endif
	endif
	string word = "them"
	ActorBase base = who.GetActorBase()
	if base && base.GetSex() == 1
		word = "her"
	elseif base
		word = "him"
	endif
	Debug.Notification(name + " yields. Speak to " + word + ".")
	return true
EndFunction

Function HoldForJudgment(Actor who)
	if !who
		return
	endif
	; Stay in bleedout. Healing her here stands her up before the player has
	; chosen, and a package change on the activate click cancels the line.
	HoldDown(who)
	who.AllowBleedoutDialogue(true)
	who.AllowPCDialogue(true)
	who.SetActorValue("Aggression", 0)
	who.SetActorValue("Assistance", 0)
	who.StopCombat()
	who.StopCombatAlarm()
EndFunction

Function EndFateTalk(Actor who)
	fateOpen = false
	Faction yield = YieldFaction()
	if yield && who && who.IsInFaction(yield)
		who.RemoveFromFaction(yield)
	endif
EndFunction

Function ChooseFate(Actor who, int kind)
	if !fateOpen || !who
		return
	endif
	if who != liveBoss && who != raidBoss
		return
	endif
	if kind == 2
		; "Hold this fort" is the garrison warlord. A beaten raider does not take it.
		if who != liveBoss || who == raidBoss
			return
		endif
		; Seal this before the fragment returns. FinishAllianceWork waits, and a tick
		; during that wait was starting the defeat quest on the allied warlord.
		SealAlliance(who)
		QueueFate(2, who)
		return
	endif
	bool raid = (who == raidBoss)
	if kind == 3
		EndFateTalk(who)
		if !raid
			FinishHunt()
		endif
		QueueFate(3, who)
	elseif kind == 1
		if !raid
			FinishHunt()
		endif
		QueueFate(1, who)
	endif
EndFunction

Function QueueFate(int kind, Actor who)
	pendingFate = kind
	pendingBoss = who
	RegisterForSingleUpdate(0.2)
EndFunction

Function RunPendingFate()
	if resolvingFate || pendingFate == 0
		return
	endif
	resolvingFate = true
	int kind = pendingFate
	Actor who = pendingBoss
	if kind == 2
		FinishAllianceWork()
	elseif who
		bool fromRaid = (who == raidBoss)
		if kind == 1
			if ResolveServitude(who, fromRaid)
				EndFateTalk(who)
			endif
		elseif kind == 3
			ResolveSlay(who, fromRaid)
		endif
	endif
	pendingFate = 0
	pendingBoss = None
	resolvingFate = false
EndFunction

bool Function ResolveServitude(Actor who, bool fromRaid)
	if !who
		return false
	endif
	string name = who.GetDisplayName()
	Actor sworn = SwearDominion(who)
	if !sworn
		if !plantedBanner || bannerCarried
			Debug.Notification("Plant your banner before she can swear.")
		else
			Debug.Notification("The oath fails.")
		endif
		return false
	endif
	if fromRaid
		RepelRaid()
	else
		DismissGarrison()
		liveBoss = None
		occupied = false
	endif
	RestoreCall()
	Debug.Notification(name + " accepts the Ring of Dominion.")
	if !fromRaid
		BeginWait("Servitude.")
	endif
	return true
EndFunction

Function ResolveAlliance(Actor who)
	SealAlliance(who)
	FinishAllianceWork()
EndFunction

Function SealAlliance(Actor who)
	if !who
		return
	endif
	Faction vendors = ContractVendorFaction()
	if vendors && allyBoss && allyBoss != who
		allyBoss.RemoveFromFaction(vendors)
	endif
	EndFateTalk(who)
	FinishHunt()
	allyBoss = who
	liveBoss = None
	allyName = bossName
	if allyName == ""
		allyName = who.GetDisplayName()
	endif
	alliance = true
	occupied = true
	hires = 0
	raidSpawned = false
	raidAttacking = false
	raidAtGameTime = Utility.GetCurrentGameTime() + RespawnDays
	raidMooks = None
	Debug.Notification(allyName + " holds the fort for you.")
EndFunction

Function FinishAllianceWork()
	if !alliance || !allyBoss
		return
	endif
	Actor who = allyBoss
	who.SetNoBleedoutRecovery(false)
	who.AllowBleedoutDialogue(false)
	Heal(who)
	if who.IsBleedingOut()
		Heal(who)
	endif
	MakePeaceful(who, false)
	ActorBase base = who.GetActorBase()
	if base
		base.SetEssential(false)
		base.SetProtected(false)
	endif
	PacifyGarrison()
	DismissOtherGarrison()
	KeepAllies()
	Faction vendors = ContractVendorFaction()
	if vendors && !who.IsInFaction(vendors)
		who.AddToFaction(vendors)
	endif
	ReleaseMuster()
	if !ClearFortCorpses()
		corpsesCleared = true
	endif
	int posted = FillFortGuards()
	RestoreCall()
	Note("alliance with " + allyName + ". guards " + posted + ". raid in " + (RespawnDays * 24.0) + "h.")
EndFunction

Function DismissOtherGarrison()
	DismissOther(WallEast)
	DismissOther(WallWest)
	DismissOther(YardFire)
	DismissOther(YardChair)
	DismissOther(HallBench)
	DismissOther(BossRef)
	DismissOther(WallEastF)
	DismissOther(WallWestF)
	DismissOther(YardFireF)
	DismissOther(YardChairF)
	DismissOther(HallBenchF)
	DismissOther(BossRefF)
	DismissOtherList(0x00000832)
	DismissOtherList(0x00000833)
EndFunction

Function DismissOtherList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		DismissOther(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function DismissOther(Actor who)
	if !who || who == allyBoss || who == keptFollower
		return
	endif
	Dismiss(who)
EndFunction

Function ResolveSlay(Actor who, bool fromRaid)
	ReleaseMuster()
	string name = who.GetDisplayName()
	ExecuteVictim(who)
	if fromRaid
		RepelRaid()
	else
		DismissGarrison()
		liveBoss = None
		occupied = false
	endif
	RestoreCall()
	Debug.Notification("You execute " + name + ".")
	if !fromRaid
		BeginWait("Executed.")
	endif
EndFunction

Function MaintainAlliance()
	; Saved before the waits in KeepAllies. A raid ending during those waits
	; used to clear allyBoss, and the resume then read that as her death.
	Actor ally = allyBoss
	KeepAllies()
	if !alliance || downing || fateOpen || pendingFate != 0
		return
	endif
	if !ally
		Debug.Trace("[DW] alliance has no champion.")
		return
	endif
	if ally.IsDead()
		Note("The fort's champion has fallen.")
		EndAlliance()
		BeginWait("Ally slain.")
		return
	endif
	; An alliance saved before the shop existed never got this faction.
	Faction vendors = ContractVendorFaction()
	if vendors && !ally.IsInFaction(vendors)
		ally.AddToFaction(vendors)
	endif
	; A spawn that aborted used to leave this set, and every later tick
	; refused to start another raid. A live spawn holds the lock itself.
	if spawning
		float held = Utility.GetCurrentRealTime() - spawnStarted
		; Real time restarts at each load, so a lock from a save reads negative.
		if spawnStarted > 0.0 && held >= 0.0 && held < 300.0
			return
		endif
		spawning = false
		Debug.Trace("[DW] raid spawn lock cleared.")
	endif
	; Before the upkeep below, which can take a while on a busy VM.
	if !raidSpawned && Utility.GetCurrentGameTime() + 0.002 >= raidAtGameTime
		SpawnRaid()
		return
	endif
	; No pre-styling between raids. The mook rank is spawned fresh in
	; SpawnRaid and deleted in DismissRaid, so there is nothing to stow.
	Actor player = Game.GetPlayer()
	bool playerAtFort = player && IsFortLocation(player.GetCurrentLocation())
	if playerAtFort
		if !corpsesCleared && !ClearFortCorpses()
			corpsesCleared = true
		endif
	else
		corpsesCleared = false
	endif
	; Guards saved before the looks list keep a head from the wrong race.
	; Replace them once the player has left the fort.
	if guardLooks < 1 && !playerAtFort
		DismissFortGuards()
		if FillFortGuards() > 0
			guardLooks = 1
		endif
	elseif !fortGuards
		FillFortGuards()
	else
		KeepFortGuards()
	endif
	; The line that sandboxed in the tundra never came in, so it never
	; died, and the next raid waited on it forever.
	if raidSpawned && RaidBossIsLost(raidBoss)
		Debug.Trace("[DW] raid boss still in the field. Clearing the raid.")
		DismissRaid()
	endif
	if raidSpawned && (!raidBoss || raidBoss.IsDead() || raidBoss.IsDisabled())
		if raidBoss && raidBoss.IsBleedingOut()
			OnBossDown(raidBoss)
			return
		endif
		if raidBoss && raidBoss.IsDead()
			FinishRaid()
			RestoreCall()
			RepelRaid()
			return
		endif
		DismissRaid()
	endif
	if !raidSpawned
		if Utility.GetCurrentGameTime() + 0.002 >= raidAtGameTime
			SpawnRaid()
		endif
		return
	endif
	if raidBoss && raidBoss.IsBleedingOut()
		OnBossDown(raidBoss)
		return
	endif
	CalmFortFriends()
	TryBeginRaid()
	if !raidAttacking && (PlayerNearFort() || RaidAtFort())
		BeginRaidAttack()
	elseif raidAttacking
		PressRaid()
	endif
EndFunction
