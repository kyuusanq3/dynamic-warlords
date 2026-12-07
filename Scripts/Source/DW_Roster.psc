Scriptname DW_Roster extends DW_Muster
{Sworn roster: names, faces, and bearer copies.}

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
	AnchorHomes()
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
	; Parts are written on the base while the model is down. PaintSwornFace
	; raises the body again when it was already up.
	Main.PaintSwornFace(who, wasUp)
	if wasUp
		who.EvaluatePackage()
	endif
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
	DW_Raid raid = Main.RaidQuest()
	if raid
		raid.RetargetSummon(who, copy)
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
