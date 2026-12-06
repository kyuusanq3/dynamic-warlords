Scriptname DW_Fate extends DW_Wake
{Bleedout choice, alliance, and the raid that follows.}

bool resolvingFate
float calmedAt

Function OnBossActivate(Actor who)
	if !who || fateOpen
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
		if who == liveBoss && who.IsDead()
			fateOpen = false
			ReleaseMuster()
			RestoreCall()
			liveBoss = None
			occupied = false
			DismissGarrison()
			BeginWait("Boss died.")
		elseif who == liveBoss && who.IsBleedingOut()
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
	if raid
		ShowRaidFate(who)
	elseif !OpenFateTalk(who)
		ShowFortFate(who)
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
	if player
		player.StopCombat()
	endif
	fateOpen = true
	string name = bossName
	if name == ""
		name = who.GetDisplayName()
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

Function ChooseAlliance(Actor who)
	if !fateOpen || !who || who != liveBoss
		return
	endif
	; Seal this before the fragment returns. FinishAllianceWork waits, and a tick
	; during that wait was starting the defeat quest on the allied warlord.
	SealAlliance(who)
	QueueFate(2, who)
EndFunction

Function ChooseServitude(Actor who)
	if !fateOpen || !who || who != liveBoss
		return
	endif
	FinishHunt()
	QueueFate(1, who)
EndFunction

Function ChooseSlay(Actor who)
	if !fateOpen || !who || who != liveBoss
		return
	endif
	EndFateTalk(who)
	FinishHunt()
	QueueFate(3, who)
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
		if kind == 1
			if ResolveServitude(who, false)
				EndFateTalk(who)
			endif
		elseif kind == 3
			ResolveSlay(who, false)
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

Function Recruit(Actor who)
	Actor follower = who.PlaceActorAtMe(who.GetActorBase())
	if follower && follower != who
		if ModelIsDown(follower)
			if !follower.Is3DLoaded()
				ApplyRace(follower, true)
			endif
			if follower.IsDead() && !follower.Is3DLoaded()
				follower.Resurrect()
			endif
		endif
		string name = who.GetDisplayName()
		if name != ""
			follower.SetDisplayName(name, true)
		endif
		follower.SetNoBleedoutRecovery(false)
		Heal(follower)
		who.SetNoBleedoutRecovery(false)
		DropModel(who)
		RaiseModel(follower)
	else
		follower = who
		follower.SetNoBleedoutRecovery(false)
		Heal(follower)
	endif
	MakePeaceful(follower, true)
	keptFollower = follower
EndFunction

Function MakePeaceful(Actor who, bool follower)
	if !who
		return
	endif
	who.SetNoBleedoutRecovery(false)
	Heal(who)
	BindAlly(who, follower)
	who.StopCombat()
	who.StopCombatAlarm()
	ActorBase base = who.GetActorBase()
	if follower
		Faction followers = FollowerFaction()
		if followers
			who.AddToFaction(followers)
		endif
		who.SetPlayerTeammate(true, true)
		if base
			base.SetEssential(SwornEssential)
			base.SetProtected(false)
		endif
	endif
	who.EvaluatePackage()
EndFunction

Function PacifyGarrison()
	Pacify(WallEast)
	Pacify(WallWest)
	Pacify(YardFire)
	Pacify(YardChair)
	Pacify(HallBench)
	Pacify(BossRef)
	Pacify(WallEastF)
	Pacify(WallWestF)
	Pacify(YardFireF)
	Pacify(YardChairF)
	Pacify(HallBenchF)
	Pacify(BossRefF)
	PacifyList(0x00000832)
	PacifyList(0x00000833)
EndFunction

Function PacifyList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		Pacify(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function Pacify(Actor who)
	if !who || who.IsDisabled() || who.IsDead() || who == keptFollower
		return
	endif
	MakePeaceful(who, false)
EndFunction

Function BindAlly(Actor who, bool follower)
	if !who
		return
	endif
	if BanditFaction
		who.RemoveFromFaction(BanditFaction)
		who.SetFactionRank(BanditFaction, -1)
	endif
	Faction raidFac = RaidFaction()
	if raidFac && who.IsInFaction(raidFac)
		who.RemoveFromFaction(raidFac)
		who.SetFactionRank(raidFac, -1)
		who.EvaluatePackage()
	endif
	Faction allies = AllyFaction()
	if allies && !who.IsInFaction(allies)
		who.AddToFaction(allies)
	endif
	Actor player = Game.GetPlayer()
	if player
		who.SetRelationshipRank(player, 4)
	endif
	if follower
		return
	endif
	; Aggressive, not very aggressive: fight enemies, not neutrals.
	who.SetActorValue("Aggression", 1)
	who.SetActorValue("Assistance", 2)
	if allyBoss && who != allyBoss && !allyBoss.IsDead() && !allyBoss.IsDisabled()
		who.SetRelationshipRank(allyBoss, 4)
		allyBoss.SetRelationshipRank(who, 4)
	endif
EndFunction

Function QuietGarrison()
	Quiet(WallEast)
	Quiet(WallWest)
	Quiet(YardFire)
	Quiet(YardChair)
	Quiet(HallBench)
	Quiet(BossRef)
	Quiet(WallEastF)
	Quiet(WallWestF)
	Quiet(YardFireF)
	Quiet(YardChairF)
	Quiet(HallBenchF)
	Quiet(BossRefF)
	QuietList(0x00000832)
	QuietList(0x00000833)
EndFunction

Function QuietList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		Quiet(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function Quiet(Actor who)
	if !who || who.IsDisabled() || who.IsDead() || who == keptFollower
		return
	endif
	who.SetActorValue("Aggression", 0)
	who.SetActorValue("Assistance", 0)
	who.StopCombat()
	who.StopCombatAlarm()
EndFunction

Function KeepAllies()
	KeepAlly(WallEast)
	KeepAlly(WallWest)
	KeepAlly(YardFire)
	KeepAlly(YardChair)
	KeepAlly(HallBench)
	KeepAlly(BossRef)
	KeepAlly(WallEastF)
	KeepAlly(WallWestF)
	KeepAlly(YardFireF)
	KeepAlly(YardChairF)
	KeepAlly(HallBenchF)
	KeepAlly(BossRefF)
	KeepAllyList(0x00000832)
	KeepAllyList(0x00000833)
EndFunction

Function KeepAllyList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		KeepAlly(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function KeepAlly(Actor who)
	if !who || who.IsDisabled() || who.IsDead() || who == keptFollower
		return
	endif
	BindAlly(who, false)
	who.IgnoreFriendlyHits(true)
	StopFriendlyFight(who)
EndFunction

bool Function IsFriendlyToFort(Actor who)
	if !who || who == Game.GetPlayer()
		return false
	endif
	if who.IsPlayerTeammate() || who == allyBoss || who == keptFollower
		return true
	endif
	if InFaction(who, FollowerFaction()) || InFaction(who, PotentialFollowerFaction())
		return true
	endif
	if InFaction(who, SwornFaction()) || InFaction(who, MusterFaction())
		return true
	endif
	if InFaction(who, AllyFaction()) || InFaction(who, GuardFaction())
		return true
	endif
	return false
EndFunction

bool Function InFaction(Actor who, Faction group)
	if !who || !group
		return false
	endif
	return who.GetFactionRank(group) >= 0
EndFunction

Function StopFriendlyFight(Actor who)
	if !who || who.IsDead() || who.IsDisabled()
		return
	endif
	Actor target = who.GetCombatTarget()
	if !target || !IsFriendlyToFort(target)
		return
	endif
	who.StopCombat()
	who.StopCombatAlarm()
	if target.GetCombatTarget() == who
		target.StopCombat()
		target.StopCombatAlarm()
	endif
	if who.GetRelationshipRank(target) < 3
		who.SetRelationshipRank(target, 3)
	endif
	if target.GetRelationshipRank(who) < 3
		target.SetRelationshipRank(who, 3)
	endif
	Debug.Trace("[DW] broke up a fight with " + target.GetDisplayName())
EndFunction

Function EnsureFortGuardSlots()
	if !fortGuards || fortGuards.Length < 15
		fortGuards = new Actor[15]
	endif
	if !guardRoles || guardRoles.Length < 15
		guardRoles = new int[15]
	endif
	if !guardAnchors || guardAnchors.Length < 15
		guardAnchors = new ObjectReference[15]
	endif
EndFunction

bool Function AssignGuardSlots()
	FormList highOut = GuardPosts(0)
	FormList lowOut = GuardPosts(1)
	FormList highKeep = GuardPosts(2)
	FormList lowKeep = GuardPosts(3)
	if !highOut || highOut.GetSize() < 6
		return false
	endif
	if !lowOut || lowOut.GetSize() < 4
		return false
	endif
	if !highKeep || highKeep.GetSize() < 1
		return false
	endif
	if !lowKeep || lowKeep.GetSize() < 4
		return false
	endif
	int[] order = new int[6]
	int i = 0
	while i < 6
		order[i] = i
		i += 1
	endwhile
	i = 5
	while i > 0
		int j = Utility.RandomInt(0, i)
		int swap = order[i]
		order[i] = order[j]
		order[j] = swap
		i -= 1
	endwhile
	; Outside: 3 archers and 1 mage on high posts, 6 warriors on the rest.
	int slot = 0
	int r = 0
	while r < 3
		guardRoles[slot] = 1
		guardAnchors[slot] = highOut.GetAt(order[r]) as ObjectReference
		slot += 1
		r += 1
	endwhile
	guardRoles[slot] = 2
	guardAnchors[slot] = highOut.GetAt(order[3]) as ObjectReference
	slot += 1
	int w = 4
	while w < 6
		guardRoles[slot] = 0
		guardAnchors[slot] = highOut.GetAt(order[w]) as ObjectReference
		slot += 1
		w += 1
	endwhile
	int low = 0
	while low < 4
		guardRoles[slot] = 0
		guardAnchors[slot] = lowOut.GetAt(low) as ObjectReference
		slot += 1
		low += 1
	endwhile
	; Inside: the archer takes the upper hall. The mage and 3 warriors stay low.
	guardRoles[slot] = 1
	guardAnchors[slot] = highKeep.GetAt(0) as ObjectReference
	slot += 1
	guardRoles[slot] = 2
	guardAnchors[slot] = lowKeep.GetAt(0) as ObjectReference
	slot += 1
	int k = 1
	while k < 4
		guardRoles[slot] = 0
		guardAnchors[slot] = lowKeep.GetAt(k) as ObjectReference
		slot += 1
		k += 1
	endwhile
	return guardAnchors[14] != None
EndFunction

int Function FillFortGuards()
	EnsureFortGuardSlots()
	if !guardAnchors[14]
		if !AssignGuardSlots()
			Debug.Trace("[DW] guard posts missing.")
			return 0
		endif
	endif
	int posted = 0
	int i = 0
	while i < 15
		if GuardSlotOpen(i)
			if SpawnFortGuard(i)
				posted += 1
			endif
		else
			posted += 1
		endif
		i += 1
	endwhile
	Debug.Trace("[DW] fort guards " + posted)
	if posted > 0
		guardLooks = 1
	endif
	return posted
EndFunction

bool Function GuardSlotOpen(int slot)
	Actor who = fortGuards[slot]
	if !who
		return true
	endif
	if !who.IsDead() && !who.IsDisabled()
		return false
	endif
	if who.IsDead() && who.Is3DLoaded()
		return false
	endif
	SafeDelete(who)
	fortGuards[slot] = None
	return true
EndFunction

bool Function SpawnFortGuard(int slot)
	ObjectReference anchor = guardAnchors[slot]
	if !anchor
		return false
	endif
	ActorBase base = GuardBase(guardRoles[slot], false)
	if !base
		Debug.Trace("[DW] fort guard base missing for slot " + slot)
		return false
	endif
	Actor guard = anchor.PlaceAtMe(base, 1, true, true) as Actor
	if !guard
		Debug.Trace("[DW] fort guard place failed for slot " + slot)
		return false
	endif
	; AllyFaction is an enemy of bandits. A guard who still wears that faction
	; is a legal target for any follower we just made an ally.
	DropBandit(guard)
	Faction guards = GuardFaction()
	if guards
		if !guard.IsInFaction(guards)
			guard.AddToFaction(guards)
		endif
		guard.SetFactionRank(guards, 1)
	endif
	Keyword link = GuardLinkKeyword()
	if link
		PO3_SKSEFunctions.SetLinkedRef(guard, anchor, link)
	endif
	RaiseModel(guard)
	if guard.IsDisabled() || guard.IsDead()
		SafeDelete(guard)
		Debug.Trace("[DW] fort guard enable failed for slot " + slot)
		return false
	endif
	fortGuards[slot] = guard
	guard.IgnoreFriendlyHits(true)
	guard.EvaluatePackage()
	return true
EndFunction

Function DismissFortGuards()
	if fortGuards
		int i = 0
		while i < fortGuards.Length
			Actor who = fortGuards[i]
			if who
				SafeDelete(who)
			endif
			fortGuards[i] = None
			i += 1
		endwhile
	endif
	fortGuards = None
	guardRoles = None
	guardAnchors = None
EndFunction

Function KeepFortGuards()
	if !fortGuards
		return
	endif
	Actor player = Game.GetPlayer()
	bool playerHere = player && IsFortLocation(player.GetCurrentLocation())
	int i = 0
	while i < fortGuards.Length
		Actor who = fortGuards[i]
		bool leaveBody = who && who.IsDead() && who.Is3DLoaded()
		if who && !leaveBody && (who.IsDead() || who.IsDisabled())
			SafeDelete(who)
			fortGuards[i] = None
		elseif who && !leaveBody
			StopFriendlyFight(who)
			if !playerHere && !who.IsInCombat() && guardAnchors && guardAnchors[i]
				if who.GetDistance(guardAnchors[i]) > 2000.0
					who.MoveTo(guardAnchors[i])
				endif
			endif
		endif
		i += 1
	endwhile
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

Function EndAlliance()
	ReleasePartyFriends()
	Faction vendors = ContractVendorFaction()
	if vendors && allyBoss
		allyBoss.RemoveFromFaction(vendors)
	endif
	AbortRaid()
	alliance = false
	DismissFortGuards()
	DismissRaid()
	DismissGarrison()
	allyBoss = None
	occupied = false
	corpsesCleared = false
EndFunction

; The guard faction already calls follower factions allies. The follower still
; shoots first, because that reaction is not on their side. Friend the people
; actually following the player before the raid draws weapons.
; The full pass is thousands of native calls. Run every tick it held the
; poll for a minute or more, and the raid timer waited behind it.
Function CalmFortFriends(bool force = false)
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	float now = Utility.GetCurrentRealTime()
	if !force && calmedAt > 0.0 && now >= calmedAt && now - calmedAt < 30.0
		StopPartyFights()
		return
	endif
	calmedAt = now
	DropBanditFromDefenders()
	WalkParty(player, false)
	PO3_SKSEFunctions.ClearCachedFactionFightReactions()
EndFunction

Function StopPartyFights()
	Actor[] party = PO3_SKSEFunctions.GetPlayerFollowers()
	if !party
		return
	endif
	int i = 0
	while i < party.Length
		StopFriendlyFight(party[i])
		i += 1
	endwhile
EndFunction

Function ReleasePartyFriends()
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	WalkParty(player, true)
EndFunction

Function WalkParty(Actor player, bool release)
	Actor[] friends = new Actor[64]
	int f = 0
	Cell[] cells = new Cell[6]
	int n = 0
	n = PushCell(cells, n, player.GetParentCell())
	n = PushCell(cells, n, CellOf(allyBoss))
	n = PushCell(cells, n, CellOf(WallEast))
	n = PushCell(cells, n, CellOf(HallBench))
	n = PushCell(cells, n, CellOf(YardFire))
	Faction followers = FollowerFaction()
	int c = 0
	while c < n
		f = GatherPartyCell(friends, f, cells[c], player, followers)
		c += 1
	endwhile
	Actor[] party = PO3_SKSEFunctions.GetPlayerFollowers()
	if party
		int i = 0
		while i < party.Length
			Actor who = party[i]
			if who && who != player && !who.IsDead() && !who.IsDisabled()
				f = PushFriend(friends, f, who)
			endif
			i += 1
		endwhile
	endif
	if release
		int r = 0
		while r < f
			ReleaseFriend(friends[r])
			r += 1
		endwhile
		return
	endif
	f = GatherSworn(friends, f)
	Actor[] defenders = GatherDefenders(player)
	int k = 0
	while k < f
		BefriendDefenders(friends[k], defenders)
		k += 1
	endwhile
EndFunction

int Function PushFriend(Actor[] friends, int f, Actor who)
	if !who || f >= friends.Length || friends.Find(who) >= 0
		return f
	endif
	friends[f] = who
	return f + 1
EndFunction

; Sworn warlords are not followers, so the party walk never reached them.
; Their faction is already an ally of the guards; this gives each one the
; same rank and stops a fight they have already started.
int Function GatherSworn(Actor[] friends, int f)
	Actor[] roster = GetBannerRoster()
	if roster
		int i = 0
		while i < roster.Length
			f = PushSworn(friends, f, roster[i])
			i += 1
		endwhile
	endif
	FormList active = ActiveMuster()
	if active
		int j = 0
		while j < active.GetSize()
			f = PushSworn(friends, f, active.GetAt(j) as Actor)
			j += 1
		endwhile
	endif
	return f
EndFunction

int Function PushSworn(Actor[] friends, int f, Actor who)
	if !who || who.IsDead() || who.IsDisabled() || !IsSwornActor(who)
		return f
	endif
	DropBandit(who)
	return PushFriend(friends, f, who)
EndFunction

Function DropBanditFromDefenders()
	DropBandit(allyBoss)
	DropBandit(WallEast)
	DropBandit(WallWest)
	DropBandit(YardFire)
	DropBandit(YardChair)
	DropBandit(HallBench)
	DropBandit(BossRef)
	DropBandit(WallEastF)
	DropBandit(WallWestF)
	DropBandit(YardFireF)
	DropBandit(YardChairF)
	DropBandit(HallBenchF)
	DropBandit(BossRefF)
	DropBanditList(0x00000832)
	DropBanditList(0x00000833)
	if !fortGuards
		return
	endif
	int i = 0
	while i < fortGuards.Length
		DropBandit(fortGuards[i])
		i += 1
	endwhile
EndFunction

Function DropBanditList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		DropBandit(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function DropBandit(Actor who)
	if !who || !BanditFaction || !who.IsInFaction(BanditFaction)
		return
	endif
	who.RemoveFromFaction(BanditFaction)
	who.SetFactionRank(BanditFaction, -1)
EndFunction

int Function GatherPartyCell(Actor[] friends, int f, Cell here, Actor player, Faction followers)
	if !here || !player
		return f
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
		if IsPartyMember(who, player, followers)
			f = PushFriend(friends, f, who)
		endif
		i += 1
	endwhile
	return f
EndFunction

Function ReleaseFriend(Actor friend)
	if !friend || friend == allyBoss || InFaction(friend, SwornFaction())
		return
	endif
	Faction allies = AllyFaction()
	if allies && friend.IsInFaction(allies)
		friend.RemoveFromFaction(allies)
	endif
	friend.IgnoreFriendlyHits(false)
EndFunction

Function BefriendDefenders(Actor friend, Actor[] defenders)
	if !friend
		return
	endif
	Faction allies = AllyFaction()
	if allies && !friend.IsInFaction(allies)
		friend.AddToFaction(allies)
	endif
	friend.IgnoreFriendlyHits(true)
	if defenders
		int i = 0
		while i < defenders.Length && defenders[i]
			Befriend(friend, defenders[i])
			i += 1
		endwhile
	endif
	Actor aimed = friend.GetCombatTarget()
	if aimed && (IsFortDefender(aimed) || IsFriendlyToFort(aimed))
		friend.StopCombat()
		friend.StopCombatAlarm()
		if aimed.GetCombatTarget() == friend
			aimed.StopCombat()
			aimed.StopCombatAlarm()
		endif
	endif
EndFunction

; Built once per pass. Every friend used to walk these cells on its own.
Actor[] Function GatherDefenders(Actor player)
	Actor[] found = new Actor[128]
	int n = 0
	n = PushDefender(found, n, allyBoss)
	n = PushDefender(found, n, WallEast)
	n = PushDefender(found, n, WallWest)
	n = PushDefender(found, n, YardFire)
	n = PushDefender(found, n, YardChair)
	n = PushDefender(found, n, HallBench)
	n = PushDefender(found, n, BossRef)
	n = PushDefender(found, n, WallEastF)
	n = PushDefender(found, n, WallWestF)
	n = PushDefender(found, n, YardFireF)
	n = PushDefender(found, n, YardChairF)
	n = PushDefender(found, n, HallBenchF)
	n = PushDefender(found, n, BossRefF)
	n = PushDefenderList(found, n, 0x00000832)
	n = PushDefenderList(found, n, 0x00000833)
	if fortGuards
		int g = 0
		while g < fortGuards.Length
			n = PushDefender(found, n, fortGuards[g])
			g += 1
		endwhile
	endif
	Cell[] cells = new Cell[4]
	int cn = 0
	cn = PushCell(cells, cn, CellOf(WallEast))
	cn = PushCell(cells, cn, CellOf(HallBench))
	cn = PushCell(cells, cn, CellOf(YardFire))
	if player
		cn = PushCell(cells, cn, player.GetParentCell())
	endif
	int c = 0
	while c < cn
		n = PushDefendersIn(found, n, cells[c])
		c += 1
	endwhile
	return found
EndFunction

int Function PushDefendersIn(Actor[] found, int n, Cell here)
	if !here
		return n
	endif
	int refKind = 62
	int count = here.GetNumRefs(62)
	if count <= 0
		refKind = 43
		count = here.GetNumRefs(43)
	endif
	int i = 0
	while i < count && n < found.Length
		Actor who = here.GetNthRef(i, refKind) as Actor
		if who && found.Find(who) < 0 && IsFortDefender(who)
			n = PushDefender(found, n, who)
		endif
		i += 1
	endwhile
	return n
EndFunction

int Function PushDefenderList(Actor[] found, int n, int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return n
	endif
	int i = 0
	while i < refs.GetSize()
		n = PushDefender(found, n, refs.GetAt(i) as Actor)
		i += 1
	endwhile
	return n
EndFunction

int Function PushDefender(Actor[] found, int n, Actor who)
	if !who || n >= found.Length || found.Find(who) >= 0 || who.IsDead() || who.IsDisabled()
		return n
	endif
	Faction raidFac = RaidFaction()
	if raidFac && who.IsInFaction(raidFac)
		return n
	endif
	who.IgnoreFriendlyHits(true)
	found[n] = who
	return n + 1
EndFunction

bool Function IsFortDefender(Actor who)
	if !who || who.IsDead() || who.IsDisabled() || who.IsPlayerTeammate()
		return false
	endif
	Faction raidFac = RaidFaction()
	if raidFac && who.IsInFaction(raidFac)
		return false
	endif
	if who == allyBoss
		return true
	endif
	Faction guards = GuardFaction()
	if guards && who.IsInFaction(guards)
		return true
	endif
	Faction allies = AllyFaction()
	if allies && who.IsInFaction(allies)
		return true
	endif
	return false
EndFunction

; Guards come from GatherDefenders, already alive and out of the raid.
Function Befriend(Actor friend, Actor guard)
	if !friend || !guard || friend == guard
		return
	endif
	if friend.GetRelationshipRank(guard) < 4
		friend.SetRelationshipRank(guard, 4)
	endif
	if guard.GetRelationshipRank(friend) < 4
		guard.SetRelationshipRank(friend, 4)
	endif
	if friend.GetCombatTarget() == guard
		friend.StopCombat()
		friend.StopCombatAlarm()
	endif
	if guard.GetCombatTarget() == friend
		guard.StopCombat()
		guard.StopCombatAlarm()
	endif
EndFunction

; The raid is beaten. The ally stays, and the next raid waits.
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
	Debug.Notification("War horns sound beyond the walls.")
	bool woman = FemalesOnly
	if !FemalesOnly
		woman = Utility.RandomInt(0, 1) == 1
	endif
	int savedTrait = bossTrait
	string savedName = bossName
	; The raid warlord is Nord, same as the fort warlord.
	raidBossRace = NordRace()
	raidBossName = RollName(woman, raidBossRace)
	int raidTrait = bossTrait
	bossName = savedName
	raidBossTrait = raidTrait
	raidTraitKnown = true
	bossTrait = raidTrait
	; The boss first. Each raider takes seconds to wake, and the whole line
	; used to finish before anything showed, minutes on a busy VM.
	wakingRaid = true
	Actor boss = RaidBossActor(woman)
	Dismiss(RaidBossActor(!woman))
	Wake(boss, true, woman)
	wakingRaid = false
	bossTrait = savedTrait
	raidSpawned = true
	raidSpawnedAt = Utility.GetCurrentGameTime()
	EnforceOneWarlord()
	Debug.Trace("[DW] raid: boss up after " + (Utility.GetCurrentRealTime() - spawnStarted) + "s")
	int count = (6 + occupationRank + PartySize()) * 2
	if count < 12
		count = 12
	endif
	WakeRaidMooks(count)
	Debug.Trace("[DW] raid spawned " + count + " raiders in " + (Utility.GetCurrentRealTime() - spawnStarted) + "s")
	spawning = false
	spawnStarted = 0.0
	TryBeginRaid()
	BeginRaidAttack()
EndFunction

Function WakeRaidMooks(int count)
	FormList males = Game.GetFormFromFile(0x0000085B, "DynamicWarlords.esp") as FormList
	FormList females = Game.GetFormFromFile(0x0000085C, "DynamicWarlords.esp") as FormList
	if !males || !females
		return
	endif
	int n = males.GetSize()
	if females.GetSize() < n
		n = females.GetSize()
	endif
	if count > n
		count = n
	endif
	int i = 0
	while i < count
		bool woman = Utility.RandomInt(0, 1) == 1
		Actor male = males.GetAt(i) as Actor
		Actor female = females.GetAt(i) as Actor
		Actor pick = male
		Actor other = female
		if woman
			pick = female
			other = male
		endif
		if other
			Dismiss(other)
		endif
		if pick
			int woke = Wake(pick, false, woman, true)
			if woke < 1
				woke = Wake(pick, false, woman, true)
			endif
			if woke < 1
				Dismiss(pick)
			else
				Faction raidFac = RaidFaction()
				if raidFac
					pick.AddToFaction(raidFac)
				endif
				SteelRaider(pick)
				; The idle event that unsticks a T-pose also drops the package
				; they just took. Put the march back on after the body settles.
				SettleBody(pick)
				pick.EvaluatePackage()
			endif
		endif
		i += 1
	endwhile
EndFunction

; Still standing where the old wilderness line was, and not fighting.
; A warband on the closer line is inside this distance. A fresh spawn
; gets half an hour of game time to march before this can clear it.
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
	raidAttacking = true
	CalmFortFriends(true)
	PressRaid()
	Debug.Notification(raidBossName + " attacks " + allyName + ".")
	Note("raid attack started.")
EndFunction

Function PressRaid()
	PressRaider(raidBoss)
	PressList(0x0000085B)
	PressList(0x0000085C)
EndFunction

Function PressList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		PressRaider(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

; The march covers the ground. Combat from the old spawn never connected and
; cancelled that march, so a raider whose package fell through just stood there.
; Close enough to stick a fight, point them at a defender. Otherwise put the
; march back on, and run them at the fort if it still did not take.
Function PressRaider(Actor who)
	if !who || who.IsDisabled() || who.IsDead() || who.IsBleedingOut()
		return
	endif
	SteelRaider(who)
	Actor foe = NearestDefender(who)
	float dist = 0.0
	if foe
		dist = who.GetDistance(foe)
	endif
	if foe && dist > 0.0 && dist <= 4200.0
		PO3_SKSEFunctions.ForceActorDetecting(who)
		who.StartCombat(foe)
		return
	endif
	if OnTheMarch(who)
		return
	endif
	who.EvaluatePackage()
	if OnTheMarch(who) || who.IsInCombat()
		return
	endif
	; Not PathToReference: it blocks until arrival and stalls the whole poll.
	if foe && dist > 0.0 && dist < 8000.0
		PO3_SKSEFunctions.ForceActorDetecting(who)
		who.StartCombat(foe)
	endif
EndFunction

bool Function OnTheMarch(Actor who)
	Package now = who.GetCurrentPackage()
	if !now
		return false
	endif
	Package march = Game.GetFormFromFile(0x00000941, "DynamicWarlords.esp") as Package
	if now == march
		return true
	endif
	Package charge = Game.GetFormFromFile(0x00000960, "DynamicWarlords.esp") as Package
	return now == charge
EndFunction

ObjectReference Function RaidMarker()
	return Game.GetFormFromFile(0x00000940, "DynamicWarlords.esp") as ObjectReference
EndFunction

Actor Function NearestDefender(Actor who)
	Actor best = None
	best = ConsiderDefender(who, best, allyBoss)
	best = ConsiderDefender(who, best, WallEast)
	best = ConsiderDefender(who, best, WallWest)
	best = ConsiderDefender(who, best, YardFire)
	best = ConsiderDefender(who, best, YardChair)
	best = ConsiderDefender(who, best, HallBench)
	best = ConsiderDefender(who, best, BossRef)
	best = ConsiderDefender(who, best, WallEastF)
	best = ConsiderDefender(who, best, WallWestF)
	best = ConsiderDefender(who, best, YardFireF)
	best = ConsiderDefender(who, best, YardChairF)
	best = ConsiderDefender(who, best, HallBenchF)
	best = ConsiderDefender(who, best, BossRefF)
	best = ConsiderList(who, best, 0x00000832)
	best = ConsiderList(who, best, 0x00000833)
	if fortGuards
		int i = 0
		while i < fortGuards.Length
			best = ConsiderDefender(who, best, fortGuards[i])
			i += 1
		endwhile
	endif
	return best
EndFunction

Actor Function ConsiderList(Actor who, Actor best, int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return best
	endif
	int i = 0
	while i < refs.GetSize()
		best = ConsiderDefender(who, best, refs.GetAt(i) as Actor)
		i += 1
	endwhile
	return best
EndFunction

Actor Function ConsiderDefender(Actor who, Actor best, Actor candidate)
	if !who || !candidate || candidate == who || candidate.IsDead() || candidate.IsDisabled() || candidate.IsBleedingOut()
		return best
	endif
	Faction raidFac = RaidFaction()
	if raidFac && candidate.IsInFaction(raidFac)
		return best
	endif
	float dist = who.GetDistance(candidate)
	if dist <= 0.0 || dist > 8000.0
		return best
	endif
	if !best
		return candidate
	endif
	; A defender in the keep cannot be pathed from the field, so a same-cell
	; target wins even when the warlord inside is a shorter straight line.
	Cell here = who.GetParentCell()
	bool same = here && candidate.GetParentCell() == here
	bool bestSame = here && best.GetParentCell() == here
	if bestSame && !same
		return best
	endif
	if same && !bestSame
		return candidate
	endif
	if dist < who.GetDistance(best)
		return candidate
	endif
	return best
EndFunction
