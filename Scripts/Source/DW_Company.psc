Scriptname DW_Company extends Quest
{Banner, muster, and the sworn roster. Lives on the controller quest.}

DW_MainController Property Main Auto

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

Function ToggleBanner()
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	if !SpotAllowsBanner(player)
		Debug.Notification("You cannot plant your banner here.")
		return
	endif
	Activator base = Main.BannerBase()
	if !base
		Debug.Notification("The banner is missing.")
		return
	endif
	DropExtraBanners()
	if !Main.GetPlantedBanner()
		Main.SetPlantedBanner(player.PlaceAtMe(base, 1, true, false))
	endif
	if !Main.GetPlantedBanner()
		Debug.Notification("The banner will not stand.")
		return
	endif
	RaiseBanner(player)
	Main.GetPlantedBanner().Enable()
	Main.SetBannerCarried(false)
	if !Main.GetBannerStarted()
		Main.SetBannerStarted(true)
		Debug.Notification("The forts will not stay quiet.")
	else
		GatherHome()
		Debug.Notification("Your banner is planted.")
	endif
EndFunction

Function RaiseBanner(Actor player)
	if !Main.GetPlantedBanner() || !player
		return
	endif
	; WRJovaskrBanner hangs about 179 units below its origin. Lift so the
	; foot sits on the ground instead of the cloth burying itself.
	Main.GetPlantedBanner().MoveTo(player, 80.0, 0.0, 190.0, true)
	Main.GetPlantedBanner().SetPosition(Main.GetPlantedBanner().GetPositionX(), Main.GetPlantedBanner().GetPositionY(), player.GetPositionZ() + 190.0)
	Main.SetBannerLifted(true)
EndFunction

Function SettleBanner()
	DropExtraBanners()
	if !Main.GetPlantedBanner()
		return
	endif
	Main.SetBannerCarried(false)
	if Main.GetPlantedBanner().IsDisabled()
		Main.GetPlantedBanner().Enable()
	endif
	if !Main.GetBannerLifted()
		Main.GetPlantedBanner().SetPosition(Main.GetPlantedBanner().GetPositionX(), Main.GetPlantedBanner().GetPositionY(), Main.GetPlantedBanner().GetPositionZ() + 190.0)
		Main.SetBannerLifted(true)
	endif
EndFunction

; The script can forget which banner it placed. A later plant then leaves the
; old one standing. Keep the original ref, because sworn actors sandbox to it,
; and drop every other copy.
Function DropExtraBanners()
	Activator base = Main.BannerBase()
	Actor player = Game.GetPlayer()
	if !base || !player
		return
	endif
	ObjectReference keep = Main.GetPlantedBanner()
	if keep && keep.GetBaseObject() != base
		keep = None
		Main.SetPlantedBanner(None)
	endif
	ObjectReference[] found = new ObjectReference[4]
	int n = 0
	n = CollectBanners(player, base, found, n)
	if keep
		ObjectReference anchor = FirstOther(found, n, keep)
		if anchor
			float x = keep.GetPositionX()
			float y = keep.GetPositionY()
			float z = keep.GetPositionZ()
			float ax = keep.GetAngleX()
			float ay = keep.GetAngleY()
			float az = keep.GetAngleZ()
			anchor.MoveTo(keep)
			anchor.SetAngle(ax, ay, az)
			anchor.SetPosition(x, y, z)
			DiscardBanner(keep)
			int i = 0
			while i < n
				if found[i] && found[i] != anchor
					DiscardBanner(found[i])
				endif
				i += 1
			endwhile
			Main.SetPlantedBanner(anchor)
			Main.SetBannerStarted(true)
			Main.SetBannerLifted(true)
			Main.SetBannerCarried(false)
			Debug.Notification("The extra banner is gone.")
			Debug.Trace("[DW] kept the original banner, removed the duplicate")
			GatherHome()
		endif
		return
	endif
	if n < 1
		return
	endif
	ObjectReference adopted = ClosestBanner(found, n, player)
	int j = 0
	while j < n
		if found[j] && found[j] != adopted
			DiscardBanner(found[j])
		endif
		j += 1
	endwhile
	Main.SetPlantedBanner(adopted)
	Main.SetBannerStarted(true)
	Main.SetBannerLifted(true)
	Main.SetBannerCarried(false)
	Debug.Trace("[DW] reclaimed the planted banner")
	if n > 1
		Debug.Notification("The extra banner is gone.")
		GatherHome()
	endif
EndFunction

int Function CollectBanners(Actor player, Activator base, ObjectReference[] found, int n)
	n = CollectCell(player.GetParentCell(), base, found, n)
	int gx = -2
	while gx <= 2
		int gy = -2
		while gy <= 2
			float x = player.GetPositionX() + (gx * 4096.0)
			float y = player.GetPositionY() + (gy * 4096.0)
			ObjectReference hit = Game.FindClosestReferenceOfType(base, x, y, player.GetPositionZ(), 3000.0)
			n = RememberBanner(found, n, hit, base)
			gy += 1
		endwhile
		gx += 1
	endwhile
	return n
EndFunction

int Function CollectCell(Cell here, Activator base, ObjectReference[] found, int n)
	if !here
		return n
	endif
	int count = here.GetNumRefs(24)
	int i = 0
	while i < count
		n = RememberBanner(found, n, here.GetNthRef(i, 24) as ObjectReference, base)
		i += 1
	endwhile
	return n
EndFunction

int Function RememberBanner(ObjectReference[] found, int n, ObjectReference hit, Activator base)
	if !hit || !found || !base || n >= found.Length
		return n
	endif
	if hit.GetBaseObject() != base
		return n
	endif
	int i = 0
	while i < n
		if found[i] == hit
			return n
		endif
		i += 1
	endwhile
	found[n] = hit
	return n + 1
EndFunction

ObjectReference Function FirstOther(ObjectReference[] found, int n, ObjectReference keep)
	int i = 0
	while i < n
		if found[i] && found[i] != keep
			return found[i]
		endif
		i += 1
	endwhile
	return None
EndFunction

ObjectReference Function ClosestBanner(ObjectReference[] found, int n, Actor player)
	ObjectReference best = None
	float bestDist = 0.0
	int i = 0
	while i < n
		ObjectReference hit = found[i]
		if hit
			float dist = player.GetDistance(hit)
			if !best || dist < bestDist
				best = hit
				bestDist = dist
			endif
		endif
		i += 1
	endwhile
	return best
EndFunction

Function DiscardBanner(ObjectReference banner)
	if !banner
		return
	endif
	banner.DisableNoWait(false)
	banner.Delete()
EndFunction

bool Function SpotAllowsBanner(Actor player)
	Cell here = player.GetParentCell()
	if !here || here.IsInterior()
		return false
	endif
	if Main.IsFortLocation(player.GetCurrentLocation())
		return false
	endif
	Keyword city = Main.CityKeyword()
	Location loc = player.GetCurrentLocation()
	if city && loc && loc.HasKeyword(city)
		return false
	endif
	if Main.BossRef
		float dist = player.GetDistance(Main.BossRef)
		if dist > 100.0 && dist < 12000.0
			return false
		endif
	endif
	return true
EndFunction

Actor Function SwearDominion(Actor who)
	if !who || !Main.GetPlantedBanner() || Main.GetBannerCarried()
		return None
	endif
	ActorBase swornBase = ClaimSwornBase(who)
	if !swornBase
		return None
	endif
	Actor copy = Main.GetPlantedBanner().PlaceActorAtMe(swornBase)
	if !copy
		copy = who.PlaceActorAtMe(swornBase)
	endif
	if !copy || copy == who
		return None
	endif
	if !Main.ModelIsDown(copy)
		Debug.Trace("[DW] SwearDominion, copy 3D stayed loaded; skip race swap.")
	endif
	if !RememberBearer(copy)
		Main.SafeDelete(copy)
		Debug.Notification("Your banner is already full.")
		return None
	endif
	if !copy.Is3DLoaded()
		if copy.IsDead() || copy.IsBleedingOut()
			copy.Resurrect()
		endif
		if !copy.Is3DLoaded()
			Main.ApplyRace(copy, true)
		endif
		ActorBase copyBase = copy.GetActorBase()
		if Main.IsPoolBase(copyBase)
			Main.RollSwornLooks(copy, false)
		elseif copyBase && copyBase.GetSex() == 1
			Main.ApplyHair(copy, true)
		endif
	endif
	string name = who.GetDisplayName()
	if name != ""
		copy.SetDisplayName(name, true)
	endif
	copy.SetNoBleedoutRecovery(false)
	Main.Heal(copy)
	who.SetNoBleedoutRecovery(false)
	Main.DropModel(who)
	CalmSworn(copy)
	Armor ring = Main.DominionRing()
	if ring
		copy.AddItem(ring, 1, true)
		copy.EquipItem(ring, false, true)
	endif
	FormList bearers = Main.BannerBearers()
	int slot = 0
	if bearers
		if bearers.Find(copy) < 0
			bearers.AddForm(copy)
		endif
		slot = bearers.GetSize()
	endif
	Main.MoveNear(copy, Main.GetPlantedBanner(), slot)
	Main.RaiseModel(copy)
	copy.EvaluatePackage()
	; Run the full sworn-face pass so the new warlord gets mod hair, HPH
	; brows/eyes, and a proper race-specific HPH face if the mods are
	; installed. Without this the sworn copy kept the vanilla pool look.
	if Main.IsPoolBase(copy.GetActorBase())
		Main.PaintSwornFace(copy, true)
	endif
	return copy
EndFunction

Function CallToArms()
	if Main.GetCallSpent()
		Debug.Notification("Call to Arms has already been sounded.")
		return
	endif
	if !Main.GetBannerStarted() || !Main.GetPlantedBanner() || Main.GetBannerCarried()
		Debug.Notification("Plant your banner.")
		return
	endif
	FormList bearers = Main.BannerBearers()
	FormList active = Main.ActiveMuster()
	if !bearers || !active
		return
	endif
	Main.TryBeginHunt()
	bool fighting = WarlordEventActive()
	Main.SetEscorting(!fighting)
	if Main.GetEscorting()
		Main.SetEscortPolls(120)
	else
		Main.SetEscortPolls(0)
	endif
	int sent = 0
	int i = 0
	int n = bearers.GetSize()
	while i < n && sent < 20
		Actor who = bearers.GetAt(i) as Actor
		if Main.CanMuster(who) && active.Find(who) < 0
			active.AddForm(who)
			RememberBearer(who)
			Main.JoinMuster(who, fighting)
			Actor player = Game.GetPlayer()
			if player
				Main.MoveNear(who, player, sent)
			endif
			who.EvaluatePackage()
			Main.AnnounceSummon(who)
			sent += 1
			if sent == 1
				string name = who.GetDisplayName()
				if name == ""
					name = "Your sworn warlord"
				endif
				if fighting
					Debug.Notification(name + " answers the call.")
				else
					Debug.Notification(name + " walks with you.")
				endif
			endif
			if sent < 20
				Utility.Wait(0.15)
			endif
		endif
		i += 1
	endwhile
	if sent < 1
		Main.SetEscorting(false)
		Main.SetEscortPolls(0)
		Message quiet = Main.NoOneMessage()
		if quiet
			quiet.Show()
		endif
	else
		if sent > 1
			if fighting
				Debug.Notification("Your sworn warlords answer. Follow the markers.")
			else
				Debug.Notification("Your sworn warlords walk with you.")
			endif
		endif
		if fighting
			Debug.Trace("[DW] call to arms, fight")
		else
			Debug.Trace("[DW] call to arms, escort")
		endif
		SpendCall(fighting)
	endif
EndFunction

bool Function WarlordEventActive()
	if !MusterEnemy()
		return false
	endif
	if Main.GetHuntShown()
		return true
	endif
	Actor player = Game.GetPlayer()
	if !player || !Main.GetLiveBoss()
		return false
	endif
	if Main.IsFortLocation(player.GetCurrentLocation())
		return true
	endif
	float dist = player.GetDistance(Main.GetLiveBoss())
	if dist > 100.0 && dist < 6000.0
		return true
	endif
	return false
EndFunction

ObjectReference Function MusterRally()
	if Main.GetOccupied() && !Main.GetAlliance() && Main.GetLiveBoss() && !Main.GetLiveBoss().IsDead() && !Main.GetLiveBoss().IsDisabled()
		return Main.RallyMarker()
	endif
	return None
EndFunction

Actor Function MusterEnemy()
	if Main.GetOccupied() && !Main.GetAlliance() && Main.GetLiveBoss() && !Main.GetLiveBoss().IsDead() && !Main.GetLiveBoss().IsDisabled()
		return Main.GetLiveBoss()
	endif
	return None
EndFunction

Function ReleaseMuster()
	Main.SetEscorting(false)
	Main.SetEscortPolls(0)
	DW_Hunt hunt = Main.HuntQuest()
	if hunt
		hunt.ClearSummoned()
	endif
	FormList active = Main.ActiveMuster()
	if !active
		return
	endif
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
			if Main.GetPlantedBanner() && !Main.GetBannerCarried() && !Main.IsFollowerActor(who) && !who.IsDead()
				CalmSworn(who)
				SendHome(who, i)
			endif
		endif
		if entry
			active.RemoveAddedForm(entry)
		endif
		i -= 1
	endwhile
EndFunction

Function GatherHome()
	if !Main.GetPlantedBanner() || Main.GetBannerCarried()
		return
	endif
	FormList bearers = Main.BannerBearers()
	FormList active = Main.ActiveMuster()
	if !bearers
		return
	endif
	int i = 0
	int n = bearers.GetSize()
	while i < n
		Actor who = bearers.GetAt(i) as Actor
		if who && !who.IsDead() && !who.IsDisabled() && !Main.IsFollowerActor(who)
			if !active || active.Find(who) < 0
				float dist = who.GetDistance(Main.GetPlantedBanner())
				if dist <= 0.0 || dist > 900.0
					SendHome(who, i)
				endif
			endif
		endif
		i += 1
	endwhile
EndFunction

Function SendHome(Actor who, int slot)
	if !who || !Main.GetPlantedBanner() || Main.GetBannerCarried()
		return
	endif
	CalmSworn(who)
	who.StopCombat()
	who.StopCombatAlarm()
	Main.MoveNear(who, Main.GetPlantedBanner(), slot)
	who.EvaluatePackage()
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
			Main.AnnounceSummon(who)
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
			Main.PullToPlayer(who, i)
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
	if Main.GetEscorting() || !who || who.IsDead() || who.IsDisabled() || !who.GetParentCell()
		return
	endif
	Actor enemy = MusterEnemy()
	if !enemy
		return
	endif
	who.SetActorValue("Aggression", 2)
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
			who.StartCombat(playerTarget)
			return
		endif
	endif
	Actor foe = NearbyFoe(who, enemy)
	if foe
		who.StartCombat(foe)
		return
	endif
	Cell bossCell = enemy.GetParentCell()
	Cell ourCell = who.GetParentCell()
	if bossCell && ourCell == bossCell
		float dist = who.GetDistance(enemy)
		if dist <= 0.0 || dist > 450.0
			who.PathToReference(enemy, 1.0)
		endif
	else
		who.PathToReference(enemy, 1.0)
	endif
	who.StartCombat(enemy)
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

Function AdoptBearers()
	if !Main.GetBannerRoster() || Main.GetBannerRoster().Length < 16
		Main.SetBannerRoster(new Actor[16])
	endif
	FormList bearers = Main.BannerBearers()
	if !bearers
		return
	endif
	int i = 0
	int n = bearers.GetSize()
	while i < n
		Actor who = bearers.GetAt(i) as Actor
		RememberBearer(who)
		CalmSworn(who)
		i += 1
	endwhile
EndFunction

Function CalmSworn(Actor who)
	if !Main.IsSwornActor(who)
		return
	endif
	who.SetActorValue("Aggression", 0)
	who.SetActorValue("Assistance", 0)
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
	endif
EndFunction

bool Function RememberBearer(Actor who)
	if !who || !who.GetParentCell()
		return false
	endif
	if !Main.GetBannerRoster() || Main.GetBannerRoster().Length < 16
		Main.SetBannerRoster(new Actor[16])
	endif
	int i = 0
	int empty = -1
	while i < Main.GetBannerRoster().Length
		if Main.GetBannerRoster()[i] == who
			return true
		endif
		if empty < 0 && !Main.GetBannerRoster()[i]
			empty = i
		endif
		i += 1
	endwhile
	if empty < 0
		return false
	endif
	Main.SetRosterAt(empty, who)
	return true
EndFunction

ActorBase Function ClaimSwornBase(Actor who)
	bool woman = false
	ActorBase current = None
	if who
		current = who.GetActorBase()
	endif
	if current && current.GetSex() == 1
		woman = true
	endif
	int i = 0
	while i < 16
		ActorBase candidate = Main.PoolBase(woman, i)
		if candidate && candidate != current && !BaseInUse(candidate)
			return candidate
		endif
		i += 1
	endwhile
	return Main.SwornBase(who)
EndFunction

bool Function BaseInUse(ActorBase candidate)
	if !candidate
		return true
	endif
	FormList bearers = Main.BannerBearers()
	if bearers
		int i = 0
		while i < bearers.GetSize()
			Actor who = bearers.GetAt(i) as Actor
			if who && who.GetActorBase() == candidate
				return true
			endif
			i += 1
		endwhile
	endif
	if Main.GetBannerRoster()
		int j = 0
		while j < Main.GetBannerRoster().Length
			Actor listed = Main.GetBannerRoster()[j]
			if listed && listed.GetActorBase() == candidate
				return true
			endif
			j += 1
		endwhile
	endif
	return false
EndFunction

int Function ListSworn()
	if !Main.GetSwornCache() || Main.GetSwornCache().Length < 16
		Main.SetSwornCache(new Actor[16])
	endif
	Main.SetSwornListed(0)
	FormList bearers = Main.BannerBearers()
	if bearers
		int i = 0
		while i < bearers.GetSize()
			AddListedSworn(bearers.GetAt(i) as Actor)
			i += 1
		endwhile
	endif
	if Main.GetBannerRoster()
		int j = 0
		while j < Main.GetBannerRoster().Length
			AddListedSworn(Main.GetBannerRoster()[j])
			j += 1
		endwhile
	endif
	return Main.GetSwornListed()
EndFunction

Function AddListedSworn(Actor who)
	if !who || who.IsDead() || Main.GetSwornListed() >= 16 || !Main.IsSwornActor(who)
		return
	endif
	int i = 0
	while i < Main.GetSwornListed()
		if Main.GetSwornCache()[i] == who
			return
		endif
		i += 1
	endwhile
	Main.SetSwornAt(Main.GetSwornListed(), who)
	Main.SetSwornListed(Main.GetSwornListed() + 1)
EndFunction

Actor Function ListedSworn(int index)
	if !Main.GetSwornCache() || index < 0 || index >= Main.GetSwornListed()
		return None
	endif
	return Main.GetSwornCache()[index]
EndFunction

bool Function RenameSworn(Actor who, string name)
	if !who || !Main.IsSwornActor(who)
		return false
	endif
	if StringUtil.GetLength(name) > 40
		name = StringUtil.Substring(name, 0, 40)
	endif
	if name == ""
		Debug.Notification("The name is empty.")
		return false
	endif
	if name != who.GetDisplayName() && Main.NameTaken(name)
		Debug.Notification("Another warlord already bears that name.")
		return false
	endif
	who.SetDisplayName(name, true)
	Debug.Notification(name)
	return true
EndFunction

bool Function RandomizeSwornName(Actor who)
	if !who || !Main.IsSwornActor(who)
		return false
	endif
	ActorBase base = who.GetActorBase()
	bool woman = base && base.GetSex() == 1
	string name = Main.RollName(woman, who.GetRace(), false)
	if name == ""
		return false
	endif
	who.SetDisplayName(name, true)
	Debug.Notification(name)
	return true
EndFunction

Actor Function RandomizeSwornAppearance(Actor who)
	if !who || !Main.IsSwornActor(who)
		return who
	endif
	bool wasUp = !who.IsDisabled()
	who = EnsureUniqueSworn(who)
	if !who
		return None
	endif
	if !Main.IsPoolBase(who.GetActorBase())
		if Main.ModelIsDown(who)
			Main.ApplyRace(who, true)
			Debug.Notification("No free face is left. Only the race changed.")
		else
			Debug.Notification("That body is still loaded. Try again in a moment.")
		endif
		if wasUp
			Main.RaiseModel(who)
		endif
		return who
	endif
	if !Main.ModelIsDown(who)
		if wasUp
			Main.RaiseModel(who)
		endif
		Debug.Notification("That body is still loaded. Try again in a moment.")
		return who
	endif
	Main.RollSwornLooks(who, true)
	if !Main.IsBeastRace(who.GetRace())
		; A previous roll stored mod parts on this base. Enabling that list
		; builds a head the game will not draw, so the body is invisible.
		Main.RestoreVanillaHead(who)
	endif
	if wasUp
		Main.RaiseModel(who)
		who.EvaluatePackage()
	endif
	; SetRace puts the race hair back on when the body loads. The mod hair
	; has to be written after that, or the vanilla style is what shows.
	Main.PaintSwornFace(who, wasUp)
	string shown = who.GetDisplayName()
	if shown == ""
		shown = "The warlord"
	endif
	Debug.Notification(shown + " takes a new face.")
	return who
EndFunction

Actor Function EnsureUniqueSworn(Actor who)
	if !who || Main.IsPoolBase(who.GetActorBase())
		return who
	endif
	if !Main.IsSwornActor(who)
		return who
	endif
	ActorBase fresh = ClaimSwornBase(who)
	if !fresh || !Main.IsPoolBase(fresh)
		return who
	endif
	Actor copy = who.PlaceActorAtMe(fresh)
	if !copy || copy == who
		return who
	endif
	if !copy.GetParentCell()
		Main.SafeDelete(copy)
		return who
	endif
	if !SwapBearer(who, copy)
		Main.SafeDelete(copy)
		return who
	endif
	string name = who.GetDisplayName()
	if name != ""
		copy.SetDisplayName(name, true)
	endif
	if Main.ModelIsDown(copy) && !copy.Is3DLoaded()
		if copy.IsDead() || copy.IsBleedingOut()
			copy.Resurrect()
		endif
		Main.ApplyRace(copy, true)
	endif
	FormList active = Main.ActiveMuster()
	bool marching = active && active.Find(who) >= 0
	if marching
		active.RemoveAddedForm(who)
		if active.Find(copy) < 0
			active.AddForm(copy)
		endif
	endif
	CalmSworn(copy)
	if marching
		Main.JoinMuster(copy, WarlordEventActive())
	endif
	Armor ring = Main.DominionRing()
	if ring
		copy.AddItem(ring, 1, true)
		copy.EquipItem(ring, false, true)
	endif
	DW_Hunt hunt = Main.HuntQuest()
	if hunt
		hunt.RetargetSummon(who, copy)
	endif
	Main.DropMusterSpell(who)
	Main.DropModel(who)
	Main.SafeDelete(who)
	return copy
EndFunction

bool Function SwapBearer(Actor oldWho, Actor newWho)
	if !newWho
		return false
	endif
	if !Main.GetBannerRoster() || Main.GetBannerRoster().Length < 16
		Main.SetBannerRoster(new Actor[16])
	endif
	int slot = -1
	int empty = -1
	int i = 0
	while i < Main.GetBannerRoster().Length
		if Main.GetBannerRoster()[i] == newWho
			slot = i
		elseif Main.GetBannerRoster()[i] == oldWho && slot < 0
			slot = i
		elseif empty < 0 && !Main.GetBannerRoster()[i]
			empty = i
		endif
		i += 1
	endwhile
	if slot < 0
		slot = empty
	endif
	if slot < 0
		return false
	endif
	Main.SetRosterAt(slot, newWho)
	FormList bearers = Main.BannerBearers()
	if bearers
		bearers.RemoveAddedForm(oldWho)
		if bearers.Find(newWho) < 0
			bearers.AddForm(newWho)
		endif
	endif
	return true
EndFunction
