Scriptname DW_Watch extends DW_Fate
{
    Fort Greymoor, once clear, is taken by a named warlord after RespawnDays.
    The loop stays asleep until the player plants a banner. Fighters are a
    mix of gender and non-beast race. FemalesOnly (default) forces the boss
    to be a woman. She does not die when beaten. She yields, and the player
    speaks the choice: servitude, alliance, or execution.

    Servitude gives her a Ring of Dominion and sends a copy of her to the
    banner. She is not a follower. Call to Arms summons ring wearers who are
    not followers and they follow the player. A foe in the same cell and in
    reach is the moment they enter combat. The compass marks the enemy, not
    the sworn. With no boss they return to the banner after a short while.
    While a boss stands they stay until that boss is gone.

    The garrison is five in the keep and ten on the walls, gates, and
    courtyard. A later rank or a larger party adds a few more outside.
    Alliance keeps her at the fort. She is friendly and clears non-essential
    corpses. Fifteen guards spawn at once: ten outside (six warriors, three
    archers, one mage) and five in the keep (three warriors, one archer, one
    mage). Archers and mages take the high posts. They are their own faction,
    in fixed kits, and they do not turn on the player, followers, or sworn
    warlords. A fallen guard is replaced when a raid is driven off. Contract
    posts can hire more guards at the same time.
    Instead of another garrison, a raid spawns outside and attacks once the
    player is near or fast-travels in. Their target is the allied boss.
    A quest marks that warlord until they are beaten. The fate choice is
    servitude or execution. The sworn warlords then go back to the banner
    that is planted now, not the spot where they were first created. The
    ally stays.

    Only one enemy warlord is ever enabled. After she falls, the respawn
    timer runs out on its own and the next garrison appears wherever the
    player is standing. A new name will not match a warlord who is still
    around. Call to Arms is a shout-slot power. While a boss stands, the horn
    stays silent until she falls.

    CombatScale (MCM, 1.0 is normal) multiplies the health and damage of
    spawned fighters and the enemy warlord. Skyrim's difficulty still changes
    the damage the player deals and takes, and it also scales that health.
}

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
	if fateOpen || downing || pendingFate != 0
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
	if alliance || !occupied || pendingFate != 0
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
