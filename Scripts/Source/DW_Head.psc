Scriptname DW_Head extends DW_Actor
{Face and hair. The controller extends this through the fort scripts.}

bool hairReady
int femaleHairCount
int maleHairCount
int[] femaleHairIds
string[] femaleHairMods
int[] maleHairIds
string[] maleHairMods
HeadPart faceHair

Function RollSwornLooks(Actor who, bool rerollRace)
	if !who || who.Is3DLoaded()
		return
	endif
	ActorBase base = who.GetActorBase()
	if !IsPoolBase(base)
		return
	endif
	if rerollRace
		ApplyRace(who, true)
	endif
	if IsBeastRace(who.GetRace())
		return
	endif
	base = who.GetActorBase()
	if base
		base.SetWeight(Utility.RandomFloat(20.0, 90.0))
		int i = 0
		while i < 19
			base.SetFaceMorph(Utility.RandomFloat(-0.75, 0.75), i)
			i += 1
		endwhile
		ColorForm color = RandomHairColor()
		if color
			base.SetHairColor(color)
		endif
	endif
EndFunction

Function PaintSwornFace(Actor who, bool raiseAfter)
	if !who
		return
	endif
	; Beast bodies have no face parts to swap. Still put the model back
	; when the caller had it up.
	if IsBeastRace(who.GetRace())
		if raiseAfter
			RaiseModel(who)
		endif
		return
	endif
	; ChangeHeadPart on a loaded skeleton leaves freed nodes in the bone
	; tree. RaceMenu walks that tree when a save reloads and crashes.
	; Write the parts onto the base while the model is down, then enable.
	if !ModelIsDown(who)
		Debug.Trace("[DW] head parts skipped, model still loaded.")
		if raiseAfter
			RaiseModel(who)
		endif
		return
	endif
	ApplyModFace(who)
	ActorBase base = who.GetActorBase()
	bool woman = base && base.GetSex() == 1
	ApplyRandomHair(who, woman)
	if raiseAfter
		RaiseModel(who)
	endif
	Debug.Trace("[DW] wore hair " + PartLabel(faceHair))
EndFunction

Function ApplyModFace(Actor who)
	if !who || IsBeastRace(who.GetRace())
		return
	endif
	ActorBase base = who.GetActorBase()
	bool woman = base && base.GetSex() == 1
	Race body = who.GetRace()
	if Game.IsPluginInstalled("High Poly Head.esm")
		int headId = HighPolyHeadId(body, woman)
		if headId != 0
			HeadPart head = Game.GetFormFromFile(headId, "High Poly Head.esm") as HeadPart
			if head && head.GetType() == 1
				WearPart(who, head)
				Debug.Trace("[DW] high poly head " + headId)
			endif
		endif
		HeadPart brows = RandomBrows(woman, IsOrcRace(body))
		if brows
			WearPart(who, brows)
		endif
		if !woman
			HeadPart beard = RandomBeard()
			if beard
				WearPart(who, beard)
			endif
		endif
	endif
	if Game.IsPluginInstalled("TheEyesOfBeauty.esp")
		HeadPart eyes = RandomEyes(body, woman)
		if eyes
			WearPart(who, eyes)
			Debug.Trace("[DW] mod eyes " + eyes.GetFormID())
		endif
	endif
EndFunction

Function RestoreVanillaHead(Actor who)
	ActorBase base = who.GetActorBase()
	if !base || !who
		return
	endif
	; Rewrite the vanilla head parts for the actor's current race. This
	; clears any mod head left over from a previous roll (which would
	; otherwise render as an invisible body) and keeps the Redguard /
	; Breton / Imperial head matched to the Redguard / Breton / Imperial
	; body picked in ApplyRace.
	Race body = who.GetRace()
	if !body
		body = NordRace()
	endif
	MatchHeadToRace(who, body)
EndFunction

Function PutHeadPart(ActorBase base, int id)
	if !base
		return
	endif
	HeadPart part = Game.GetFormFromFile(id, "Skyrim.esm") as HeadPart
	if !part
		return
	endif
	int idx = base.GetIndexOfHeadPartByType(part.GetType())
	if idx >= 0
		base.SetNthHeadPart(part, idx)
	endif
EndFunction

Function WearShown(Actor who, HeadPart part)
	if !who || !part || PartIsSmp(part)
		return
	endif
	if part.GetType() == 0
		return
	endif
	who.ChangeHeadPart(part)
EndFunction

Function WearPart(Actor who, HeadPart part)
	if !who || !part || PartIsSmp(part)
		return
	endif
	if part.GetType() != 0
		who.ChangeHeadPart(part)
		ActorBase base = who.GetActorBase()
		if base
			int idx = base.GetIndexOfHeadPartByType(part.GetType())
			if idx >= 0
				base.SetNthHeadPart(part, idx)
			endif
		endif
	endif
	int n = part.GetNumExtraParts()
	int i = 0
	int slot = 0
	while i < n && i < 6
		HeadPart extra = part.GetNthExtraPart(i)
		if extra && extra != part && !PartIsSmp(extra)
			slot = WearExtra(who, extra, slot)
		endif
		i += 1
	endwhile
EndFunction

int Function WearExtra(Actor who, HeadPart extra, int skip)
	if !who || !extra
		return skip
	endif
	if extra.GetType() != 0
		who.ChangeHeadPart(extra)
		return skip
	endif
	ActorBase base = who.GetActorBase()
	if !base
		return skip
	endif
	int seen = 0
	int n = base.GetNumHeadParts()
	int i = 0
	while i < n
		HeadPart current = base.GetNthHeadPart(i)
		if current && current.IsExtraPart() && current.GetType() == 0
			if seen == skip
				base.SetNthHeadPart(extra, i)
				return skip + 1
			endif
			seen += 1
		endif
		i += 1
	endwhile
	return skip
EndFunction

int Function HighPolyHeadId(Race body, bool woman)
	if SameRace(body, 0x00013746)
		if woman
			return 0x00000A06
		endif
		return 0x00000806
	endif
	if SameRace(body, 0x00013744)
		if woman
			return 0x00000A07
		endif
		return 0x00000807
	endif
	if SameRace(body, 0x00013741)
		if woman
			return 0x00000A08
		endif
		return 0x00000808
	endif
	if SameRace(body, 0x00013748)
		if woman
			return 0x00000A05
		endif
		return 0x00000805
	endif
	if SameRace(body, 0x00013747)
		if woman
			return 0x00000A01
		endif
		return 0x00000801
	endif
	if SameRace(body, 0x00013742)
		if woman
			return 0x00000A03
		endif
		return 0x00000803
	endif
	if SameRace(body, 0x00013743)
		if woman
			return 0x00000A02
		endif
		return 0x00000802
	endif
	if SameRace(body, 0x00013749)
		if woman
			return 0x00000A04
		endif
		return 0x00000804
	endif
	return 0
EndFunction

HeadPart Function RandomBrows(bool woman, bool orc)
	if orc && !woman
		return PickPart("High Poly Head.esm", OrcBrows(), 6)
	endif
	if woman
		return PickPart("High Poly Head.esm", FemaleBrows(), 6)
	endif
	return PickPart("High Poly Head.esm", MaleBrows(), 6)
EndFunction

HeadPart Function RandomBeard()
	return PickPart("High Poly Head.esm", Beards(), 4)
EndFunction

HeadPart Function RandomEyes(Race body, bool woman)
	int family = 0
	if IsElfRace(body)
		family = 1
	elseif IsOrcRace(body)
		family = 2
	endif
	if woman
		if family == 1
			return PickPart("TheEyesOfBeauty.esp", FemaleElfEyes(), 2)
		elseif family == 2
			return PickPart("TheEyesOfBeauty.esp", FemaleOrcEyes(), 2)
		endif
		return PickPart("TheEyesOfBeauty.esp", FemaleHumanEyes(), 2)
	endif
	if family == 1
		return PickPart("TheEyesOfBeauty.esp", MaleElfEyes(), 2)
	elseif family == 2
		return PickPart("TheEyesOfBeauty.esp", MaleOrcEyes(), 2)
	endif
	return PickPart("TheEyesOfBeauty.esp", MaleHumanEyes(), 2)
EndFunction

HeadPart Function PickPart(string plugin, int[] ids, int partType)
	if !ids || ids.Length < 1
		return None
	endif
	int tries = 0
	while tries < 6
		HeadPart part = Game.GetFormFromFile(ids[Utility.RandomInt(0, ids.Length - 1)], plugin) as HeadPart
		if part && part.GetType() == partType && !PartIsSmp(part)
			return part
		endif
		tries += 1
	endwhile
	return None
EndFunction

Function ApplyRandomHair(Actor who, bool woman)
	if !who || IsBeastRace(who.GetRace())
		return
	endif
	faceHair = None
	EnsureHairPool()
	; Installed hair packs win. Vanilla hair is only the fallback.
	int modCount = maleHairCount
	if woman
		modCount = femaleHairCount
	endif
	if modCount > 0 && TryModHair(who, woman, false)
		return
	endif
	FormList hairs = VanillaHairs(woman)
	if hairs && hairs.GetSize() > 0
		int tries = 0
		int n = hairs.GetSize()
		while tries < 8
			HeadPart hair = hairs.GetAt(Utility.RandomInt(0, n - 1)) as HeadPart
			if hair && hair.GetType() == 3 && !PartIsSmp(hair)
				faceHair = hair
				WearPart(who, hair)
				Debug.Trace("[DW] vanilla hair " + hair.GetFormID())
				return
			endif
			tries += 1
		endwhile
	endif
EndFunction

ColorForm Function RandomHairColor()
	FormList colors = Game.GetFormFromFile(0x000008F1, "DynamicWarlords.esp") as FormList
	if !colors || colors.GetSize() < 1
		return None
	endif
	return colors.GetAt(Utility.RandomInt(0, colors.GetSize() - 1)) as ColorForm
EndFunction

Function ApplyHair(Actor who, bool woman)
	if !woman || !who
		return
	endif
	if IsBeastRace(who.GetRace())
		return
	endif
	EnsureHairPool()
	if femaleHairCount <= 0
		Debug.Trace("[DW] ApplyHair skipped, hair pool empty.")
		return
	endif
	; A live skeleton rebuild is what HDT-SMP crashes on. ChangeHeadPart only
	; once the model is gone. The caller Enables, which builds a new skeleton.
	if !ModelIsDown(who)
		Debug.Trace("[DW] ApplyHair skipped, model still loaded.")
		return
	endif
	if !TryModHair(who, true, false)
		Debug.Trace("[DW] ApplyHair failed after retries.")
	endif
EndFunction

bool Function TryModHair(Actor who, bool woman, bool live)
	int n = maleHairCount
	int[] ids = maleHairIds
	string[] mods = maleHairMods
	if woman
		n = femaleHairCount
		ids = femaleHairIds
		mods = femaleHairMods
	endif
	if !who || n <= 0 || !ids || !mods
		return false
	endif
	int tries = 0
	while tries < 12
		int pick = Utility.RandomInt(0, n - 1)
		HeadPart hair = Game.GetFormFromFile(ids[pick], mods[pick]) as HeadPart
		if hair && hair.GetType() == 3 && !PartIsSmp(hair)
			AllowHair(hair, who.GetRace())
			faceHair = hair
			if live
				WearShown(who, hair)
			else
				WearPart(who, hair)
			endif
			Debug.Trace("[DW] ApplyHair " + mods[pick] + " " + ids[pick] + " " + PartLabel(hair))
			return true
		endif
		tries += 1
	endwhile
	return false
EndFunction

Function AllowHair(HeadPart hair, Race body)
	if !hair || !body
		return
	endif
	FormList races = hair.GetValidRaces()
	if races && races.HasForm(body)
		return
	endif
	FormList open = Game.GetFormFromFile(0x000A803F, "Skyrim.esm") as FormList
	if open && open.HasForm(body)
		hair.SetValidRaces(open)
		Debug.Trace("[DW] opened hair races " + PartLabel(hair))
	endif
EndFunction

Function ScrubBeastList(int listId)
	FormList refs = Game.GetFormFromFile(listId, "DynamicWarlords.esp") as FormList
	if !refs
		return
	endif
	int i = 0
	while i < refs.GetSize()
		ScrubBeast(refs.GetAt(i) as Actor)
		i += 1
	endwhile
EndFunction

Function ScrubBeastArray(Actor[] refs)
	if !refs
		return
	endif
	int i = 0
	while i < refs.Length
		ScrubBeast(refs[i])
		i += 1
	endwhile
EndFunction

Function ScrubBeast(Actor who, bool isBoss = false)
	if !who || who.IsDead() || !IsBeastRace(who.GetRace())
		return
	endif
	bool enableAgain = !who.IsDisabled()
	if !ModelIsDown(who)
		Debug.Trace("[DW] beast body left in place, model stayed loaded.")
		return
	endif
	ApplyRace(who, isBoss || IsSwornActor(who))
	ActorBase base = who.GetActorBase()
	if base && base.GetSex() == 1
		ApplyHair(who, true)
	endif
	if IsBeastRace(who.GetRace())
		Race nord = NordRace()
		if nord
			who.SetRace(nord)
		endif
	endif
	if enableAgain
		RaiseModel(who)
	endif
	Debug.Trace("[DW] replaced a beast body on " + who.GetDisplayName())
EndFunction

Function EnsureHairPool()
	if hairReady && (femaleHairCount > 0 || maleHairCount > 0)
		return
	endif
	hairReady = true
	femaleHairIds = new int[64]
	femaleHairMods = new string[64]
	maleHairIds = new int[40]
	maleHairMods = new string[40]
	int female = 0
	int male = 0
	if Game.IsPluginInstalled("KS Hairdo's.esp")
		female = FillHairs(female, "KS Hairdo's.esp", KsFemaleHairs(), femaleHairIds, femaleHairMods)
		male = FillHairs(male, "KS Hairdo's.esp", KsMaleHairs(), maleHairIds, maleHairMods)
	endif
	if Game.IsPluginInstalled("ApachiiHair.esm")
		female = FillHairs(female, "ApachiiHair.esm", ApachiiFemaleHairs(), femaleHairIds, femaleHairMods)
		male = FillHairs(male, "ApachiiHair.esm", ApachiiMaleHairs(), maleHairIds, maleHairMods)
	endif
	femaleHairCount = female
	maleHairCount = male
	Debug.Trace("[DW] hair pool female " + female + " male " + male)
	if female <= 0 && male <= 0
		Debug.Trace("[DW] no hair pack installed. warlords keep the race hair.")
	endif
EndFunction

int Function FillHairs(int n, string plugin, int[] ids, int[] destIds, string[] destMods)
	int i = 0
	while i < ids.Length && destIds && n < destIds.Length
		; Keep only forms that actually resolve so a bad id cannot empty the pool.
		HeadPart hair = Game.GetFormFromFile(ids[i], plugin) as HeadPart
		if hair && hair.GetType() == 3 && !PartIsSmp(hair)
			destIds[n] = ids[i]
			destMods[n] = plugin
			n += 1
		endif
		i += 1
	endwhile
	return n
EndFunction
