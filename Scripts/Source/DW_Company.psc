Scriptname DW_Company extends DW_Roster
{Banner, swearing a boss, and Call to Arms. Lives on the controller quest.}

; Set while the blow-horn idle still owns the voice slot. The update takes the
; spell off. A reload spends the call instead of placing anyone again.
bool callStepping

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
		SettleHomes()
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
			SettleHomes()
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
		SettleHomes()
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
	PointBanner()
	Main.MoveNear(copy, Main.GetPlantedBanner(), slot)
	; Pool faces are written while the body is down, then raised. Enabling
	; first would build a skeleton and tear it down inside that pass.
	if Main.IsPoolBase(copy.GetActorBase())
		Main.PaintSwornFace(copy, true)
	else
		Main.RaiseModel(copy)
	endif
	copy.EvaluatePackage()
	return copy
EndFunction

Function CallToArms()
	if callStepping
		Debug.Notification("The call is still going out.")
		return
	endif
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
	SoundHorn()
	Main.TryBeginHunt()
	Main.TryBeginRaid()
	Actor player = Game.GetPlayer()
	int eligible = CountCall(bearers, active)
	if !player || eligible < 1
		Message quiet = Main.NoOneMessage()
		if quiet
			quiet.Show()
		endif
		return
	endif
	ClearCalledMarks()
	ClearStuckTrack()
	if MusterEnemy()
		Main.SetEscortPolls(0)
	else
		Main.SetEscortPolls(120)
	endif
	int sent = 0
	int i = 0
	int n = bearers.GetSize()
	while i < n && sent < 20
		Actor who = bearers.GetAt(i) as Actor
		if who && Main.CanMuster(who) && active.Find(who) < 0
			Main.MoveNear(who, player, sent)
			active.AddForm(who)
			RememberBearer(who)
			Main.JoinMuster(who)
			who.EvaluatePackage()
			sent += 1
		endif
		i += 1
	endwhile
	Debug.Notification("Your sworn warlords answer.")
	Debug.Trace("[DW] call to arms, " + sent)
	callStepping = true
	RegisterForSingleUpdate(4.0)
EndFunction

int Function CountCall(FormList bearers, FormList active)
	int eligible = 0
	int i = 0
	int n = bearers.GetSize()
	while i < n && eligible < 20
		Actor who = bearers.GetAt(i) as Actor
		if who && Main.CanMuster(who) && active.Find(who) < 0
			eligible += 1
		endif
		i += 1
	endwhile
	return eligible
EndFunction

Function ClearCalledMarks()
	DW_Hunt hunt = Main.HuntQuest()
	if hunt
		hunt.ClearSummoned()
	endif
	DW_Raid raid = Main.RaidQuest()
	if raid
		raid.ClearSummoned()
	endif
EndFunction

; Voice cast still owns the player's behavior graph when the effect starts.
; Drop that clip, then start the blast and the blow-horn idle with no wait
; between them. The bodies are placed by the caller before this returns.
Function SoundHorn()
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	player.InterruptCast()
	Main.BlowHorn(player)
EndFunction

; RegisterForSingleUpdate does not survive a load. The bodies are already
; placed, so a reload only takes the spell off the voice slot.
Function RecoverCall()
	if !callStepping
		return
	endif
	FinishHorn()
EndFunction

Event OnUpdate()
	if !callStepping
		return
	endif
	FinishHorn()
EndEvent

; UnequipSpell while the blow-horn idle is playing snaps the player back to
; the default idle. This runs after that motion, or immediately on load.
Function FinishHorn()
	callStepping = false
	bool hold = false
	if MusterEnemy()
		hold = true
	endif
	SpendCall(hold)
EndFunction
