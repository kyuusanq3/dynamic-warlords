Scriptname DW_Fate extends DW_Wake
{Bleedout choice, alliance, hire, and the raid that follows.}

bool resolvingFate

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
	if !raid
		FinishHunt()
	endif
	Utility.Wait(1.2)
	if !who || who.IsDead()
		downing = false
		RestoreCall()
		if raid
			EndAlliance()
			BeginWait("Raid boss died.")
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
	; Seal this before the fragment returns. The guard fill waits, and a tick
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
		EndAlliance()
	else
		DismissGarrison()
		liveBoss = None
		occupied = false
	endif
	RestoreCall()
	Debug.Notification(name + " accepts the Ring of Dominion.")
	BeginWait("Servitude.")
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
	KeepAllies()
	ReleaseMuster()
	ClearFortCorpses()
	corpsesCleared = true
	int posted = FillAllianceGarrison()
	RestoreCall()
	Note("alliance with " + allyName + ". guards " + posted + ". raid in " + (RespawnDays * 24.0) + "h.")
EndFunction

int Function FillAllianceGarrison()
	; Same fifteen the enemy garrison uses: five named posts plus the first
	; ten reinforcement slots. Empty posts are filled. Living ones stay.
	int posted = 0
	posted += HirePair(WallEast, WallEastF, 1)
	posted += HirePair(WallWest, WallWestF, 1)
	posted += HirePair(YardFire, YardFireF, 1)
	posted += HirePair(YardChair, YardChairF, 1)
	posted += HirePair(HallBench, HallBenchF, 1)
	FormList males = Game.GetFormFromFile(0x00000832, "DynamicWarlords.esp") as FormList
	FormList females = Game.GetFormFromFile(0x00000833, "DynamicWarlords.esp") as FormList
	if !males || !females
		return posted
	endif
	int n = males.GetSize()
	if females.GetSize() < n
		n = females.GetSize()
	endif
	if n > 10
		n = 10
	endif
	int i = 0
	while i < n
		posted += HirePair(males.GetAt(i) as Actor, females.GetAt(i) as Actor, 1)
		i += 1
	endwhile
	return posted
EndFunction

Function ResolveSlay(Actor who, bool fromRaid)
	ReleaseMuster()
	string name = who.GetDisplayName()
	ExecuteVictim(who)
	if fromRaid
		EndAlliance()
	else
		DismissGarrison()
		liveBoss = None
		occupied = false
	endif
	RestoreCall()
	Debug.Notification("You execute " + name + ".")
	BeginWait("Executed.")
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
	if raidFac && who != raidBoss
		who.RemoveFromFaction(raidFac)
		who.SetFactionRank(raidFac, -1)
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
	if !allyBoss || who == allyBoss || allyBoss.IsDead() || allyBoss.IsDisabled()
		return
	endif
	if who.GetCombatTarget() == allyBoss
		who.StopCombat()
	endif
	if allyBoss.GetCombatTarget() == who
		allyBoss.StopCombat()
	endif
EndFunction

Function MaintainAlliance()
	KeepAllies()
	if !allyBoss || allyBoss.IsDead()
		Note("The fort's champion has fallen.")
		EndAlliance()
		BeginWait("Ally slain.")
		return
	endif
	Actor player = Game.GetPlayer()
	if player && IsFortLocation(player.GetCurrentLocation())
		if !corpsesCleared
			ClearFortCorpses()
			corpsesCleared = true
		endif
	else
		corpsesCleared = false
	endif
	if !raidSpawned
		if Utility.GetCurrentGameTime() + 0.002 >= raidAtGameTime
			SpawnRaid()
		endif
		return
	endif
	if raidBoss && raidBoss.IsDead()
		ReleaseMuster()
		RestoreCall()
		EndAlliance()
		BeginWait("Raid boss died.")
		return
	endif
	if raidBoss && raidBoss.IsBleedingOut()
		OnBossDown(raidBoss)
		return
	endif
	if !raidAttacking && PlayerNearFort()
		BeginRaidAttack()
	endif
EndFunction

Function EndAlliance()
	alliance = false
	DismissRaid()
	DismissGarrison()
	allyBoss = None
	occupied = false
	corpsesCleared = false
EndFunction

Function OfferHire()
	MiscObject gold = GoldItem()
	Actor player = Game.GetPlayer()
	if !gold || !player
		return
	endif
	if player.GetItemCount(gold) < 500
		Debug.Notification("You need 500 gold.")
		return
	endif
	Message menu = HireMenu()
	if !menu
		return
	endif
	if menu.Show() != 0
		return
	endif
	int posted = HireWatchers(2)
	if posted < 1
		Debug.Notification("The watch is already full.")
		return
	endif
	player.RemoveItem(gold, 500, false, None)
	hires += 1
	if posted == 1
		Debug.Notification(allyName + " posts one more watcher outside.")
	else
		Debug.Notification(allyName + " posts two more watchers outside.")
	endif
EndFunction

int Function HireWatchers(int want)
	RefreshParty()
	if want <= 0
		return 0
	endif
	int hired = 0
	hired += HirePair(WallEast, WallEastF, want - hired)
	hired += HirePair(WallWest, WallWestF, want - hired)
	hired += HirePair(YardFire, YardFireF, want - hired)
	hired += HirePair(YardChair, YardChairF, want - hired)
	FormList males = Game.GetFormFromFile(0x00000832, "DynamicWarlords.esp") as FormList
	FormList females = Game.GetFormFromFile(0x00000833, "DynamicWarlords.esp") as FormList
	if !males || !females
		return hired
	endif
	int n = males.GetSize()
	if females.GetSize() < n
		n = females.GetSize()
	endif
	; Index 4 is the first outside post. The keep (0..3 and HallBench) is not hired.
	int i = 4
	while i < n && hired < want
		hired += HirePair(males.GetAt(i) as Actor, females.GetAt(i) as Actor, want - hired)
		i += 1
	endwhile
	return hired
EndFunction

int Function HirePair(Actor male, Actor female, int want)
	if want <= 0
		return 0
	endif
	if WatcherLiving(male) || WatcherLiving(female)
		return 0
	endif
	Actor who = male
	Actor other = female
	bool woman = false
	if female && female != keptFollower && (!male || male == keptFollower || Utility.RandomInt(0, 1) == 1)
		who = female
		other = male
		woman = true
	endif
	if !who || who == keptFollower
		return 0
	endif
	if other && other != keptFollower && other != who
		Dismiss(other)
	endif
	int woke = Wake(who, false, woman)
	if woke < 1
		return 0
	endif
	MakePeaceful(who, false)
	; Reset can put the bandit faction back a moment later.
	Utility.Wait(0.5)
	BindAlly(who, false)
	if allyBoss && !allyBoss.IsDead() && !allyBoss.IsDisabled()
		if who.GetCombatTarget() == allyBoss
			who.StopCombat()
		endif
		if allyBoss.GetCombatTarget() == who
			allyBoss.StopCombat()
		endif
	endif
	return 1
EndFunction

bool Function WatcherLiving(Actor who)
	if !who || who == keptFollower || who.IsDisabled() || who.IsDead()
		return false
	endif
	return true
EndFunction

Function SpawnRaid()
	if spawning || raidSpawned
		return
	endif
	spawning = true
	RefreshParty()
	Actor player = Game.GetPlayer()
	Actor probe = RaidBossActor(false)
	if player && probe
		float dist = player.GetDistance(probe)
		if dist > 100.0 && dist < 2500.0
			spawning = false
			return
		endif
	endif
	Dismiss(RaidBossActor(false))
	Dismiss(RaidBossActor(true))
	DismissList(0x0000085B)
	DismissList(0x0000085C)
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
	wakingRaid = true
	Actor boss = RaidBossActor(woman)
	Dismiss(RaidBossActor(!woman))
	Wake(boss, true, woman)
	wakingRaid = false
	bossTrait = savedTrait
	int count = 6 + occupationRank + PartySize()
	if count < 6
		count = 6
	endif
	WakeRaidMooks(count)
	raidSpawned = true
	EnforceOneWarlord()
	spawning = false
	if PlayerNearFort()
		BeginRaidAttack()
	else
		Debug.Notification(raidBossName + " is marching on the fort.")
	endif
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
			Wake(pick, false, woman)
			Faction raidFac = RaidFaction()
			if raidFac
				pick.AddToFaction(raidFac)
			endif
		endif
		i += 1
	endwhile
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
	OrderRaid(raidBoss)
	OrderList(0x0000085B)
	OrderList(0x0000085C)
	Debug.Notification(raidBossName + " attacks " + allyName + ".")
	Note("raid attack started.")
EndFunction

Function OrderList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		OrderRaid(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function OrderRaid(Actor who)
	if !who || who.IsDisabled() || who.IsDead() || who.IsBleedingOut()
		return
	endif
	if allyBoss && !allyBoss.IsDead() && !allyBoss.IsDisabled()
		who.StartCombat(allyBoss)
	else
		who.StartCombat(Game.GetPlayer())
	endif
EndFunction
