Scriptname DW_MainController extends DW_Head
{
    Dynamic Warlords controller.

    Fort Greymoor, once clear, is taken by a named warlord after RespawnDays.
    The loop stays asleep until the player plants a banner. Fighters are a
    mix of gender and non-beast race. FemalesOnly (default) forces the boss
    to be a woman. She does not die when beaten: she stays down, and the
    player chooses servitude, alliance, or execution.

    Servitude gives her a Ring of Dominion and sends a copy of her to the
    banner. She is not a follower. Call to Arms summons ring wearers who are
    not followers. Near the fort, or while the hunt is up, they fight. Away
    from both, they follow for a short while and then return to the banner.

    Alliance keeps her at the fort. She is friendly, clears non-essential
    corpses, and will take 500 gold to hire two more friendly fighters.
    Instead of another garrison, a raid spawns outside and attacks once the
    player is near or fast-travels in. Their target is the allied boss.
    A beaten raid boss gets the same choice without Alliance.

    Only one enemy warlord is ever enabled. After she falls, the respawn
    timer runs out on its own and the next garrison appears wherever the
    player is standing. A new name will not match a warlord who is still
    around. Call to Arms is a shout-slot power, once per boss.

    CombatScale (MCM, 1.0 is normal) multiplies the health and damage of
    spawned fighters and the enemy warlord. Skyrim's difficulty still changes
    the damage the player deals and takes, and it also scales that health.
}

; ---- Properties wired from the Mutagen builder --------------------------------
Location Property TargetLocation Auto
LocationRefType Property BossRefType Auto
Faction Property BanditFaction Auto
; Placed disabled in the fort. Enabled only after the player has left.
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
; 1.0 is the normal garrison. 0 means an older save has not set it yet.
float Property CombatScale = 1.0 Auto
float Property RespawnDays = 0.25 Auto
float Property PollHours = 1.0 Auto

; ---- Persistent state ---------------------------------------------------------
bool helloShown
bool watchNotified
bool respawnReadyNotified
bool pollNoted
bool hostileNoted
int heartbeat
int emptyScans
int lastActorRefs
bool waitingToRespawn
float clearedAtGameTime
bool occupied
Actor liveBoss
int occupationRank
int fighters
int bossTrait
string bossName
string lastBossName
bool huntShown
bool alliance
Actor allyBoss
string allyName
float raidAtGameTime
bool raidSpawned
bool raidAttacking
Actor raidBoss
string raidBossName
int raidBossTrait
bool raidTraitKnown
bool wakingRaid
bool downing
bool fateOpen
Actor keptFollower
bool corpsesCleared
int hires
bool partyCached
int cachedParty
bool callGranted
bool callSpent
bool callOnVoice
bool escorting
int escortPolls
bool bannerStarted
bool bannerCarried
bool bannerLifted
bool spawning
ObjectReference plantedBanner
Actor[] bannerRoster
Actor[] swornCache
int swornListed
bool hostilesScaled
int armedDifficulty


; The other script on this quest. Filled by the plugin.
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

bool Function GetAlliance()
	return alliance
EndFunction

bool Function GetDowning()
	return downing
EndFunction

bool Function GetFateOpen()
	return fateOpen
EndFunction

Event OnInit()
	AdoptBearers()
	GrantCallKit()
	SettleBanner()
	EnforceOneWarlord()
	ScrubBeastRaces()
	if !helloShown
		Debug.Notification("Plant your banner.")
		Debug.Trace("[DW] OnInit: controller started.")
		helloShown = true
	endif
	StartPoll()
	Note("quest init. " + StatusText())
	Tick()
EndEvent

Function OnGameReload()
	AdoptBearers()
	GrantCallKit()
	SettleBanner()
	EnforceOneWarlord()
	ScrubBeastRaces()
	RecoverOccupation()
	GetCombatScale()
	NoteDifficulty()
	Debug.Trace("[DW] OnGameReload.")
	StartPoll()
	if !watchNotified
		watchNotified = true
		Note("alias awake. " + StatusText())
	endif
	Tick()
EndFunction

Function OnPlayerLocationChange(Location akOldLoc, Location akNewLoc)
	StartPoll()
	Note("moved to " + LocName(akNewLoc) + ". " + StatusText())
	Tick()
	PromoteEscort()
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

Function StartPoll()
	UnregisterForUpdate()
	UnregisterForUpdateGameTime()
	RegisterForSingleUpdate(5.0)
EndFunction

Event OnUpdateGameTime()
	Tick()
	StartPoll()
EndEvent

Event OnUpdate()
	NoteDifficulty()
	if !pollNoted
		pollNoted = true
		Note("poll running. " + StatusText())
	endif
	heartbeat += 1
	if heartbeat >= 12
		heartbeat = 0
		Debug.Trace("[DW] heartbeat " + StatusText())
		if plantedBanner && !bannerCarried
			FormList marching = ActiveMuster()
			if !marching || marching.GetSize() < 1
				GatherHome()
			endif
		endif
	endif
	Tick()
	AdvanceMuster()
	RegisterForSingleUpdate(5.0)
EndEvent

string Function StatusText()
	string cleared = "no"
	string match = "no"
	string here = "none"
	string waiting = "no"
	int alive = -1
	int dead = -1
	float hours = 0.0
	Actor player = Game.GetPlayer()
	Location hereLoc = None
	if player
		hereLoc = player.GetCurrentLocation()
	endif
	if hereLoc
		here = LocName(hereLoc)
		if IsFortLocation(hereLoc)
			match = "yes"
		endif
	endif
	if !TargetLocation
		return "NO TARGET here=" + here
	endif
	if TargetLocation.IsCleared()
		cleared = "yes"
	endif
	if BossRefType
		alive = TargetLocation.GetRefTypeAliveCount(BossRefType)
		dead = TargetLocation.GetRefTypeDeadCount(BossRefType)
	endif
	if waitingToRespawn
		waiting = "yes"
		hours = (Utility.GetCurrentGameTime() - clearedAtGameTime) * 24.0
	endif
	int hostiles = -1
	if player && match == "yes"
		hostiles = CountHostiles(player)
	endif
	string hold = "empty"
	if alliance
		hold = "alliance"
	elseif occupied
		hold = "garrison"
	endif
	return "cleared=" + cleared + " bossAlive=" + alive + " bossDead=" + dead + " hostiles=" + hostiles + " refs=" + lastActorRefs + " here=" + here + " match=" + match + " waiting=" + waiting + " hours=" + hours + " hold=" + hold
EndFunction

int Function CountHostiles(Actor player)
	Cell hereCell = player.GetParentCell()
	if !hereCell || !hereCell.IsAttached()
		lastActorRefs = -1
		return -1
	endif
	int refKind = 62
	int n = hereCell.GetNumRefs(62)
	if n <= 0
		refKind = 43
		n = hereCell.GetNumRefs(43)
	endif
	lastActorRefs = n
	if n <= 0
		return -1
	endif
	int found = 0
	int i = 0
	while i < n
		Actor a = hereCell.GetNthRef(i, refKind) as Actor
		if IsEnemy(a, player)
			found += 1
		endif
		i += 1
	endwhile
	return found
EndFunction

bool Function IsEnemy(Actor a, Actor player)
	if !a || a == player || a.IsDead() || a.IsDisabled() || a.IsBleedingOut()
		return false
	endif
	if a == keptFollower || a == allyBoss
		return false
	endif
	if a.IsHostileToActor(player)
		return true
	endif
	if BanditFaction && a.GetFactionRank(BanditFaction) >= 0
		return true
	endif
	return false
EndFunction

bool Function FortIsClear()
	if !TargetLocation
		return false
	endif
	if TargetLocation.IsCleared()
		return true
	endif
	if BossRefType && TargetLocation.GetRefTypeAliveCount(BossRefType) == 0 && TargetLocation.GetRefTypeDeadCount(BossRefType) > 0
		Debug.Trace("[DW] Fort clear via dead boss ref, IsCleared is false.")
		return true
	endif
	return false
EndFunction

Function Tick()
	if !TargetLocation
		Debug.Trace("[DW] Tick: TargetLocation missing.")
		return
	endif
	if !bannerStarted
		return
	endif
	if fateOpen || downing
		return
	endif
	if alliance
		MaintainAlliance()
		return
	endif
	if occupied
		CheckBossDown()
		if occupied && !alliance && !fateOpen && !downing
			TryBeginHunt()
		endif
		return
	endif

	if waitingToRespawn
		TryRepopulate()
		return
	endif

	if FortIsClear()
		BeginWait("Fort cleared flag.")
		return
	endif

	Actor player = Game.GetPlayer()
	if !player || !IsFortLocation(player.GetCurrentLocation())
		return
	endif
	int hostiles = CountHostiles(player)
	if hostiles < 0
		Debug.Trace("[DW] hostile scan not ready, refs=" + lastActorRefs)
		return
	endif
	if hostiles > 0
		emptyScans = 0
		if !hostileNoted
			hostileNoted = true
			Note("fort not empty, hostiles=" + hostiles + " refs=" + lastActorRefs)
		endif
		return
	endif
	emptyScans += 1
	Debug.Trace("[DW] empty scan " + emptyScans + " refs=" + lastActorRefs)
	if emptyScans >= 3
		BeginWait("no living enemies in cell.")
	endif
EndFunction

Function CheckBossDown()
	if !liveBoss || liveBoss == keptFollower
		return
	endif
	if liveBoss.IsBleedingOut()
		OnBossDown(liveBoss)
		return
	endif
	if liveBoss.IsDead()
		Debug.Trace("[DW] Warlord died outright: " + bossName)
		FinishHunt()
		ReleaseMuster()
		RestoreCall()
		liveBoss = None
		occupied = false
		DismissGarrison()
		BeginWait("Boss slain.")
	endif
EndFunction

Function BeginWait(string reason)
	waitingToRespawn = true
	respawnReadyNotified = false
	emptyScans = 0
	hostileNoted = false
	clearedAtGameTime = Utility.GetCurrentGameTime()
	Note("wait started (" + reason + ") at day " + clearedAtGameTime + ". Need " + (RespawnDays * 24.0) + "h.")
EndFunction

Function TryRepopulate()
	if spawning || !waitingToRespawn || occupied || alliance
		return
	endif
	float elapsed = Utility.GetCurrentGameTime() - clearedAtGameTime
	if elapsed + 0.002 < RespawnDays
		return
	endif
	Occupy()
EndFunction

Function SetFemalesOnly(bool enabled)
	FemalesOnly = enabled
EndFunction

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

Function Occupy()
	if spawning || occupied || alliance
		return
	endif
	spawning = true
	huntShown = false
	wakingRaid = false
	; The fort ref is reused. Clear it before the new wake so Dismiss can
	; put the previous body down.
	liveBoss = None
	Dismiss(BossRef)
	Dismiss(BossRefF)
	RefreshParty()
	fighters = 0
	int bossWoke = WakeMixed(BossRef, BossRefF, true)
	if bossWoke < 1 || !liveBoss || liveBoss.IsDead() || liveBoss.IsDisabled()
		spawning = false
		liveBoss = None
		DismissFighters()
		Debug.Trace("[DW] warlord did not rise. Garrison will retry.")
		return
	endif
	occupationRank += 1
	waitingToRespawn = false
	occupied = true
	alliance = false
	clearedAtGameTime = 0.0
	TargetLocation.SetCleared(false)
	; Objective goes up with the warlord. The rest of the garrison fills in
	; after, so a slow or stalled fighter wake cannot hide the quest.
	TryBeginHunt()
	DismissFighters()
	WakeActive()
	EnforceOneWarlord()
	spawning = false
	Note(TookNote())
EndFunction

Function RecoverOccupation()
	spawning = false
	downing = false
	fateOpen = false
	if alliance || !occupied
		return
	endif
	if liveBoss && !liveBoss.IsDead() && !liveBoss.IsDisabled()
		TryBeginHunt()
		return
	endif
	Debug.Trace("[DW] occupied fort has no warlord. Starting the garrison again.")
	occupied = false
	liveBoss = None
	huntShown = false
	DismissGarrison()
	waitingToRespawn = true
	clearedAtGameTime = Utility.GetCurrentGameTime() - RespawnDays
EndFunction

string Function TookNote()
	return bossName + " took the fort. Rank " + occupationRank + ", " + fighters + " fighters."
EndFunction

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
	FormList males = Game.GetFormFromFile(0x00000832, "DynamicWarlords.esp") as FormList
	FormList females = Game.GetFormFromFile(0x00000833, "DynamicWarlords.esp") as FormList
	if !males || !females
		Debug.Trace("[DW] reinforcement lists missing.")
		return 0
	endif
	int extra = ExtraCount()
	int n = males.GetSize()
	if females.GetSize() < n
		n = females.GetSize()
	endif
	if extra > n
		extra = n
	endif
	int i = 0
	int woken = 0
	while i < extra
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
		ApplyRace(garrison, isBoss)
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
		bossName = RollName(woman)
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

int Function ExtraCount()
	; Five stand on the fixed posts. This is the rest of the squad.
	; Rank and the player's party both add bodies. Four list slots stay
	; disabled so an allied warlord can still hire.
	int extra = 8 + (occupationRank - 1) + (PartySize() * 2)
	if extra < 8
		extra = 8
	endif
	int cap = ReinforcementSlots() - 4
	if cap < 8
		cap = ReinforcementSlots()
	endif
	if extra > cap
		extra = cap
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
		RescaleList(0x0000085B)
		RescaleList(0x0000085C)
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

string Function RollName(bool woman, bool forBoss = true)
	string[] first
	if woman
		first = FemaleNames()
	else
		first = MaleNames()
	endif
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
		bossName = RollName(FemalesOnly)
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

Function OnBossActivate(Actor who)
	if !who
		return
	endif
	if who.IsBleedingOut()
		OnBossDown(who)
		return
	endif
	if alliance && who == allyBoss && !who.IsDead()
		OfferHire()
	endif
EndFunction

Function OnBossDown(Actor who)
	if downing || fateOpen || !who || who == keptFollower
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
	Message menu = None
	if raid
		menu = RaidFateMenu()
	else
		menu = FateMenu()
	endif
	if !menu
		downing = false
		Debug.Notification("The fate menu is missing.")
		return
	endif
	fateOpen = true
	int choice = menu.Show()
	fateOpen = false
	downing = false
	if choice < 0
		return
	endif
	if raid
		if choice == 0
			ResolveServitude(who, true)
		else
			ResolveSlay(who, true)
		endif
	elseif choice == 0
		ResolveServitude(who, false)
	elseif choice == 1
		ResolveAlliance(who)
	else
		ResolveSlay(who, false)
	endif
EndFunction

Function ResolveServitude(Actor who, bool fromRaid)
	if !who
		return
	endif
	string name = who.GetDisplayName()
	Actor sworn = SwearDominion(who)
	if !sworn
		if !plantedBanner || bannerCarried
			Debug.Notification("Plant your banner before she can swear.")
		else
			Debug.Notification("The oath fails.")
		endif
		return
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
EndFunction

Function ResolveAlliance(Actor who)
	ReleaseMuster()
	MakePeaceful(who, false)
	ActorBase base = who.GetActorBase()
	if base
		base.SetEssential(false)
		base.SetProtected(false)
	endif
	who.SetNoBleedoutRecovery(false)
	allyBoss = who
	allyName = bossName
	if allyName == ""
		allyName = who.GetDisplayName()
	endif
	PacifyGarrison()
	ClearFortCorpses()
	corpsesCleared = true
	alliance = true
	occupied = true
	hires = 0
	raidSpawned = false
	raidAttacking = false
	raidAtGameTime = Utility.GetCurrentGameTime() + RespawnDays
	RestoreCall()
	Debug.Notification(allyName + " holds the fort for you. Speak to her to hire guards.")
	Note("alliance with " + allyName + ". raid in " + (RespawnDays * 24.0) + "h.")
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

Function Recruit(Actor who)
	Actor follower = who.PlaceActorAtMe(who.GetActorBase())
	if follower && follower != who
		if ModelIsDown(follower)
			Race picked = who.GetRace()
			if !picked || IsBeastRace(picked)
				picked = RandomNonBeastRace()
			endif
			if !picked || IsBeastRace(picked)
				picked = NordRace()
			endif
			if picked && !IsBeastRace(picked) && !follower.Is3DLoaded()
				follower.SetRace(picked)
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
	if BanditFaction
		who.RemoveFromFaction(BanditFaction)
	endif
	Faction raidFac = RaidFaction()
	if raidFac
		who.RemoveFromFaction(raidFac)
	endif
	Faction allies = AllyFaction()
	if allies
		who.AddToFaction(allies)
	endif
	Actor player = Game.GetPlayer()
	if player
		who.SetRelationshipRank(player, 4)
	endif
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
			base.SetEssential(true)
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

Function MaintainAlliance()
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
	if HireTwo() < 1
		Debug.Notification(allyName + " has no one left to hire.")
		return
	endif
	player.RemoveItem(gold, 500, false, None)
	hires += 1
	Debug.Notification(allyName + " hires two more defenders.")
EndFunction

int Function HireTwo()
	int hired = 0
	hired += HireFrom(0x00000832, 2)
	if hired < 2
		hired += HireFrom(0x00000833, 2 - hired)
	endif
	return hired
EndFunction

int Function HireFrom(int listId, int want)
	RefreshParty()
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs || want <= 0
		return 0
	endif
	int hired = 0
	int i = 0
	while i < refs.GetSize() && hired < want
		Actor who = refs.GetAt(i) as Actor
		if who && who != keptFollower && (who.IsDisabled() || who.IsDead())
			bool woman = (listId == 0x00000833)
			Wake(who, false, woman)
			MakePeaceful(who, false)
			hired += 1
		endif
		i += 1
	endwhile
	return hired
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
	raidBossName = RollName(woman)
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
	ScrubBeast(BossRef)
	ScrubBeast(WallEastF)
	ScrubBeast(WallWestF)
	ScrubBeast(YardFireF)
	ScrubBeast(YardChairF)
	ScrubBeast(HallBenchF)
	ScrubBeast(BossRefF)
	ScrubBeast(RaidBossActor(false))
	ScrubBeast(RaidBossActor(true))
	ScrubBeastList(0x00000832)
	ScrubBeastList(0x00000833)
	ScrubBeastList(0x0000085B)
	ScrubBeastList(0x0000085C)
	FormList bearers = BannerBearers()
	if bearers
		int i = 0
		while i < bearers.GetSize()
			ScrubBeast(bearers.GetAt(i) as Actor)
			i += 1
		endwhile
	endif
EndFunction
