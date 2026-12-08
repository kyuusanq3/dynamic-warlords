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

int Function ReleaseMuster()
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
		Main.SetEscortPolls(0)
		if Main.GetCallSpent() && MusterEnemy() && !Main.GetDowning() && !Main.GetFateOpen()
			RestoreCall()
		endif
		return
	endif
	Actor boss = MusterEnemy()
	if boss
		; A boss owns this outing. The countdown is only for a call with no boss.
		Main.SetEscortPolls(0)
	elseif Main.GetEscortPolls() > 0
		Main.SetEscortPolls(Main.GetEscortPolls() - 1)
		if Main.GetEscortPolls() <= 0 || !Main.GetPlantedBanner() || Main.GetBannerCarried()
			Debug.Notification("Your sworn warlords return to the banner.")
			Debug.Trace("[DW] muster ended, no boss")
			ReleaseMuster()
			RestoreCall()
			return
		endif
	else
		; The boss they were called for is gone.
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
			if NeedsRescue(who, i)
				Main.PullToPlayer(who, i, true)
			endif
		endif
		i += 1
	endwhile
	if alive < 1 && Main.GetCallSpent() && !Main.GetDowning() && !Main.GetFateOpen()
		RestoreCall()
	endif
EndFunction

Function PursueBoss(Actor who)
	; Downing stays set through the yield wait. A bleeding raider is still
	; MusterEnemy until the raid is dismissed, and moving them here was
	; walking the sworn warlords back to the fort after they had been sent home.
	if Main.GetDowning() || Main.GetFateOpen() || !who || who.IsDead() || who.IsDisabled() || !who.GetParentCell()
		return
	endif
	Actor enemy = MusterEnemy()
	if enemy && !enemy.IsBleedingOut()
		; The hall is a different cell. Once the player is in there, put the
		; sworn warlord on the player's side. Combat waits until someone is in reach.
		Main.BringToBoss(who, enemy)
	endif
	if who.IsInCombat()
		return
	endif
	Actor foe = NearbyFoe(who, enemy)
	if foe
		Engage(who, foe)
	endif
EndFunction

Function Engage(Actor who, Actor foe)
	if !who || !foe || who.IsDead() || foe.IsDead() || foe.IsDisabled() || foe.IsBleedingOut()
		return
	endif
	if !FoeInReach(who, foe)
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

bool Function FoeInReach(Actor who, Actor foe)
	if !SameCellFoe(who, foe)
		return false
	endif
	float dist = who.GetDistance(foe)
	return dist > 0.0 && dist <= 1800.0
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

; Same cell and within 1800. An enemy already targeting this warlord wins.
; Otherwise the nearest hostile, including the raid boss once she is in reach.
Actor Function NearbyFoe(Actor who, Actor boss)
	Actor player = Game.GetPlayer()
	if !who || !player
		return None
	endif
	Actor attacker = None
	float attackerDist = 1800.0
	Actor nearest = None
	float nearestDist = 1800.0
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
		if FoeInReach(who, a) && a != player
			float dist = who.GetDistance(a)
			if dist <= nearestDist
				nearestDist = dist
				nearest = a
			endif
			if a.GetCombatTarget() == who && dist <= attackerDist
				attackerDist = dist
				attacker = a
			endif
		endif
		i += 1
	endwhile
	if attacker
		return attacker
	endif
	if nearest
		return nearest
	endif
	if boss && FoeInReach(who, boss)
		return boss
	endif
	return None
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
