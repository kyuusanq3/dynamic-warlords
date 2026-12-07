Scriptname DW_Muster extends Quest
{Call kit, muster, homes, and stuck rescue.}

DW_MainController Property Main Auto

; Last poll position of each active warlord, so someone who never moves can
; be pulled back onto solid ground. Index matches the active muster list.
float[] lastX
float[] lastY
int[] stuckTicks

Function GrantCallKit()
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	if !Main.GetCallGranted()
		Spell plant = Main.PlantSpell()
		Armor ring = Main.DominionRing()
		if plant
			player.AddSpell(plant, false)
		endif
		if ring
			player.AddItem(ring, 1, false)
		endif
		Main.SetCallGranted(true)
	endif
	SyncCallPower()
EndFunction

Function SyncCallPower()
	Actor player = Game.GetPlayer()
	Spell horn = Main.CallSpell()
	if !player || !horn
		return
	endif
	if Main.GetCallSpent()
		if player.HasSpell(horn)
			player.UnequipSpell(horn, 0)
			player.UnequipSpell(horn, 1)
			player.UnequipSpell(horn, 2)
			player.RemoveSpell(horn)
		endif
		return
	endif
	if !player.HasSpell(horn)
		player.AddSpell(horn, false)
	endif
	player.SetVoiceRecoveryTime(0.0)
	if !Main.GetCallOnVoice()
		player.UnequipSpell(horn, 0)
		player.UnequipSpell(horn, 1)
		player.EquipSpell(horn, 2)
		Main.SetCallOnVoice(true)
	endif
EndFunction

Function SpendCall(bool holdUntilBoss = true)
	Main.SetCallSpent(true)
	Main.SetCallOnVoice(false)
	SyncCallPower()
	if holdUntilBoss
		Debug.Notification("The horn falls silent until the warlord falls.")
	endif
EndFunction

Function RestoreCall()
	if !Main.GetCallSpent()
		return
	endif
	Main.SetCallSpent(false)
	Main.SetCallOnVoice(false)
	SyncCallPower()
	Debug.Notification("Call to Arms is ready.")
EndFunction

bool Function WarlordEventActive()
	Actor enemy = MusterEnemy()
	if !enemy
		return false
	endif
	if Main.GetHuntShown() || Main.GetRaidShown()
		return true
	endif
	Actor player = Game.GetPlayer()
	if !player
		return false
	endif
	if Main.IsFortLocation(player.GetCurrentLocation())
		return true
	endif
	float dist = player.GetDistance(enemy)
	if dist > 100.0 && dist < 6000.0
		return true
	endif
	; The boss can still be outside that range while the warband is already
	; on the player. Escort mode would leave the sworn warlords unaggressive.
	if player.IsInCombat()
		return true
	endif
	if HostileNear(player)
		return true
	endif
	return false
EndFunction

bool Function HostileNear(Actor player)
	if !player
		return false
	endif
	Cell here = player.GetParentCell()
	if !here
		return false
	endif
	int refKind = 62
	int n = here.GetNumRefs(62)
	if n <= 0
		refKind = 43
		n = here.GetNumRefs(43)
	endif
	int i = 0
	while i < n
		Actor a = here.GetNthRef(i, refKind) as Actor
		if a && a != player && Main.IsEnemy(a, player) && !Main.IsSwornActor(a)
			float dist = player.GetDistance(a)
			if dist > 0.0 && dist < 3000.0
				return true
			endif
		endif
		i += 1
	endwhile
	return false
EndFunction

ObjectReference Function MusterRally()
	if Main.GetOccupied() && !Main.GetAlliance() && Main.GetLiveBoss() && !Main.GetLiveBoss().IsDead() && !Main.GetLiveBoss().IsDisabled()
		return Main.RallyMarker()
	endif
	return None
EndFunction

Actor Function MusterEnemy()
	if Main.GetAlliance()
		Actor raid = Main.GetRaidBoss()
		if raid && !raid.IsDead() && !raid.IsDisabled()
			return raid
		endif
		return None
	endif
	if Main.GetOccupied() && Main.GetLiveBoss() && !Main.GetLiveBoss().IsDead() && !Main.GetLiveBoss().IsDisabled()
		return Main.GetLiveBoss()
	endif
	return None
EndFunction

Function AnnounceCalled(Actor who)
	if !who
		return
	endif
	bool marked = false
	if Main.GetAlliance() && MusterEnemy()
		DW_Raid raid = Main.RaidQuest()
		if raid
			marked = raid.MarkSummoned(who)
		endif
	else
		DW_Hunt hunt = Main.HuntQuest()
		if hunt
			marked = hunt.MarkSummoned(who)
		endif
	endif
	if marked
		Main.PlaySummonEffect(who)
	endif
EndFunction

int Function ReleaseMuster()
	Main.SetEscorting(false)
	Main.SetEscortPolls(0)
	ClearStuckTrack()
	DW_Hunt hunt = Main.HuntQuest()
	if hunt
		hunt.ClearSummoned()
	endif
	DW_Raid raid = Main.RaidQuest()
	if raid
		raid.ClearSummoned()
	endif
	FormList active = Main.ActiveMuster()
	if !active
		return 0
	endif
	int sent = 0
	int i = active.GetSize() - 1
	while i >= 0
		Actor who = active.GetAt(i) as Actor
		Form entry = active.GetAt(i)
		if who
			Main.DropMusterSpell(who)
			Faction muster = Main.MusterFaction()
			if muster
				who.RemoveFromFaction(muster)
			endif
			if Main.GetPlantedBanner() && !Main.GetBannerCarried() && !BlocksReturn(who) && !who.IsDead()
				CalmSworn(who)
				SendHome(who, i)
				sent += 1
			endif
		endif
		if entry
			active.RemoveAddedForm(entry)
		endif
		i -= 1
	endwhile
	return sent
EndFunction

; The bleedout release runs while the raider is still a target, and the muster
; effect can walk them back. Call this again once that target is gone.

Function SendSwornHome()
	int sent = ReleaseMuster()
	sent += AnchorHomes()
	if sent > 0
		Debug.Notification("Your sworn warlords return to the banner.")
		Debug.Trace("[DW] sworn sent home " + sent)
	endif
EndFunction

Function SettleHomes()
	AnchorHomes()
EndFunction

int Function GatherHome()
	if !Main.GetPlantedBanner() || Main.GetBannerCarried()
		return 0
	endif
	FormList bearers = Main.BannerBearers()
	FormList active = Main.ActiveMuster()
	if !bearers
		return 0
	endif
	int sent = 0
	int i = 0
	int n = bearers.GetSize()
	while i < n
		Actor who = bearers.GetAt(i) as Actor
		if who && !who.IsDead() && !who.IsDisabled() && !BlocksReturn(who)
			if !active || active.Find(who) < 0
				float dist = who.GetDistance(Main.GetPlantedBanner())
				if dist <= 0.0 || dist > 900.0
					SendHome(who, i)
					sent += 1
				endif
			endif
		endif
		i += 1
	endwhile
	return sent
EndFunction

Function SendHome(Actor who, int slot)
	if !who || !Main.GetPlantedBanner() || Main.GetBannerCarried()
		return
	endif
	CalmSworn(who)
	who.StopCombat()
	who.StopCombatAlarm()
	; Follow can leave the teammate flag set. The old home package then walked
	; them back to where they were first placed, which is not this banner.
	who.SetPlayerTeammate(false, false)
	PointBanner()
	ObjectReference banner = Main.GetPlantedBanner()
	Main.MoveNear(who, banner, slot)
	if banner && banner.Is3DLoaded()
		Main.SettleNear(who, banner)
	else
		who.EvaluatePackage()
	endif
EndFunction

Function PointBanner()
	ObjectReference banner = Main.GetPlantedBanner()
	Quest home = Main.BannerHomeQuest()
	if !banner || !home
		return
	endif
	if !home.IsRunning()
		home.Start()
	endif
	ReferenceAlias slot = home.GetAlias(0) as ReferenceAlias
	if slot
		slot.ForceRefTo(banner)
	endif
EndFunction

bool Function BlocksReturn(Actor who)
	if !who
		return true
	endif
	Faction followers = Main.FollowerFaction()
	if followers && who.IsInFaction(followers)
		return true
	endif
	return false
EndFunction

; Put every sworn warlord on the banner that is standing now. A distance
; check treated the fort interior as "already home" and left them there.

int Function AnchorHomes()
	if !Main.GetPlantedBanner() || Main.GetBannerCarried()
		return 0
	endif
	FormList bearers = Main.BannerBearers()
	FormList active = Main.ActiveMuster()
	if !bearers
		return 0
	endif
	int sent = 0
	int i = 0
	int n = bearers.GetSize()
	while i < n
		Actor who = bearers.GetAt(i) as Actor
		if who && !who.IsDead() && !who.IsDisabled() && !BlocksReturn(who)
			if !active || active.Find(who) < 0
				SendHome(who, i)
				sent += 1
			endif
		endif
		i += 1
	endwhile
	return sent
EndFunction

Function EnsureStuckTrack()
	if !lastX || !lastY || !stuckTicks
		lastX = new float[20]
		lastY = new float[20]
		stuckTicks = new int[20]
		return
	endif
	if lastX.Length < 20
		lastX = new float[20]
		lastY = new float[20]
		stuckTicks = new int[20]
	endif
EndFunction

Function ClearStuckTrack()
	lastX = None
	lastY = None
	stuckTicks = None
EndFunction

Function ClearStuckSlot(int slot)
	if slot < 0 || slot >= 20 || !stuckTicks || !lastX || !lastY
		return
	endif
	stuckTicks[slot] = 0
	lastX[slot] = 0.0
	lastY[slot] = 0.0
EndFunction

; Buried (or never loaded), or standing still far from the player for three
; polls. Either way the warlord is not on walkable ground.

bool Function NeedsRescue(Actor who, int slot)
	Actor player = Game.GetPlayer()
	if !who || !player || who.IsDead()
		return false
	endif
	if Main.LandedBadly(who, player)
		ClearStuckSlot(slot)
		Debug.Trace("[DW] sworn warlord was buried, pulling " + who.GetDisplayName())
		return true
	endif
	if slot < 0 || slot >= 20 || !who.Is3DLoaded()
		return false
	endif
	EnsureStuckTrack()
	float x = who.GetPositionX()
	float y = who.GetPositionY()
	float dx = x - lastX[slot]
	float dy = y - lastY[slot]
	bool fresh = lastX[slot] == 0.0 && lastY[slot] == 0.0
	lastX[slot] = x
	lastY[slot] = y
	if fresh || who.IsInCombat()
		stuckTicks[slot] = 0
		return false
	endif
	float dist = who.GetDistance(player)
	if dist > 600.0 && dx * dx + dy * dy < 900.0
		stuckTicks[slot] = stuckTicks[slot] + 1
	else
		stuckTicks[slot] = 0
	endif
	if stuckTicks[slot] < 3
		return false
	endif
	ClearStuckSlot(slot)
	Debug.Trace("[DW] sworn warlord was stuck, pulling " + who.GetDisplayName())
	return true
EndFunction

Function AdvanceMuster()
	FormList active = Main.ActiveMuster()
	if !active || active.GetSize() < 1
		Main.SetEscorting(false)
		Main.SetEscortPolls(0)
		if Main.GetCallSpent() && MusterEnemy() && !Main.GetDowning() && !Main.GetFateOpen()
			RestoreCall()
		endif
		return
	endif
	PromoteEscort()
	if Main.GetEscorting()
		TickEscort(active)
		return
	endif
	if !MusterEnemy()
		; Boss is gone but the muster list still has people — send them home.
		ReleaseMuster()
		return
	endif
	int alive = 0
	int i = 0
	int n = active.GetSize()
	while i < n
		Actor who = active.GetAt(i) as Actor
		if who && !who.IsDead() && !who.IsDisabled()
			alive += 1
			Armor ring = Main.DominionRing()
			Keyword token = Main.CallToken()
			if ring && token && who.GetParentCell() && !who.WornHasKeyword(token)
				who.EquipItem(ring, false, true)
			endif
			AnnounceCalled(who)
			if NeedsRescue(who, i)
				Main.PullToPlayer(who, i, true)
			endif
			if who.GetParentCell()
				PursueBoss(who)
			endif
		endif
		i += 1
	endwhile
	if alive < 1 && Main.GetCallSpent() && !Main.GetDowning() && !Main.GetFateOpen()
		RestoreCall()
	endif
EndFunction

Function PromoteEscort()
	if !Main.GetEscorting() || !WarlordEventActive()
		return
	endif
	FormList active = Main.ActiveMuster()
	Main.SetEscorting(false)
	Main.SetEscortPolls(0)
	Debug.Notification("Your sworn warlords join the fight.")
	Debug.Trace("[DW] escort joined the warlord fight")
	Main.PullEscortToPlayer(active)
	if !active
		return
	endif
	int i = 0
	int n = active.GetSize()
	while i < n
		Actor who = active.GetAt(i) as Actor
		if who && !who.IsDead() && !who.IsDisabled() && who.GetParentCell()
			Main.JoinMuster(who, true)
			PursueBoss(who)
		endif
		i += 1
	endwhile
EndFunction

Function TickEscort(FormList active)
	if !active
		return
	endif
	Main.SetEscortPolls(Main.GetEscortPolls() - 1)
	if Main.GetEscortPolls() <= 0 || !Main.GetPlantedBanner() || Main.GetBannerCarried()
		Debug.Notification("Your sworn warlords return to the banner.")
		Debug.Trace("[DW] escort ended")
		ReleaseMuster()
		RestoreCall()
		return
	endif
	int alive = 0
	int i = 0
	int n = active.GetSize()
	while i < n
		Actor who = active.GetAt(i) as Actor
		if who && !who.IsDead() && !who.IsDisabled()
			alive += 1
			Armor ring = Main.DominionRing()
			Keyword token = Main.CallToken()
			if ring && token && who.GetParentCell() && !who.WornHasKeyword(token)
				who.EquipItem(ring, false, true)
			endif
			Faction muster = Main.MusterFaction()
			if muster && !who.IsInFaction(muster)
				who.AddToFaction(muster)
			endif
			who.SetActorValue("Aggression", 0)
			who.SetActorValue("Confidence", 4)
			who.SetActorValue("Assistance", 1)
			if NeedsRescue(who, i)
				Main.PullToPlayer(who, i, true)
			else
				Main.PullToPlayer(who, i)
			endif
		endif
		i += 1
	endwhile
	if alive < 1
		Debug.Trace("[DW] escort ended, none left")
		ReleaseMuster()
		RestoreCall()
	endif
EndFunction

Function PursueBoss(Actor who)
	; Downing stays set through the yield wait. A bleeding raider is still
	; MusterEnemy until the raid is dismissed, and this effect was walking
	; the sworn warlords back to the fort after they had been sent home.
	if Main.GetEscorting() || Main.GetDowning() || Main.GetFateOpen() || !who || who.IsDead() || who.IsDisabled() || !who.GetParentCell()
		return
	endif
	Actor enemy = MusterEnemy()
	if !enemy || enemy.IsBleedingOut()
		return
	endif
	; Aggressive, not very aggressive. Enemy factions cover bandits and raiders.
	; Very aggressive would hunt neutral townsfolk once the sight radius is on.
	who.SetActorValue("Aggression", 1)
	who.SetActorValue("Confidence", 4)
	who.SetActorValue("Assistance", 2)
	; The hall is a different cell. Pathing does not cross that door, and moving
	; them onto the boss while the interior is unloaded does not stick. Once the
	; player is in the boss's cell, bring the sworn warlord to the player's side.
	if Main.BringToBoss(who, enemy)
		return
	endif
	Actor player = Game.GetPlayer()
	Actor current = who.GetCombatTarget()
	if SameCellFoe(who, current) && current != enemy
		; Already on a real foe. Still draw if the follow package left them sheathed.
		Engage(who, current)
		return
	endif
	if who.IsInCombat() && current && !SameCellFoe(who, current)
		who.StopCombat()
	endif
	; Prefer whoever the player is already fighting, then the nearest hostile
	; in this cell, and only then path toward the warlord.
	if player
		Actor playerTarget = player.GetCombatTarget()
		if SameCellFoe(who, playerTarget) && playerTarget != enemy && !Main.IsSwornActor(playerTarget)
			Engage(who, playerTarget)
			return
		endif
	endif
	Actor foe = NearbyFoe(who, enemy)
	if foe
		Engage(who, foe)
		return
	endif
	; PathToReference blocks until arrival. A warlord who could not reach the
	; boss held the poll forever, and no raid timer was checked after that.
	; Evaluating the follow package here puts the calm walk back under the fight.
	Engage(who, enemy)
EndFunction

Function Engage(Actor who, Actor foe)
	if !who || !foe || who.IsDead() || foe.IsDead() || foe.IsDisabled()
		return
	endif
	if who.IsInCombat() && who.GetCombatTarget() == foe
		return
	endif
	who.StartCombat(foe)
	if !foe.IsInCombat()
		foe.StartCombat(who)
	endif
EndFunction

bool Function SameCellFoe(Actor who, Actor foe)
	if !who || !foe || foe == who || foe.IsDead() || foe.IsDisabled() || foe.IsBleedingOut()
		return false
	endif
	Cell here = who.GetParentCell()
	if !here || foe.GetParentCell() != here
		return false
	endif
	Actor player = Game.GetPlayer()
	if !player || !Main.IsEnemy(foe, player) || Main.IsSwornActor(foe)
		return false
	endif
	return true
EndFunction

Actor Function NearbyFoe(Actor who, Actor boss)
	Actor player = Game.GetPlayer()
	if !who || !player
		return None
	endif
	Actor best = None
	float bestDist = 2800.0
	Cell here = who.GetParentCell()
	if !here
		return None
	endif
	int refKind = 62
	int n = here.GetNumRefs(62)
	if n <= 0
		refKind = 43
		n = here.GetNumRefs(43)
	endif
	int i = 0
	while i < n
		Actor a = here.GetNthRef(i, refKind) as Actor
		if a && a != who && a != boss && a != player && Main.IsEnemy(a, player) && !Main.IsSwornActor(a)
			float dist = who.GetDistance(a)
			if dist > 0.0 && dist < bestDist
				bestDist = dist
				best = a
			endif
		endif
		i += 1
	endwhile
	return best
EndFunction

Function CalmSworn(Actor who)
	if !Main.IsSwornActor(who)
		return
	endif
	who.SetActorValue("Aggression", 0)
	who.SetActorValue("Assistance", 0)
	who.SetActorValue("Confidence", 2)
	if Main.BanditFaction
		who.RemoveFromFaction(Main.BanditFaction)
	endif
	Faction raidFac = Main.RaidFaction()
	if raidFac
		who.RemoveFromFaction(raidFac)
	endif
	Faction allies = Main.AllyFaction()
	if allies
		who.RemoveFromFaction(allies)
	endif
	FormList active = Main.ActiveMuster()
	bool marching = active && active.Find(who) >= 0
	Faction muster = Main.MusterFaction()
	if muster && !marching
		who.RemoveFromFaction(muster)
	endif
	Faction home = Main.SwornFaction()
	if home && !who.IsInFaction(home)
		who.AddToFaction(home)
	endif
	Actor player = Game.GetPlayer()
	if player
		who.SetRelationshipRank(player, 4)
	endif
	if !marching
		who.StopCombat()
		who.StopCombatAlarm()
		Main.SheathDrawn(who)
	endif
	if Main.SwornEssential
		ActorBase base = who.GetActorBase()
		if base
			base.SetProtected(false)
			base.SetEssential(true)
		endif
		who.SetNoBleedoutRecovery(false)
	endif
EndFunction
