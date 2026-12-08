Scriptname DW_Ally extends DW_Wake
{Pacify the fort, post its guards, and keep the party friendly.}

float calmedAt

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
	if raidFac && who.IsInFaction(raidFac)
		who.RemoveFromFaction(raidFac)
		who.SetFactionRank(raidFac, -1)
		who.EvaluatePackage()
	endif
	Faction allies = AllyFaction()
	if allies && !who.IsInFaction(allies)
		who.AddToFaction(allies)
	endif
	Actor player = Game.GetPlayer()
	if player
		; Rank 4 assists like a lover and copies a drawn weapon. Followers keep it.
		if follower
			who.SetRelationshipRank(player, 4)
		else
			who.SetRelationshipRank(player, 1)
		endif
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
	who.SetActorValue("Confidence", 3)
	who.StopCombat()
	who.StopCombatAlarm()
	SheathDrawn(who)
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
	who.IgnoreFriendlyHits(true)
	StopFriendlyFight(who)
EndFunction

bool Function IsFriendlyToFort(Actor who)
	if !who || who == Game.GetPlayer()
		return false
	endif
	if who.IsPlayerTeammate() || who == allyBoss || who == keptFollower
		return true
	endif
	if InFaction(who, FollowerFaction()) || InFaction(who, PotentialFollowerFaction())
		return true
	endif
	if InFaction(who, SwornFaction()) || InFaction(who, MusterFaction())
		return true
	endif
	if InFaction(who, AllyFaction()) || InFaction(who, GuardFaction())
		return true
	endif
	return false
EndFunction

; Rank 3 is friend. Rank -3 is enemy and overrides the friend faction, so a
; caravan the player turns on stays a legal target. A remembered enemy is not
; written back to friend if the hostility check flickers.

Function ReleaseIfFriend(Actor who, Actor them)
	if !who || !them || who == them || them == Game.GetPlayer()
		return
	endif
	if who.GetRelationshipRank(them) <= -3
		return
	endif
	Actor player = Game.GetPlayer()
	if player && them.IsHostileToActor(player)
		return
	endif
	if who.GetRelationshipRank(them) < 3
		who.SetRelationshipRank(them, 3)
	endif
	if them.GetRelationshipRank(who) < 3
		them.SetRelationshipRank(who, 3)
	endif
	Actor foe = who.GetCombatTarget()
	bool aiming = foe == them || them.GetCombatTarget() == who
	if !aiming
		return
	endif
	if foe == them
		who.StopCombat()
		who.StopCombatAlarm()
	endif
	if them.GetCombatTarget() == who
		them.StopCombat()
		them.StopCombatAlarm()
	endif
	who.EvaluatePackage()
	Debug.Trace("[DW] stood down from " + them.GetDisplayName())
EndFunction

Function MarkPlayerEnemy(Actor them)
	Actor player = Game.GetPlayer()
	if !them || !player || them == player || them.IsDead()
		return
	endif
	if !them.IsHostileToActor(player) || IsFriendlyToFort(them)
		return
	endif
	RememberEnemy(allyBoss, them)
	if fortGuards
		int i = 0
		while i < fortGuards.Length
			RememberEnemy(fortGuards[i], them)
			i += 1
		endwhile
	endif
	Actor[] roster = GetBannerRoster()
	if roster
		int r = 0
		while r < roster.Length
			RememberEnemy(roster[r], them)
			r += 1
		endwhile
	endif
	FormList bearers = BannerBearers()
	if !bearers
		return
	endif
	int b = 0
	while b < bearers.GetSize()
		RememberEnemy(bearers.GetAt(b) as Actor, them)
		b += 1
	endwhile
EndFunction

Function RememberEnemy(Actor who, Actor them)
	if !who || !them || who.IsDead() || who.IsDisabled()
		return
	endif
	if who.GetRelationshipRank(them) > -3
		who.SetRelationshipRank(them, -3)
	endif
EndFunction

Function RefreshFriendFactions()
	FormList friends = FriendFactions()
	if !friends
		return
	endif
	Faction guards = GuardFaction()
	Faction allies = AllyFaction()
	Faction sworn = SwornFaction()
	int i = 0
	int n = friends.GetSize()
	while i < n
		Faction other = friends.GetAt(i) as Faction
		if other
			int reaction = 3
			if other.GetCrimeGold() > 0
				reaction = 1
			endif
			SetFriendReaction(guards, other, reaction)
			SetFriendReaction(allies, other, reaction)
			SetFriendReaction(sworn, other, reaction)
		endif
		i += 1
	endwhile
EndFunction

Function SetFriendReaction(Faction ours, Faction other, int reaction)
	if !ours || !other
		return
	endif
	if ours.GetReaction(other) != reaction
		ours.SetReaction(other, reaction)
	endif
EndFunction

bool Function InFaction(Actor who, Faction group)
	if !who || !group
		return false
	endif
	return who.GetFactionRank(group) >= 0
EndFunction

Function StopFriendlyFight(Actor who)
	if !who || who.IsDead() || who.IsDisabled()
		return
	endif
	Actor target = who.GetCombatTarget()
	if !target || !IsFriendlyToFort(target)
		return
	endif
	who.StopCombat()
	who.StopCombatAlarm()
	if target.GetCombatTarget() == who
		target.StopCombat()
		target.StopCombatAlarm()
	endif
	if who.GetRelationshipRank(target) < 3
		who.SetRelationshipRank(target, 3)
	endif
	if target.GetRelationshipRank(who) < 3
		target.SetRelationshipRank(who, 3)
	endif
	Debug.Trace("[DW] broke up a fight with " + target.GetDisplayName())
EndFunction

Function EnsureFortGuardSlots()
	if !fortGuards || fortGuards.Length < 15
		fortGuards = new Actor[15]
	endif
	if !guardRoles || guardRoles.Length < 15
		guardRoles = new int[15]
	endif
	if !guardAnchors || guardAnchors.Length < 15
		guardAnchors = new ObjectReference[15]
	endif
EndFunction

bool Function AssignGuardSlots()
	FormList highOut = GuardPosts(0)
	FormList lowOut = GuardPosts(1)
	FormList highKeep = GuardPosts(2)
	FormList lowKeep = GuardPosts(3)
	if !highOut || highOut.GetSize() < 6
		return false
	endif
	if !lowOut || lowOut.GetSize() < 4
		return false
	endif
	if !highKeep || highKeep.GetSize() < 1
		return false
	endif
	if !lowKeep || lowKeep.GetSize() < 4
		return false
	endif
	int[] order = new int[6]
	int i = 0
	while i < 6
		order[i] = i
		i += 1
	endwhile
	i = 5
	while i > 0
		int j = Utility.RandomInt(0, i)
		int swap = order[i]
		order[i] = order[j]
		order[j] = swap
		i -= 1
	endwhile
	; Outside: 3 archers and 1 mage on high posts, 6 warriors on the rest.
	int slot = 0
	int r = 0
	while r < 3
		guardRoles[slot] = 1
		guardAnchors[slot] = highOut.GetAt(order[r]) as ObjectReference
		slot += 1
		r += 1
	endwhile
	guardRoles[slot] = 2
	guardAnchors[slot] = highOut.GetAt(order[3]) as ObjectReference
	slot += 1
	int w = 4
	while w < 6
		guardRoles[slot] = 0
		guardAnchors[slot] = highOut.GetAt(order[w]) as ObjectReference
		slot += 1
		w += 1
	endwhile
	int low = 0
	while low < 4
		guardRoles[slot] = 0
		guardAnchors[slot] = lowOut.GetAt(low) as ObjectReference
		slot += 1
		low += 1
	endwhile
	; Inside: the archer takes the upper hall. The mage and 3 warriors stay low.
	guardRoles[slot] = 1
	guardAnchors[slot] = highKeep.GetAt(0) as ObjectReference
	slot += 1
	guardRoles[slot] = 2
	guardAnchors[slot] = lowKeep.GetAt(0) as ObjectReference
	slot += 1
	int k = 1
	while k < 4
		guardRoles[slot] = 0
		guardAnchors[slot] = lowKeep.GetAt(k) as ObjectReference
		slot += 1
		k += 1
	endwhile
	return guardAnchors[14] != None
EndFunction

int Function FillFortGuards()
	EnsureFortGuardSlots()
	if !guardAnchors[14]
		if !AssignGuardSlots()
			Debug.Trace("[DW] guard posts missing.")
			return 0
		endif
	endif
	int posted = 0
	int i = 0
	while i < 15
		if GuardSlotOpen(i)
			if SpawnFortGuard(i)
				posted += 1
			endif
		else
			posted += 1
		endif
		i += 1
	endwhile
	Debug.Trace("[DW] fort guards " + posted)
	if posted > 0
		guardLooks = 1
	endif
	return posted
EndFunction

bool Function GuardSlotOpen(int slot)
	Actor who = fortGuards[slot]
	if !who
		return true
	endif
	if !who.IsDead() && !who.IsDisabled()
		return false
	endif
	if who.IsDead() && who.Is3DLoaded()
		return false
	endif
	SafeDelete(who)
	fortGuards[slot] = None
	return true
EndFunction

bool Function SpawnFortGuard(int slot)
	ObjectReference anchor = guardAnchors[slot]
	if !anchor
		return false
	endif
	ActorBase base = GuardBase(guardRoles[slot], false)
	if !base
		Debug.Trace("[DW] fort guard base missing for slot " + slot)
		return false
	endif
	Actor guard = anchor.PlaceAtMe(base, 1, true, true) as Actor
	if !guard
		Debug.Trace("[DW] fort guard place failed for slot " + slot)
		return false
	endif
	; AllyFaction is an enemy of bandits. A guard who still wears that faction
	; is a legal target for any follower we just made an ally.
	DropBandit(guard)
	Faction guards = GuardFaction()
	if guards
		if !guard.IsInFaction(guards)
			guard.AddToFaction(guards)
		endif
		guard.SetFactionRank(guards, 1)
	endif
	; LinkCustom02 is the post sandbox. Rank 1 runs the fort sandbox instead.
	Keyword link = GuardLinkKeyword()
	if link
		PO3_SKSEFunctions.SetLinkedRef(guard, anchor, link)
	endif
	RaiseModel(guard)
	if guard.IsDisabled() || guard.IsDead()
		SafeDelete(guard)
		Debug.Trace("[DW] fort guard enable failed for slot " + slot)
		return false
	endif
	; Enable can put the bandit brain back. Aggressive fights enemies only.
	DropBandit(guard)
	guard.SetActorValue("Aggression", 1)
	fortGuards[slot] = guard
	guard.IgnoreFriendlyHits(true)
	guard.EvaluatePackage()
	return true
EndFunction

Function DismissFortGuards()
	if fortGuards
		int i = 0
		while i < fortGuards.Length
			Actor who = fortGuards[i]
			if who
				SafeDelete(who)
			endif
			fortGuards[i] = None
			i += 1
		endwhile
	endif
	fortGuards = None
	guardRoles = None
	guardAnchors = None
EndFunction

; A drawn weapon with no target used to leave them in combat stance.
; Friend of the player stops a new draw. This clears anyone already stuck.
Function SheathIdleGuards()
	if !fortGuards
		return
	endif
	int i = 0
	while i < fortGuards.Length
		Actor who = fortGuards[i]
		if who && !who.IsDead() && !who.IsDisabled() && !who.GetCombatTarget()
			who.StopCombat()
			who.StopCombatAlarm()
			SheathDrawn(who)
		endif
		i += 1
	endwhile
EndFunction

Function KeepFortGuards()
	if !fortGuards
		return
	endif
	Actor player = Game.GetPlayer()
	bool playerHere = player && IsFortLocation(player.GetCurrentLocation())
	int i = 0
	while i < fortGuards.Length
		Actor who = fortGuards[i]
		bool leaveBody = who && who.IsDead() && who.Is3DLoaded()
		if who && !leaveBody && (who.IsDead() || who.IsDisabled())
			SafeDelete(who)
			fortGuards[i] = None
		elseif who && !leaveBody
			DropBandit(who)
			who.SetActorValue("Aggression", 1)
			StopFriendlyFight(who)
			if !playerHere && !who.IsInCombat() && guardAnchors && guardAnchors[i]
				if who.GetDistance(guardAnchors[i]) > 2000.0
					who.MoveTo(guardAnchors[i])
				endif
			endif
			; The patrol link held them on a package that never left the post.
			; Clear it once. After that, GetLinkedRef is empty and this does not run.
			if !who.IsInCombat() && who.GetLinkedRef()
				PO3_SKSEFunctions.SetLinkedRef(who, None)
				who.EvaluatePackage()
			endif
		endif
		i += 1
	endwhile
EndFunction

Function EndAlliance()
	ReleasePartyFriends()
	Faction vendors = ContractVendorFaction()
	if vendors && allyBoss
		allyBoss.RemoveFromFaction(vendors)
	endif
	AbortRaid()
	alliance = false
	DismissFortGuards()
	DismissRaid()
	DismissGarrison()
	allyBoss = None
	occupied = false
	corpsesCleared = false
EndFunction

; The guard faction already calls follower factions allies. The follower still
; shoots first, because that reaction is not on their side. Friend the people
; actually following the player before the raid draws weapons.
; The full pass is thousands of native calls. Run every tick it held the
; poll for a minute or more, and the raid timer waited behind it.

Function CalmFortFriends(bool force = false)
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	float now = Utility.GetCurrentRealTime()
	if !force && calmedAt > 0.0 && now >= calmedAt && now - calmedAt < 30.0
		StopPartyFights()
		return
	endif
	calmedAt = now
	DropBanditFromDefenders()
	WalkParty(player, false)
	PO3_SKSEFunctions.ClearCachedFactionFightReactions()
EndFunction

Function StopPartyFights()
	Actor[] party = PO3_SKSEFunctions.GetPlayerFollowers()
	if !party
		return
	endif
	int i = 0
	while i < party.Length
		StopFriendlyFight(party[i])
		i += 1
	endwhile
EndFunction

Function ReleasePartyFriends()
	Actor player = Game.GetPlayer()
	if !player
		return
	endif
	WalkParty(player, true)
EndFunction

Function WalkParty(Actor player, bool release)
	Actor[] friends = new Actor[64]
	int f = 0
	Cell[] cells = new Cell[6]
	int n = 0
	n = PushCell(cells, n, player.GetParentCell())
	n = PushCell(cells, n, CellOf(allyBoss))
	n = PushCell(cells, n, CellOf(WallEast))
	n = PushCell(cells, n, CellOf(HallBench))
	n = PushCell(cells, n, CellOf(YardFire))
	Faction followers = FollowerFaction()
	int c = 0
	while c < n
		f = GatherPartyCell(friends, f, cells[c], player, followers)
		c += 1
	endwhile
	Actor[] party = PO3_SKSEFunctions.GetPlayerFollowers()
	if party
		int i = 0
		while i < party.Length
			Actor who = party[i]
			if who && who != player && !who.IsDead() && !who.IsDisabled()
				f = PushFriend(friends, f, who)
			endif
			i += 1
		endwhile
	endif
	if release
		int r = 0
		while r < f
			ReleaseFriend(friends[r])
			r += 1
		endwhile
		return
	endif
	f = GatherSworn(friends, f)
	Actor[] defenders = GatherDefenders(player)
	int k = 0
	while k < f
		BefriendDefenders(friends[k], defenders)
		k += 1
	endwhile
EndFunction

int Function PushFriend(Actor[] friends, int f, Actor who)
	if !who || f >= friends.Length || friends.Find(who) >= 0
		return f
	endif
	friends[f] = who
	return f + 1
EndFunction

; Sworn warlords are not followers, so the party walk never reached them.
; Their faction is already an ally of the guards; this gives each one the
; same rank and stops a fight they have already started.

int Function GatherSworn(Actor[] friends, int f)
	Actor[] roster = GetBannerRoster()
	if roster
		int i = 0
		while i < roster.Length
			f = PushSworn(friends, f, roster[i])
			i += 1
		endwhile
	endif
	FormList active = ActiveMuster()
	if active
		int j = 0
		while j < active.GetSize()
			f = PushSworn(friends, f, active.GetAt(j) as Actor)
			j += 1
		endwhile
	endif
	return f
EndFunction

int Function PushSworn(Actor[] friends, int f, Actor who)
	if !who || who.IsDead() || who.IsDisabled() || !IsSwornActor(who)
		return f
	endif
	DropBandit(who)
	return PushFriend(friends, f, who)
EndFunction

Function DropBanditFromDefenders()
	DropBandit(allyBoss)
	DropBandit(WallEast)
	DropBandit(WallWest)
	DropBandit(YardFire)
	DropBandit(YardChair)
	DropBandit(HallBench)
	DropBandit(BossRef)
	DropBandit(WallEastF)
	DropBandit(WallWestF)
	DropBandit(YardFireF)
	DropBandit(YardChairF)
	DropBandit(HallBenchF)
	DropBandit(BossRefF)
	DropBanditList(0x00000832)
	DropBanditList(0x00000833)
	if !fortGuards
		return
	endif
	int i = 0
	while i < fortGuards.Length
		DropBandit(fortGuards[i])
		i += 1
	endwhile
EndFunction

Function DropBanditList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		DropBandit(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function DropBandit(Actor who)
	if !who || !BanditFaction || !who.IsInFaction(BanditFaction)
		return
	endif
	who.RemoveFromFaction(BanditFaction)
	who.SetFactionRank(BanditFaction, -1)
EndFunction

int Function GatherPartyCell(Actor[] friends, int f, Cell here, Actor player, Faction followers)
	if !here || !player
		return f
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
		if IsPartyMember(who, player, followers)
			f = PushFriend(friends, f, who)
		endif
		i += 1
	endwhile
	return f
EndFunction

Function ReleaseFriend(Actor friend)
	if !friend || friend == allyBoss || InFaction(friend, SwornFaction())
		return
	endif
	Faction allies = AllyFaction()
	if allies && friend.IsInFaction(allies)
		friend.RemoveFromFaction(allies)
	endif
	friend.IgnoreFriendlyHits(false)
EndFunction

Function BefriendDefenders(Actor friend, Actor[] defenders)
	if !friend
		return
	endif
	Faction allies = AllyFaction()
	if allies && !friend.IsInFaction(allies)
		friend.AddToFaction(allies)
	endif
	friend.IgnoreFriendlyHits(true)
	if defenders
		int i = 0
		while i < defenders.Length && defenders[i]
			Befriend(friend, defenders[i])
			i += 1
		endwhile
	endif
	Actor aimed = friend.GetCombatTarget()
	if aimed && (IsFortDefender(aimed) || IsFriendlyToFort(aimed))
		friend.StopCombat()
		friend.StopCombatAlarm()
		if aimed.GetCombatTarget() == friend
			aimed.StopCombat()
			aimed.StopCombatAlarm()
		endif
	endif
EndFunction

; Built once per pass. Every friend used to walk these cells on its own.

Actor[] Function GatherDefenders(Actor player)
	Actor[] found = new Actor[128]
	int n = 0
	n = PushDefender(found, n, allyBoss)
	n = PushDefender(found, n, WallEast)
	n = PushDefender(found, n, WallWest)
	n = PushDefender(found, n, YardFire)
	n = PushDefender(found, n, YardChair)
	n = PushDefender(found, n, HallBench)
	n = PushDefender(found, n, BossRef)
	n = PushDefender(found, n, WallEastF)
	n = PushDefender(found, n, WallWestF)
	n = PushDefender(found, n, YardFireF)
	n = PushDefender(found, n, YardChairF)
	n = PushDefender(found, n, HallBenchF)
	n = PushDefender(found, n, BossRefF)
	n = PushDefenderList(found, n, 0x00000832)
	n = PushDefenderList(found, n, 0x00000833)
	if fortGuards
		int g = 0
		while g < fortGuards.Length
			n = PushDefender(found, n, fortGuards[g])
			g += 1
		endwhile
	endif
	Cell[] cells = new Cell[4]
	int cn = 0
	cn = PushCell(cells, cn, CellOf(WallEast))
	cn = PushCell(cells, cn, CellOf(HallBench))
	cn = PushCell(cells, cn, CellOf(YardFire))
	if player
		cn = PushCell(cells, cn, player.GetParentCell())
	endif
	int c = 0
	while c < cn
		n = PushDefendersIn(found, n, cells[c])
		c += 1
	endwhile
	return found
EndFunction

int Function PushDefendersIn(Actor[] found, int n, Cell here)
	if !here
		return n
	endif
	int refKind = 62
	int count = here.GetNumRefs(62)
	if count <= 0
		refKind = 43
		count = here.GetNumRefs(43)
	endif
	int i = 0
	while i < count && n < found.Length
		Actor who = here.GetNthRef(i, refKind) as Actor
		if who && found.Find(who) < 0 && IsFortDefender(who)
			n = PushDefender(found, n, who)
		endif
		i += 1
	endwhile
	return n
EndFunction

int Function PushDefenderList(Actor[] found, int n, int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return n
	endif
	int i = 0
	while i < refs.GetSize()
		n = PushDefender(found, n, refs.GetAt(i) as Actor)
		i += 1
	endwhile
	return n
EndFunction

int Function PushDefender(Actor[] found, int n, Actor who)
	if !who || n >= found.Length || found.Find(who) >= 0 || who.IsDead() || who.IsDisabled()
		return n
	endif
	Faction raidFac = RaidFaction()
	if raidFac && who.IsInFaction(raidFac)
		return n
	endif
	who.IgnoreFriendlyHits(true)
	found[n] = who
	return n + 1
EndFunction

bool Function IsFortDefender(Actor who)
	if !who || who.IsDead() || who.IsDisabled() || who.IsPlayerTeammate()
		return false
	endif
	Faction raidFac = RaidFaction()
	if raidFac && who.IsInFaction(raidFac)
		return false
	endif
	if who == allyBoss
		return true
	endif
	Faction guards = GuardFaction()
	if guards && who.IsInFaction(guards)
		return true
	endif
	Faction allies = AllyFaction()
	if allies && who.IsInFaction(allies)
		return true
	endif
	return false
EndFunction

; Guards come from GatherDefenders, already alive and out of the raid.

Function Befriend(Actor friend, Actor guard)
	if !friend || !guard || friend == guard
		return
	endif
	if friend.GetRelationshipRank(guard) < 4
		friend.SetRelationshipRank(guard, 4)
	endif
	if guard.GetRelationshipRank(friend) < 4
		guard.SetRelationshipRank(friend, 4)
	endif
	if friend.GetCombatTarget() == guard
		friend.StopCombat()
		friend.StopCombatAlarm()
	endif
	if guard.GetCombatTarget() == friend
		guard.StopCombat()
		guard.StopCombatAlarm()
	endif
EndFunction
