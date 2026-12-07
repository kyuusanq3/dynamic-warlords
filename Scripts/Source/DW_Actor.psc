Scriptname DW_Actor extends DW_Records
{Actor model, race, muster movement, and cleanup.}

; A drawn weapon with no fight is the calm pose. Combat draws the weapon itself.
Function SheathIfIdle(Actor who)
	if who && !who.IsInCombat()
		SheathDrawn(who)
	endif
EndFunction

Function SheathDrawn(Actor who)
	if who && !who.IsDead() && who.IsWeaponDrawn()
		Debug.SendAnimationEvent(who, "SheathWeapon")
	endif
EndFunction

Function HoldDown(Actor garrison)
	ActorBase base = garrison.GetActorBase()
	if base
		base.SetEssential(true)
		base.SetProtected(false)
	endif
	garrison.SetNoBleedoutRecovery(true)
EndFunction

Function ApplyRace(Actor garrison, bool isBoss, Race forceRace = None)
	; The warlord stays Nord so the Nord face and Nord body keep the same
	; skin. Fighters still roll among the human races.
	if !garrison
		return
	endif
	Race picked = NordRace()
	if !isBoss
		if forceRace && !IsBeastRace(forceRace) && IsHumanRace(forceRace)
			picked = forceRace
		else
			picked = RandomNonBeastRace()
		endif
		if !picked || IsBeastRace(picked) || !IsHumanRace(picked)
			picked = NordRace()
		endif
	endif
	if !picked
		return
	endif
	garrison.SetRace(picked)
	if IsBeastRace(garrison.GetRace())
		picked = NordRace()
		if picked
			garrison.SetRace(picked)
		endif
	endif
	if picked
		MatchHeadToRace(garrison, picked)
	endif
EndFunction

Race Function RandomNonBeastRace()
	FormList list = NonBeastRaces()
	if !list || list.GetSize() <= 0
		list = AllRaces()
	endif
	if !list || list.GetSize() <= 0
		return NordRace()
	endif
	int tries = 0
	while tries < 10
		Race candidate = list.GetAt(Utility.RandomInt(0, list.GetSize() - 1)) as Race
		if candidate && !IsBeastRace(candidate) && IsHumanRace(candidate)
			return candidate
		endif
		tries += 1
	endwhile
	return NordRace()
EndFunction

Function MatchHeadToRace(Actor who, Race body)
	; Rewrite the base head parts so the face reads as the picked race, and
	; also call ChangeHeadPart on the actor so a face that a previous HPH
	; roll stamped onto the ref (via ChangeHeadPart, which bypasses the base)
	; gets replaced too. Without this, a Redguard HPH face from an earlier
	; cycle would stick to the actor even after SetRace(Nord) and show as a
	; dark head on a pale body. The HPH upgrade in DW_Head.ApplyModFace runs
	; later for sworn actors and replaces the face mesh with a race-specific
	; HPH head when installed.
	if !who || !body
		return
	endif
	ActorBase base = who.GetActorBase()
	if !base
		return
	endif
	bool woman = base.GetSex() == 1
	; Face: prefer the race-matched HPH head when the mod is installed,
	; otherwise fall back to the vanilla face id (Nord is the only one with
	; a verified vanilla id, so other races fall back to Nord face). Always
	; writing *something* clears any HPH face that a previous roll stamped
	; onto the actor via ChangeHeadPart.
	HeadPart face = HphFaceFor(body, woman)
	if !face
		int faceId = VanillaFaceId(body, woman)
		if faceId == 0
			if woman
				faceId = 0x000EC1B2
			else
				faceId = 0x0008555F
			endif
		endif
		face = Game.GetFormFromFile(faceId, "Skyrim.esm") as HeadPart
	endif
	if face && face.GetType() == 1
		int faceIdx = base.GetIndexOfHeadPartByType(1)
		if faceIdx >= 0
			base.SetNthHeadPart(face, faceIdx)
		endif
		who.ChangeHeadPart(face)
	endif
	int[] eyes
	if woman
		eyes = VanillaHumanEyesFemale()
	else
		eyes = VanillaHumanEyesMale()
	endif
	WriteRandomHeadPart(who, base, eyes, 2)
	int[] brows
	if woman
		brows = VanillaHumanBrowsFemale()
	else
		brows = VanillaHumanBrowsMale()
	endif
	WriteRandomHeadPart(who, base, brows, 6)
	if !woman
		int[] beards = VanillaBeards()
		; Beard type is 4 but most men run clean-shaven, so only roll one
		; roughly a third of the time.
		if Utility.RandomInt(0, 2) == 0
			WriteRandomHeadPart(who, base, beards, 4)
		endif
	endif
	FormList hair = VanillaRaceHair(body, woman)
	if hair && hair.GetSize() > 0
		int tries = 0
		while tries < 6
			HeadPart pick = hair.GetAt(Utility.RandomInt(0, hair.GetSize() - 1)) as HeadPart
			if pick && pick.GetType() == 3 && !PartIsSmp(pick)
				int idx = base.GetIndexOfHeadPartByType(3)
				if idx >= 0
					base.SetNthHeadPart(pick, idx)
				endif
				who.ChangeHeadPart(pick)
				tries = 99
			else
				tries += 1
			endif
		endwhile
	endif
EndFunction

HeadPart Function HphFaceFor(Race body, bool woman)
	; Resolve a High Poly Head face for the picked race. Returns None when
	; HPH is not installed or the race is not one of the four human races.
	if !body || !Game.IsPluginInstalled("High Poly Head.esm")
		return None
	endif
	int id = 0
	int raceId = Math.LogicalAnd(body.GetFormID(), 0x00FFFFFF)
	if raceId == 0x00013746 ; Nord
		if woman
			id = 0x00000A06
		else
			id = 0x00000806
		endif
	elseif raceId == 0x00013744 ; Imperial
		if woman
			id = 0x00000A07
		else
			id = 0x00000807
		endif
	elseif raceId == 0x00013741 ; Breton
		if woman
			id = 0x00000A08
		else
			id = 0x00000808
		endif
	elseif raceId == 0x00013748 ; Redguard
		if woman
			id = 0x00000A05
		else
			id = 0x00000805
		endif
	endif
	if id == 0
		return None
	endif
	HeadPart part = Game.GetFormFromFile(id, "High Poly Head.esm") as HeadPart
	if !part || part.GetType() != 1
		return None
	endif
	return part
EndFunction

Function WriteHeadPart(Actor who, ActorBase base, int id, int expectedType)
	if !base || id == 0
		return
	endif
	HeadPart part = Game.GetFormFromFile(id, "Skyrim.esm") as HeadPart
	if !part || part.GetType() != expectedType
		return
	endif
	int idx = base.GetIndexOfHeadPartByType(expectedType)
	if idx >= 0
		base.SetNthHeadPart(part, idx)
	endif
	if who
		who.ChangeHeadPart(part)
	endif
EndFunction

Function WriteRandomHeadPart(Actor who, ActorBase base, int[] ids, int expectedType)
	if !base || !ids || ids.Length < 1
		return
	endif
	int start = Utility.RandomInt(0, ids.Length - 1)
	int tries = 0
	while tries < ids.Length
		int pick = (start + tries) % ids.Length
		HeadPart part = Game.GetFormFromFile(ids[pick], "Skyrim.esm") as HeadPart
		if part && part.GetType() == expectedType
			int idx = base.GetIndexOfHeadPartByType(expectedType)
			if idx >= 0
				base.SetNthHeadPart(part, idx)
			endif
			if who
				who.ChangeHeadPart(part)
			endif
			return
		endif
		tries += 1
	endwhile
EndFunction

Function JoinMuster(Actor who, bool fighting)
	if !who
		return
	endif
	Faction muster = MusterFaction()
	if muster
		who.AddToFaction(muster)
	endif
	Spell ability = MusterAbility()
	if ability && !who.HasSpell(ability)
		who.AddSpell(ability, false)
	endif
	who.SetActorValue("Confidence", 4)
	if fighting
		; Aggressive, not very aggressive. See PursueBoss.
		who.SetActorValue("Aggression", 1)
		who.SetActorValue("Assistance", 2)
	else
		who.SetActorValue("Aggression", 0)
		who.SetActorValue("Assistance", 1)
	endif
EndFunction

bool Function CanMuster(Actor who)
	if !who || who == Game.GetPlayer() || who.IsDead() || who.IsDisabled()
		return false
	endif
	if !who.GetParentCell()
		return false
	endif
	if IsFollowerActor(who)
		return false
	endif
	Keyword token = CallToken()
	if token && who.WornHasKeyword(token)
		return true
	endif
	Armor ring = DominionRing()
	if ring && who.GetItemCount(ring) > 0
		return true
	endif
	return false
EndFunction

Function PullEscortToPlayer(FormList active)
	if !active
		return
	endif
	int i = 0
	int n = active.GetSize()
	while i < n
		Actor who = active.GetAt(i) as Actor
		if who && !who.IsDead() && !who.IsDisabled()
			PullToPlayer(who, i)
		endif
		i += 1
	endwhile
EndFunction

Function PullToPlayer(Actor who, int slot, bool force = false)
	Actor player = Game.GetPlayer()
	if !who || !player || who.IsDead()
		return
	endif
	if !force
		Cell here = player.GetParentCell()
		Cell there = who.GetParentCell()
		if here && there && here == there
			float dist = who.GetDistance(player)
			; Buried or still unloaded counts as not here, even when the
			; distance looks close. The marker draws on the surface either way.
			if dist > 0.0 && dist < 4096.0 && !LandedBadly(who, player)
				return
			endif
		endif
	endif
	MoveNear(who, player, slot)
	SettleNear(who, player)
EndFunction

bool Function BringToBoss(Actor who, Actor enemy)
	Actor player = Game.GetPlayer()
	if !who || !player || !enemy
		return false
	endif
	Cell bossCell = enemy.GetParentCell()
	Cell playerCell = player.GetParentCell()
	if !bossCell || !playerCell || !playerCell.IsInterior() || bossCell != playerCell
		return false
	endif
	if who.GetParentCell() == bossCell
		return false
	endif
	MoveNear(who, player, MusterSlot(who))
	SettleNear(who, player)
	who.StartCombat(enemy)
	if !enemy.IsInCombat()
		enemy.StartCombat(who)
	endif
	Debug.Trace("[DW] muster followed the player inside to " + enemy.GetDisplayName())
	return true
EndFunction

int Function MusterSlot(Actor who)
	FormList active = ActiveMuster()
	if !active || !who
		return 0
	endif
	int found = active.Find(who)
	if found < 0
		return 0
	endif
	return found
EndFunction

Function DropMusterSpell(Actor who)
	if !who
		return
	endif
	StopSummonEffect(who)
	Spell ability = MusterAbility()
	if ability && who.HasSpell(ability)
		who.RemoveSpell(ability)
	endif
EndFunction

bool Function AnnounceSummon(Actor who)
	DW_Hunt hunt = HuntQuest()
	if !hunt || !who
		return false
	endif
	if !hunt.MarkSummoned(who)
		return false
	endif
	PlaySummonEffect(who)
	return true
EndFunction

Function PlaySummonEffect(Actor who)
	if !who
		return
	endif
	; The conjuration portal is a placement effect that loads Magic\IdleOnLoad.hkx.
	; Doing that during the voice cast corrupts the behavior graph. The shader
	; is only a tint, so it can play while the power's own cast animation runs.
	EffectShader glow = SummonGlow()
	if glow
		glow.Play(who, 8.0)
	endif
EndFunction

Function StopSummonEffect(Actor who)
	if !who
		return
	endif
	EffectShader glow = SummonGlow()
	if glow
		glow.Stop(who)
	endif
EndFunction

bool Function IsSwornActor(Actor who)
	if !who
		return false
	endif
	Faction home = SwornFaction()
	if home && who.IsInFaction(home)
		return true
	endif
	return IsSwornBase(who.GetActorBase())
EndFunction

bool Function IsPoolBase(ActorBase base)
	if !base
		return false
	endif
	int id = Math.LogicalAnd(base.GetFormID(), 0x00000FFF)
	return id >= 0x000008D0 && id <= 0x000008EF
EndFunction

bool Function IsSwornBase(ActorBase base)
	if !base
		return false
	endif
	FormList bases = SwornBases()
	if bases && bases.Find(base) >= 0
		return true
	endif
	int id = Math.LogicalAnd(base.GetFormID(), 0x00000FFF)
	if id == 0x000008BF || id == 0x000008C0
		return true
	endif
	return id >= 0x000008D0 && id <= 0x000008EF
EndFunction

bool Function IsFollowerActor(Actor who)
	if !who
		return false
	endif
	if who.IsPlayerTeammate()
		return true
	endif
	Faction followers = FollowerFaction()
	if followers && who.IsInFaction(followers)
		return true
	endif
	return false
EndFunction

Function MoveNear(Actor who, ObjectReference marker, int slot)
	if !who || !marker
		return
	endif
	; World-axis offsets ignore the marker's facing, so the old grid put
	; warlords inside slopes and walls. Only the quest marker showed, drawn
	; on the surface, and pathing never started. Keep them in a short fan
	; behind the marker and a little above the ground so they drop onto it.
	float spacing = 70.0
	Cell here = marker.GetParentCell()
	if here && here.IsInterior()
		spacing = 50.0
	endif
	if slot < 0
		slot = 0
	endif
	int col = slot % 3
	int row = slot / 3
	float side = 0.0
	if col == 1
		side = -1.0
	elseif col == 2
		side = 1.0
	endif
	float lateral = side * spacing
	float back = spacing * (row + 1)
	float reach = Math.Sqrt(lateral * lateral + back * back)
	if reach > 160.0
		float scale = 160.0 / reach
		lateral = lateral * scale
		back = back * scale
	endif
	float facing = marker.GetAngleZ()
	float s = Math.Sin(facing)
	float c = Math.Cos(facing)
	who.MoveTo(marker, -s * back + c * lateral, -c * back - s * lateral, 40.0, true)
EndFunction

bool Function LandedBadly(Actor who, ObjectReference marker)
	if !who || !marker || !marker.Is3DLoaded()
		return false
	endif
	if !who.Is3DLoaded()
		return true
	endif
	return Math.Abs(who.GetPositionZ() - marker.GetPositionZ()) > 200.0
EndFunction

Function SettleNear(Actor who, ObjectReference marker)
	if !who || !marker || !marker.Is3DLoaded()
		return
	endif
	int spins = 0
	while !who.Is3DLoaded() && spins < 6
		Utility.Wait(0.25)
		spins += 1
	endwhile
	if LandedBadly(who, marker)
		who.MoveTo(marker, 0.0, 0.0, 40.0, true)
		spins = 0
		while !who.Is3DLoaded() && spins < 6
			Utility.Wait(0.25)
			spins += 1
		endwhile
	endif
	who.EvaluatePackage()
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

Function DropModel(Actor who)
	if !who
		return
	endif
	; Death leaves a ragdoll whose nodes HDT-SMP is still walking.
	; Disable on that body is the setSkeletonsActive crash. A later call
	; can put the corpse away once Is3DLoaded() has gone false.
	if who.IsDead() && who.Is3DLoaded()
		Debug.Trace("[DW] DropModel left a loaded corpse.")
		return
	endif
	if who.IsDisabled() && !who.Is3DLoaded()
		return
	endif
	if !who.Is3DLoaded()
		; Enabled in an attached cell with no 3D means a model load is queued
		; on the background thread. Disabling now and swapping race or head
		; parts frees data that load is still reading (QueuedCharacter crash).
		Cell home = who.GetParentCell()
		if home && home.IsAttached()
			int waits = 0
			while !who.Is3DLoaded() && waits < 30
				WaitSeconds(0.1)
				waits += 1
			endwhile
		endif
		if !who.Is3DLoaded()
			who.Disable(false)
			WaitSeconds(0.5)
			return
		endif
		; Let HDT-SMP finish attaching to the new skeleton before it goes away.
		WaitSeconds(0.5)
	endif
	who.Disable(false)
	int spins = 0
	while who.Is3DLoaded() && spins < 40
		WaitSeconds(0.1)
		spins += 1
	endwhile
	if who.Is3DLoaded()
		Debug.Trace("[DW] DropModel timed out, 3D still loaded.")
		return
	endif
	; Extra tick so HDT-SMP can drop the skeleton before SetRace/Delete.
	WaitSeconds(0.1)
EndFunction

bool Function ModelIsDown(Actor who)
	DropModel(who)
	return who && !who.Is3DLoaded()
EndFunction

Function RaiseModel(Actor who)
	if !who
		return
	endif
	; EnableNoWait flags the ref even when its cell is unloaded. Waiting for
	; 3D here stalled the whole garrison for about a second per body, and the
	; warlord and quest were stuck behind that line.
	who.EnableNoWait(false)
EndFunction

Function SafeDelete(Actor who)
	if !who
		return
	endif
	if !ModelIsDown(who)
		Debug.Trace("[DW] SafeDelete skipped, 3D still loaded.")
		return
	endif
	who.Delete()
EndFunction

Function CorrectBeastBody(Actor who)
	if !who || !IsBeastRace(who.GetRace())
		return
	endif
	bool enableAgain = !who.IsDisabled()
	if !ModelIsDown(who)
		return
	endif
	Race nord = NordRace()
	if nord
		who.SetRace(nord)
	endif
	if enableAgain
		RaiseModel(who)
		who.EvaluatePackage()
	endif
	Debug.Trace("[DW] corrected a beast body on " + who.GetDisplayName())
EndFunction
