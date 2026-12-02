Scriptname DW_MainController extends Quest
{
    Dynamic Warlords controller.

    Fort Greymoor, once clear, is taken by a named warlord after RespawnDays.
    Fighters are a mix of gender and race. FemalesOnly (default) forces the
    boss to be a woman of a non-beast race. She does not die when beaten: she
    stays down, and the player chooses servitude, alliance, or execution.

    Alliance keeps her at the fort. She is friendly, clears non-essential
    corpses, and will take 500 gold to hire two more friendly fighters.
    Instead of another garrison, a raid spawns outside and attacks once the
    player is near or fast-travels in. Their target is the allied boss.
    A beaten raid boss gets the same choice without Alliance.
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
bool wakingRaid
bool downing
bool fateOpen
Actor keptFollower
bool corpsesCleared
int hires

Event OnInit()
	if !helloShown
		Debug.Notification("Dynamic Warlords loaded.")
		Debug.Trace("[DW] OnInit: controller started.")
		helloShown = true
	endif
	StartPoll()
	Note("quest init. " + StatusText())
	Tick()
EndEvent

Function OnGameReload()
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
	if !pollNoted
		pollNoted = true
		Note("poll running. " + StatusText())
	endif
	heartbeat += 1
	if heartbeat >= 12
		heartbeat = 0
		Debug.Trace("[DW] heartbeat " + StatusText())
	endif
	Tick()
	RegisterForSingleUpdate(5.0)
EndEvent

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

Function Note(string msg)
	Debug.Trace("[DW] " + msg)
	Debug.Notification("DW: " + msg)
EndFunction

; ---- Phase 1 core loop --------------------------------------------------------
Function Tick()
	if !TargetLocation
		Debug.Trace("[DW] Tick: TargetLocation missing.")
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
		Actor waitingPlayer = Game.GetPlayer()
		if waitingPlayer && IsFortLocation(waitingPlayer.GetCurrentLocation())
			int stillHere = CountHostiles(waitingPlayer)
			if stillHere > 0
				waitingToRespawn = false
				emptyScans = 0
				Note("wait cancelled, hostiles=" + stillHere)
				return
			endif
		endif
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
	if !waitingToRespawn || occupied || alliance
		return
	endif
	float elapsed = Utility.GetCurrentGameTime() - clearedAtGameTime
	if elapsed + 0.002 < RespawnDays
		return
	endif
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	if IsFortLocation(player.GetCurrentLocation())
		if !respawnReadyNotified
			respawnReadyNotified = true
			Note("leave the fort. the garrison moves in behind you.")
		endif
		return
	endif
	if BossRef
		float dist = player.GetDistance(BossRef)
		if dist > 100.0 && dist < 12000.0
			if !respawnReadyNotified
				respawnReadyNotified = true
				Note("garrison waits until you are farther away. dist=" + dist)
			endif
			return
		endif
	endif
	Occupy()
EndFunction

Function SetFemalesOnly(bool enabled)
	FemalesOnly = enabled
EndFunction

Function Occupy()
	occupationRank += 1
	huntShown = false
	wakingRaid = false
	DismissGarrison()
	WakeActive()
	waitingToRespawn = false
	occupied = true
	alliance = false
	clearedAtGameTime = 0.0
	TargetLocation.SetCleared(false)
	Note(TookNote())
EndFunction

string Function TookNote()
	return bossName + " took the fort. Rank " + occupationRank + ", " + fighters + " fighters."
EndFunction

Function WakeActive()
	fighters = 0
	fighters += WakeMixed(WallEast, WallEastF, false)
	fighters += WakeMixed(WallWest, WallWestF, false)
	fighters += WakeMixed(YardFire, YardFireF, false)
	fighters += WakeMixed(YardChair, YardChairF, false)
	fighters += WakeMixed(HallBench, HallBenchF, false)
	fighters += WakeMixed(BossRef, BossRefF, true)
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
	endif
	if !pick || pick == keptFollower
		return 0
	endif
	return Wake(pick, isBoss, woman)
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
	garrison.MoveToMyEditorLocation()
	ApplyRace(garrison, isBoss)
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
	garrison.EnableNoWait(false)
	garrison.EvaluatePackage()
	return 1
EndFunction

Function HoldDown(Actor garrison)
	ActorBase base = garrison.GetActorBase()
	if base
		base.SetEssential(true)
		base.SetProtected(false)
	endif
	garrison.SetNoBleedoutRecovery(true)
EndFunction

Function ApplyRace(Actor garrison, bool isBoss)
	FormList list = None
	if isBoss && FemalesOnly
		list = NonBeastRaces()
	else
		list = AllRaces()
	endif
	if !list || list.GetSize() <= 0
		return
	endif
	Race picked = list.GetAt(Utility.RandomInt(0, list.GetSize() - 1)) as Race
	if picked
		garrison.SetRace(picked)
	endif
EndFunction

int Function ExtraCount()
	int extra = occupationRank - 1
	if extra < 0
		extra = 0
	endif
	if extra > 7
		extra = 7
	endif
	return extra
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
	Dismiss(WallEast)
	Dismiss(WallWest)
	Dismiss(YardFire)
	Dismiss(YardChair)
	Dismiss(HallBench)
	Dismiss(BossRef)
	Dismiss(WallEastF)
	Dismiss(WallWestF)
	Dismiss(YardFireF)
	Dismiss(YardChairF)
	Dismiss(HallBenchF)
	Dismiss(BossRefF)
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
		garrison.DisableNoWait(false)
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

Function ScaleActor(Actor garrison, bool isBoss)
	float scale = RankScale()
	float healthMult = scale
	float damageMult = scale
	float speed = 100.0 + ((occupationRank - 1) * 3.0)
	if speed > 124.0
		speed = 124.0
	endif
	if speed < 100.0
		speed = 100.0
	endif
	if isBoss
		healthMult = scale * 1.65
		if bossTrait == 0 || bossTrait == 11
			healthMult *= 1.25
		elseif bossTrait == 3 || bossTrait == 9
			healthMult *= 1.15
		elseif bossTrait == 5
			healthMult *= 1.20
			damageMult *= 1.20
		elseif bossTrait == 6
			healthMult *= 1.10
		elseif bossTrait == 7
			healthMult *= 1.10
		endif
		if bossTrait == 1
			damageMult *= 1.35
		elseif bossTrait == 4 || bossTrait == 7
			damageMult *= 1.15
		elseif bossTrait == 8
			damageMult *= 1.20
		elseif bossTrait == 10
			damageMult *= 1.25
		elseif bossTrait == 11
			damageMult *= 1.10
		endif
		if bossTrait == 2
			speed = 140.0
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
	garrison.SetActorValue("Health", want)
	garrison.SetActorValue("AttackDamageMult", damageMult)
	if isBoss || occupationRank > 1
		float skill = (occupationRank - 1) * 8.0
		if skill < 0.0
			skill = 0.0
		endif
		garrison.SetActorValue("OneHanded", garrison.GetBaseActorValue("OneHanded") + skill)
		garrison.SetActorValue("TwoHanded", garrison.GetBaseActorValue("TwoHanded") + skill)
		garrison.SetActorValue("Block", garrison.GetBaseActorValue("Block") + skill)
		float marks = skill
		if isBoss && bossTrait == 4
			marks += 25.0
		endif
		garrison.SetActorValue("Marksman", garrison.GetBaseActorValue("Marksman") + marks)
		garrison.SetActorValue("SpeedMult", speed)
	endif
EndFunction

string Function RollName(bool woman)
	string[] first
	if woman
		first = FemaleNames()
	else
		first = MaleNames()
	endif
	string[] epithet = Epithets()
	int guard = 0
	string rolled = ""
	while guard < 6
		int fi = Utility.RandomInt(0, first.Length - 1)
		int ei = Utility.RandomInt(0, epithet.Length - 1)
		rolled = first[fi] + " " + epithet[ei]
		bossTrait = ei
		if rolled != lastBossName
			lastBossName = rolled
			return rolled
		endif
		guard += 1
	endwhile
	lastBossName = rolled
	return rolled
EndFunction

string[] Function FemaleNames()
	string[] names = new string[16]
	names[0] = "Hrolda"
	names[1] = "Brynja"
	names[2] = "Signe"
	names[3] = "Ragnhild"
	names[4] = "Vigdis"
	names[5] = "Thora"
	names[6] = "Alfhild"
	names[7] = "Ylva"
	names[8] = "Torunn"
	names[9] = "Svanhild"
	names[10] = "Ingifr"
	names[11] = "Disa"
	names[12] = "Katla"
	names[13] = "Liv"
	names[14] = "Eirika"
	names[15] = "Helga"
	return names
EndFunction

string[] Function MaleNames()
	string[] names = new string[16]
	names[0] = "Krag"
	names[1] = "Torvik"
	names[2] = "Hrogar"
	names[3] = "Brogar"
	names[4] = "Halvar"
	names[5] = "Jorund"
	names[6] = "Skuli"
	names[7] = "Vidar"
	names[8] = "Hakon"
	names[9] = "Ivar"
	names[10] = "Njall"
	names[11] = "Leif"
	names[12] = "Arne"
	names[13] = "Calder"
	names[14] = "Stenvar"
	names[15] = "Ulf"
	return names
EndFunction

string[] Function Epithets()
	string[] names = new string[12]
	names[0] = "the Bloodied"
	names[1] = "the Flayer"
	names[2] = "the Swift"
	names[3] = "the Warded"
	names[4] = "the Hunter"
	names[5] = "the Brute"
	names[6] = "the Pale"
	names[7] = "the Red"
	names[8] = "the Thorn"
	names[9] = "the Ashen"
	names[10] = "the Grinning"
	names[11] = "the Iron"
	return names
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

DW_Hunt Function HuntQuest()
	return Game.GetFormFromFile(0x00000822, "DynamicWarlords.esp") as DW_Hunt
EndFunction

Function FinishHunt()
	DW_Hunt hunt = HuntQuest()
	if hunt
		hunt.Finish()
	endif
	huntShown = false
EndFunction

Function TryBeginHunt()
	if huntShown || !liveBoss || liveBoss.IsDead() || liveBoss.IsBleedingOut()
		return
	endif
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	bool close = IsFortLocation(player.GetCurrentLocation())
	if !close
		float dist = player.GetDistance(liveBoss)
		if dist > 100.0 && dist < 6000.0
			close = true
		endif
	endif
	if !close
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
		return
	endif
	huntShown = true
	Debug.Trace("[DW] hunt marked " + bossName + " rank " + occupationRank)
EndFunction

; ---- Defeat and fate ----------------------------------------------------------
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
	downing = true
	who.SetNoBleedoutRecovery(true)
	who.StopCombat()
	if !raid
		FinishHunt()
	endif
	Utility.Wait(1.2)
	if !who || who.IsDead()
		downing = false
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
	Recruit(who)
	if fromRaid
		EndAlliance()
	else
		DismissGarrison()
		liveBoss = None
		occupied = false
	endif
	Debug.Notification(who.GetDisplayName() + " swears to serve you.")
	BeginWait("Servitude.")
EndFunction

Function ResolveAlliance(Actor who)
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
	Debug.Notification(allyName + " holds the fort for you. Speak to her to hire guards.")
	Note("alliance with " + allyName + ". raid in " + (RespawnDays * 24.0) + "h.")
EndFunction

Function ResolveSlay(Actor who, bool fromRaid)
	string name = who.GetDisplayName()
	ExecuteVictim(who)
	if fromRaid
		EndAlliance()
	else
		DismissGarrison()
		liveBoss = None
		occupied = false
	endif
	Debug.Notification("You execute " + name + ".")
	BeginWait("Executed.")
EndFunction

Function Recruit(Actor who)
	Actor follower = who.PlaceActorAtMe(who.GetActorBase())
	if follower && follower != who
		follower.SetRace(who.GetRace())
		string name = who.GetDisplayName()
		if name != ""
			follower.SetDisplayName(name, true)
		endif
		if follower.IsDead()
			follower.Resurrect()
		endif
		follower.SetNoBleedoutRecovery(false)
		Heal(follower)
		who.SetNoBleedoutRecovery(false)
		who.DisableNoWait(false)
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

Function ExecuteVictim(Actor victim)
	if !victim
		return
	endif
	Actor player = Game.GetPlayer()
	victim.SetNoBleedoutRecovery(false)
	Heal(victim)
	Utility.Wait(0.4)
	ActorBase base = victim.GetActorBase()
	if base
		base.SetEssential(false)
		base.SetProtected(false)
	endif
	if player
		Idle killIdle = ExecutionIdle(ExecutionIndex(player))
		bool played = false
		if killIdle
			played = player.PlayIdleWithTarget(killIdle, victim)
		endif
		if played
			Utility.Wait(1.4)
		endif
	endif
	if victim && !victim.IsDead()
		victim.Kill(player)
	endif
EndFunction

int Function ExecutionIndex(Actor player)
	int hand = player.GetEquippedItemType(1)
	if hand <= 0 || hand == 10
		hand = player.GetEquippedItemType(0)
	endif
	if hand == 5
		return 2
	elseif hand == 6
		return 3
	elseif hand == 7
		return 4
	elseif (hand >= 1 && hand <= 4) || hand == 8
		return 1
	endif
	return 0
EndFunction

Idle Function ExecutionIdle(int index)
	FormList idles = Game.GetFormFromFile(0x00000854, "DynamicWarlords.esp") as FormList
	if !idles || index < 0 || index >= idles.GetSize()
		return None
	endif
	return idles.GetAt(index) as Idle
EndFunction

Function Heal(Actor who)
	if !who
		return
	endif
	float max = who.GetActorValueMax("Health")
	if max < 1.0
		max = who.GetBaseActorValue("Health")
	endif
	if max < 1.0
		max = 100.0
	endif
	who.SetActorValue("Health", max)
EndFunction

; ---- Alliance, hire, raid -----------------------------------------------------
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
	Actor player = Game.GetPlayer()
	Actor probe = RaidBossActor(false)
	if player && probe
		float dist = player.GetDistance(probe)
		if dist > 100.0 && dist < 2500.0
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
	bossTrait = raidTrait
	wakingRaid = true
	Actor boss = RaidBossActor(woman)
	Dismiss(RaidBossActor(!woman))
	Wake(boss, true, woman)
	wakingRaid = false
	bossTrait = savedTrait
	int count = 3
	if occupationRank > 1
		count = 2 + occupationRank
	endif
	if count > 6
		count = 6
	endif
	WakeRaidMooks(count)
	raidSpawned = true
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
					who.DisableNoWait(false)
				endif
			endif
		endif
		i += 1
	endwhile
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

Faction Function RaidFaction()
	return Game.GetFormFromFile(0x00000851, "DynamicWarlords.esp") as Faction
EndFunction

Faction Function FollowerFaction()
	return Game.GetFormFromFile(0x0005C84E, "Skyrim.esm") as Faction
EndFunction

Message Function FateMenu()
	return Game.GetFormFromFile(0x00000855, "DynamicWarlords.esp") as Message
EndFunction

Message Function RaidFateMenu()
	return Game.GetFormFromFile(0x00000856, "DynamicWarlords.esp") as Message
EndFunction

Message Function HireMenu()
	return Game.GetFormFromFile(0x00000857, "DynamicWarlords.esp") as Message
EndFunction

MiscObject Function GoldItem()
	return Game.GetFormFromFile(0x0000000F, "Skyrim.esm") as MiscObject
EndFunction
