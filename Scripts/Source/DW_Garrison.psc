Scriptname DW_Garrison extends DW_Head
{Fort state, names, and the bridge to the company script on this quest.}

; Filled on DW_MainController. That is the script attached to the quest.
Location Property TargetLocation Auto
LocationRefType Property BossRefType Auto
Faction Property BanditFaction Auto
Actor Property WallEast Auto
Actor Property WallWest Auto
Actor Property YardFire Auto
Actor Property YardChair Auto
Actor Property HallBench Auto
Actor Property BossRef Auto
Actor Property WallEastF Auto
Actor Property WallWestF Auto
Actor Property YardFireF Auto
Actor Property YardChairF Auto
Actor Property HallBenchF Auto
Actor Property BossRefF Auto
bool Property FemalesOnly = true Auto
bool Property SwornMarkers = false Auto
bool Property PostMarkers = false Auto
bool Property SwornEssential = false Auto
float Property CombatScale = 1.0 Auto
float Property RespawnDays = 0.25 Auto
float Property PollHours = 1.0 Auto

; Hidden so the editor does not ask for them. Child scripts can still read them.
bool Property respawnReadyNotified Auto Hidden
bool Property hostileNoted Auto Hidden
int Property emptyScans Auto Hidden
int Property lastActorRefs Auto Hidden
bool Property waitingToRespawn Auto Hidden
float Property clearedAtGameTime Auto Hidden
bool Property occupied Auto Hidden
Actor Property liveBoss Auto Hidden
int Property occupationRank Auto Hidden
int Property fighters Auto Hidden
int Property bossTrait Auto Hidden
string Property bossName Auto Hidden
string Property lastBossName Auto Hidden
bool Property huntShown Auto Hidden
bool Property raidShown Auto Hidden
bool Property alliance Auto Hidden
Actor Property allyBoss Auto Hidden
string Property allyName Auto Hidden
float Property raidAtGameTime Auto Hidden
bool Property raidSpawned Auto Hidden
bool Property raidAttacking Auto Hidden
; Raid warlord is up and marked, but not marching, until her line has spawned.
bool Property raidBossHeld Auto Hidden
Actor Property raidBoss Auto Hidden
string Property raidBossName Auto Hidden
Race Property raidBossRace Auto Hidden
int Property raidBossTrait Auto Hidden
bool Property raidTraitKnown Auto Hidden
bool Property wakingRaid Auto Hidden
bool Property downing Auto Hidden
bool Property fateOpen Auto Hidden
; 1 servitude, 2 alliance, 3 slay. Set from the dialogue fragment so the
; goodbye can close before the oath, the execution, or the guard fill.
int Property pendingFate Auto Hidden
Actor Property pendingBoss Auto Hidden
Actor Property keptFollower Auto Hidden
bool Property corpsesCleared Auto Hidden
int Property hires Auto Hidden
Actor[] Property fortGuards Auto Hidden
int[] Property guardRoles Auto Hidden
ObjectReference[] Property guardAnchors Auto Hidden
int Property guardLooks Auto Hidden
bool Property partyCached Auto Hidden
int Property cachedParty Auto Hidden
bool Property callGranted Auto Hidden
bool Property callSpent Auto Hidden
bool Property callOnVoice Auto Hidden
bool Property escorting Auto Hidden
int Property escortPolls Auto Hidden
bool Property bannerStarted Auto Hidden
bool Property bannerCarried Auto Hidden
bool Property bannerLifted Auto Hidden
bool Property spawning Auto Hidden
float Property spawnStarted Auto Hidden
float Property raidSpawnedAt Auto Hidden
; Legacy. Pre-placed raider refs were pre-styled across ticks; now the raid
; mook rank is spawned fresh via PlaceActorAtMe and deleted on dismiss, so
; these properties are no longer written. Kept for save compat with old games.
bool Property raidPrepPending Auto Hidden
int[] Property raidPrepPick Auto Hidden
float Property raidPrepStarted Auto Hidden
; Live raider mooks for this raid. Filled by SpawnRaid, drained by DismissRaid.
Actor[] Property raidMooks Auto Hidden
ObjectReference Property plantedBanner Auto Hidden
Actor[] Property bannerRoster Auto Hidden
Actor[] Property swornCache Auto Hidden
int Property swornListed Auto Hidden
bool Property hostilesScaled Auto Hidden
int Property armedDifficulty Auto Hidden

DW_Company Property Company Auto

bool Function GetCallGranted()
	return callGranted
EndFunction

Function SetCallGranted(bool value)
	callGranted = value
EndFunction

bool Function GetCallSpent()
	return callSpent
EndFunction

Function SetCallSpent(bool value)
	callSpent = value
EndFunction

bool Function GetCallOnVoice()
	return callOnVoice
EndFunction

Function SetCallOnVoice(bool value)
	callOnVoice = value
EndFunction

bool Function GetEscorting()
	return escorting
EndFunction

Function SetEscorting(bool value)
	escorting = value
EndFunction

int Function GetEscortPolls()
	return escortPolls
EndFunction

Function SetEscortPolls(int value)
	escortPolls = value
EndFunction

bool Function GetBannerStarted()
	return bannerStarted
EndFunction

Function SetBannerStarted(bool value)
	bannerStarted = value
EndFunction

bool Function GetBannerCarried()
	return bannerCarried
EndFunction

Function SetBannerCarried(bool value)
	bannerCarried = value
EndFunction

bool Function GetBannerLifted()
	return bannerLifted
EndFunction

Function SetBannerLifted(bool value)
	bannerLifted = value
EndFunction

ObjectReference Function GetPlantedBanner()
	return plantedBanner
EndFunction

Function SetPlantedBanner(ObjectReference value)
	plantedBanner = value
EndFunction

Actor[] Function GetBannerRoster()
	return bannerRoster
EndFunction

Function SetBannerRoster(Actor[] value)
	bannerRoster = value
EndFunction

Function SetRosterAt(int index, Actor who)
	if bannerRoster && index >= 0 && index < bannerRoster.Length
		bannerRoster[index] = who
	endif
EndFunction

Actor[] Function GetSwornCache()
	return swornCache
EndFunction

Function SetSwornCache(Actor[] value)
	swornCache = value
EndFunction

Function SetSwornAt(int index, Actor who)
	if swornCache && index >= 0 && index < swornCache.Length
		swornCache[index] = who
	endif
EndFunction

int Function GetSwornListed()
	return swornListed
EndFunction

Function SetSwornListed(int value)
	swornListed = value
EndFunction

bool Function GetOccupied()
	return occupied
EndFunction

bool Function GetHuntShown()
	return huntShown
EndFunction

bool Function GetRaidShown()
	return raidShown
EndFunction

bool Function GetAlliance()
	return alliance
EndFunction

bool Function GetDowning()
	return downing
EndFunction

bool Function GetFateOpen()
	return fateOpen
EndFunction

bool Function IsFortLocation(Location loc)
	if !loc || !TargetLocation
		return false
	endif
	if loc == TargetLocation
		return true
	endif
	return TargetLocation.IsChild(loc)
EndFunction

bool Function IsEnemy(Actor a, Actor player)
	if !a || a == player || a.IsDead() || a.IsDisabled() || a.IsBleedingOut()
		return false
	endif
	if a == keptFollower || a == allyBoss
		return false
	endif
	; A guard who is mid-fight still looks hostile. Sworn warlords ask this
	; before they pick a target, so the fort's own people are never a foe.
	Faction raidFac = RaidFaction()
	bool raiding = raidFac && a.GetFactionRank(raidFac) >= 0
	if !raiding
		Faction guards = GuardFaction()
		if guards && a.GetFactionRank(guards) >= 0
			return false
		endif
		Faction allies = AllyFaction()
		if allies && a.GetFactionRank(allies) >= 0
			return false
		endif
	endif
	if a.IsHostileToActor(player)
		return true
	endif
	if BanditFaction && a.GetFactionRank(BanditFaction) >= 0
		return true
	endif
	return false
EndFunction

Function BeginWait(string reason)
	waitingToRespawn = true
	respawnReadyNotified = false
	emptyScans = 0
	hostileNoted = false
	clearedAtGameTime = Utility.GetCurrentGameTime()
	Note("wait started (" + reason + ") at day " + clearedAtGameTime + ". Need " + (RespawnDays * 24.0) + "h.")
EndFunction

Function SetFemalesOnly(bool enabled)
	FemalesOnly = enabled
EndFunction

string Function RollName(bool woman, Race body = None, bool forBoss = true)
	string[] first = FirstNames(body, woman)
	string[] epithet = Epithets()
	int[] traits = EpithetTraits()
	int firstCount = first.Length
	int epithetCount = epithet.Length
	if traits.Length < epithetCount
		epithetCount = traits.Length
	endif
	if firstCount < 1 || epithetCount < 1
		if forBoss
			bossTrait = 0
			lastBossName = "the Nameless"
		endif
		return "the Nameless"
	endif
	int fi0 = Utility.RandomInt(0, firstCount - 1)
	int ei0 = Utility.RandomInt(0, epithetCount - 1)
	int guard = 0
	int limit = firstCount
	if limit > 48
		limit = 48
	endif
	string rolled = ""
	int trait = 0
	while guard < limit
		int fi = (fi0 + guard) % firstCount
		int ei = (ei0 + guard) % epithetCount
		rolled = first[fi] + " " + epithet[ei]
		trait = traits[ei]
		if !NameTaken(rolled)
			if forBoss
				bossTrait = trait
				lastBossName = rolled
			endif
			return rolled
		endif
		guard += 1
	endwhile
	int eiScan = 0
	while eiScan < epithetCount
		int ei = (ei0 + eiScan) % epithetCount
		rolled = first[fi0] + " " + epithet[ei]
		trait = traits[ei]
		if !NameTaken(rolled)
			if forBoss
				bossTrait = trait
				lastBossName = rolled
			endif
			return rolled
		endif
		eiScan += 1
	endwhile
	int suffix = 2
	string base = rolled
	string unique = base + " " + suffix
	while suffix < 9 && NameTaken(unique)
		suffix += 1
		unique = base + " " + suffix
	endwhile
	if forBoss
		bossTrait = trait
		lastBossName = unique
	endif
	Debug.Trace("[DW] name distinguished " + unique)
	return unique
EndFunction

bool Function NameTaken(string name)
	if name == ""
		return true
	endif
	if name == lastBossName || name == bossName
		return true
	endif
	if alliance && name == allyName
		return true
	endif
	if raidSpawned && name == raidBossName
		return true
	endif
	if LivingName(liveBoss, name) || LivingName(allyBoss, name) || LivingName(raidBoss, name) || LivingName(keptFollower, name)
		return true
	endif
	FormList bearers = BannerBearers()
	if bearers
		int i = 0
		int n = bearers.GetSize()
		while i < n
			if LivingName(bearers.GetAt(i) as Actor, name)
				return true
			endif
			i += 1
		endwhile
	endif
	if bannerRoster
		int j = 0
		while j < bannerRoster.Length
			if LivingName(bannerRoster[j], name)
				return true
			endif
			j += 1
		endwhile
	endif
	return false
EndFunction

Actor Function GetLiveBoss()
	return liveBoss
EndFunction

string Function GetBossName()
	if bossName == ""
		return "the warlord"
	endif
	return bossName
EndFunction

Actor Function GetRaidBoss()
	return raidBoss
EndFunction

string Function GetRaidBossName()
	if raidBossName == ""
		return "the raider"
	endif
	return raidBossName
EndFunction

Function FinishHunt()
	DW_Hunt hunt = HuntQuest()
	if hunt
		hunt.Finish()
	endif
	huntShown = false
EndFunction

Function TryBeginHunt()
	if huntShown || !liveBoss || liveBoss.IsDead() || liveBoss.IsBleedingOut() || liveBoss.IsDisabled()
		return
	endif
	if bossName == ""
		Race bossRace = None
		if liveBoss
			bossRace = liveBoss.GetRace()
		endif
		bossName = RollName(FemalesOnly, bossRace)
		liveBoss.SetDisplayName(bossName, true)
	endif
	DW_Hunt hunt = HuntQuest()
	if !hunt
		Debug.Trace("[DW] hunt quest missing.")
		return
	endif
	if !hunt.Begin()
		if hunt.IsRunning()
			hunt.Stop()
		endif
		hunt.Reset()
		if !hunt.Begin()
			Debug.Trace("[DW] hunt begin failed for " + bossName)
			return
		endif
	endif
	huntShown = true
	Debug.Trace("[DW] hunt marked " + bossName + " rank " + occupationRank)
EndFunction

Function FinishRaid()
	DW_Raid raid = RaidQuest()
	if raid
		raid.Finish()
	endif
	raidShown = false
EndFunction

Function AbortRaid()
	DW_Raid raid = RaidQuest()
	if raid
		raid.Abort()
	endif
	raidShown = false
EndFunction

Function TryBeginRaid()
	if !raidSpawned || !raidBoss || raidBoss.IsDead() || raidBoss.IsBleedingOut() || raidBoss.IsDisabled()
		return
	endif
	DW_Raid raid = RaidQuest()
	if !raid
		Debug.Trace("[DW] raid quest missing.")
		return
	endif
	if raidShown && raid.IsRunning()
		return
	endif
	if !raid.Begin()
		if raid.IsRunning()
			raid.Stop()
		endif
		raid.Reset()
		if !raid.Begin()
			Debug.Trace("[DW] raid begin failed for " + raidBossName)
			return
		endif
	endif
	raidShown = true
	Debug.Trace("[DW] raid marked " + raidBossName)
EndFunction

Function GrantCallKit()
	if Company
		Company.GrantCallKit()
	endif
EndFunction

Function SyncCallPower()
	if Company
		Company.SyncCallPower()
	endif
EndFunction

Function SpendCall(bool holdUntilBoss = true)
	if Company
		Company.SpendCall(holdUntilBoss)
	endif
EndFunction

Function RestoreCall()
	if Company
		Company.RestoreCall()
	endif
EndFunction

Function ToggleBanner()
	if Company
		Company.ToggleBanner()
	endif
EndFunction

Function RaiseBanner(Actor player)
	if Company
		Company.RaiseBanner(player)
	endif
EndFunction

Function SettleBanner()
	if Company
		Company.SettleBanner()
	endif
EndFunction

bool Function SpotAllowsBanner(Actor player)
	if Company
		return Company.SpotAllowsBanner(player)
	endif
	return false
EndFunction

Actor Function SwearDominion(Actor who)
	if Company
		return Company.SwearDominion(who)
	endif
	return None
EndFunction

Function CallToArms()
	if Company
		Company.CallToArms()
	endif
EndFunction

bool Function WarlordEventActive()
	if Company
		return Company.WarlordEventActive()
	endif
	return false
EndFunction

ObjectReference Function MusterRally()
	if Company
		return Company.MusterRally()
	endif
	return None
EndFunction

Actor Function MusterEnemy()
	if Company
		return Company.MusterEnemy()
	endif
	return None
EndFunction

Function ReleaseMuster()
	if Company
		Company.ReleaseMuster()
	endif
EndFunction

Function GatherHome()
	if Company
		Company.GatherHome()
	endif
EndFunction

Function SendSwornHome()
	if Company
		Company.SendSwornHome()
	endif
EndFunction

Function SendHome(Actor who, int slot)
	if Company
		Company.SendHome(who, slot)
	endif
EndFunction

Function AdvanceMuster()
	if Company
		Company.AdvanceMuster()
	endif
EndFunction

Function PromoteEscort()
	if Company
		Company.PromoteEscort()
	endif
EndFunction

Function TickEscort(FormList active)
	if Company
		Company.TickEscort(active)
	endif
EndFunction

Function PursueBoss(Actor who)
	if Company
		Company.PursueBoss(who)
	endif
EndFunction

bool Function SameCellFoe(Actor who, Actor foe)
	if Company
		return Company.SameCellFoe(who, foe)
	endif
	return false
EndFunction

Actor Function NearbyFoe(Actor who, Actor boss)
	if Company
		return Company.NearbyFoe(who, boss)
	endif
	return None
EndFunction

Function AdoptBearers()
	if Company
		Company.AdoptBearers()
	endif
EndFunction

Function CalmSworn(Actor who)
	if Company
		Company.CalmSworn(who)
	endif
EndFunction

bool Function RememberBearer(Actor who)
	if Company
		return Company.RememberBearer(who)
	endif
	return false
EndFunction

ActorBase Function ClaimSwornBase(Actor who)
	if Company
		return Company.ClaimSwornBase(who)
	endif
	return None
EndFunction

bool Function BaseInUse(ActorBase candidate)
	if Company
		return Company.BaseInUse(candidate)
	endif
	return false
EndFunction

int Function ListSworn()
	if Company
		return Company.ListSworn()
	endif
	return 0
EndFunction

Function AddListedSworn(Actor who)
	if Company
		Company.AddListedSworn(who)
	endif
EndFunction

Actor Function ListedSworn(int index)
	if Company
		return Company.ListedSworn(index)
	endif
	return None
EndFunction

Function SetSwornEssential(bool on)
	SwornEssential = on
	int n = ListSworn()
	int i = 0
	while i < n
		Actor who = ListedSworn(i)
		if who
			ActorBase base = who.GetActorBase()
			if base
				if on
					base.SetProtected(false)
					base.SetEssential(true)
					who.SetNoBleedoutRecovery(false)
				else
					base.SetEssential(false)
				endif
			endif
		endif
		i += 1
	endwhile
EndFunction

Function SetSwornMarkers(bool on)
	SwornMarkers = on
	DW_Hunt hunt = HuntQuest()
	if hunt
		hunt.RefreshSwornMarkers(on)
	endif
	DW_Raid raid = RaidQuest()
	if raid
		raid.RefreshSwornMarkers(on)
	endif
EndFunction

Function SetPostMarkers(bool on)
	PostMarkers = on
	DW_Posts posts = PostsQuest()
	if posts
		posts.RefreshMarkers(on)
	endif
EndFunction

Function PlaceContract(int kind)
	Activator postBase = ContractPost(kind)
	Potion contract = ContractItem(kind)
	Actor player = Game.GetPlayer()
	if !postBase || !player
		return
	endif
	ObjectReference post = player.PlaceAtMe(postBase, 1, true, false)
	if !post
		if contract
			player.AddItem(contract, 1, false)
		endif
		return
	endif
	post.MoveTo(player, 0.0, 150.0, 0.0, false)
	post.SetAngle(0.0, 0.0, player.GetAngleZ() + 180.0)
	DW_Posts posts = PostsQuest()
	bool placed = false
	if posts
		placed = posts.Register(post)
	endif
	if !placed
		post.Disable()
		post.Delete()
		if contract
			player.AddItem(contract, 1, false)
		endif
		Debug.Notification("You cannot place another hiring post.")
		return
	endif
	Debug.Trace("[DW] placed contract " + kind)
EndFunction

Function OpenContractShop(Actor speaker)
	if !speaker
		return
	endif
	; The buy list hides her gear. The contracts have to be on her, because a
	; merchant chest in another cell never showed up in the barter menu.
	StockContract(speaker, ContractItem(0))
	StockContract(speaker, ContractItem(1))
	StockContract(speaker, ContractItem(2))
	Debug.Trace("[DW] contract shop " + speaker.GetItemCount(ContractItem(0)) + "/" + speaker.GetItemCount(ContractItem(1)) + "/" + speaker.GetItemCount(ContractItem(2)))
	speaker.ShowBarterMenu()
EndFunction

Function StockContract(ObjectReference chest, Form item)
	if !chest || !item
		return
	endif
	int have = chest.GetItemCount(item)
	if have < 5
		chest.AddItem(item, 5 - have, true)
	endif
EndFunction

Function UnregisterPost(ObjectReference post)
	DW_Posts posts = PostsQuest()
	if posts
		posts.Unregister(post)
	endif
EndFunction

bool Function RenameSworn(Actor who, string name)
	if Company
		return Company.RenameSworn(who, name)
	endif
	return false
EndFunction

bool Function RandomizeSwornName(Actor who)
	if Company
		return Company.RandomizeSwornName(who)
	endif
	return false
EndFunction

Actor Function RandomizeSwornAppearance(Actor who)
	if Company
		return Company.RandomizeSwornAppearance(who)
	endif
	return None
EndFunction

Actor Function EnsureUniqueSworn(Actor who)
	if Company
		return Company.EnsureUniqueSworn(who)
	endif
	return None
EndFunction

bool Function SwapBearer(Actor oldWho, Actor newWho)
	if Company
		return Company.SwapBearer(oldWho, newWho)
	endif
	return false
EndFunction
