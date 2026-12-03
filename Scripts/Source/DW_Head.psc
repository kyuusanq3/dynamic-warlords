Scriptname DW_Head extends Quest
{Face, hair, race, and actor-model helpers. DW_MainController extends this.}

bool hairReady
int femaleHairCount
int maleHairCount
int[] femaleHairIds
string[] femaleHairMods
int[] maleHairIds
string[] maleHairMods
HeadPart faceHair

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

Function Note(string msg)
	Debug.Trace("[DW] " + msg)
	Debug.Notification("DW: " + msg)
EndFunction

float Function GameHealthScale()
	int d = Game.GetDifficulty()
	if d <= 0
		return 0.75
	elseif d == 1
		return 0.85
	elseif d == 2
		return 1.0
	elseif d == 3
		return 1.25
	elseif d == 4
		return 1.5
	endif
	return 2.0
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
	; Nord-templated faces stay human when SetRace swaps the body. A Khajiit
	; or Argonian body on that face is the hybrid. Never apply those races,
	; and replace one that an earlier spawn already stored on the actor.
	if !garrison
		return
	endif
	Race picked = None
	int guard = 0
	while guard < 8 && !picked
		picked = RandomNonBeastRace()
		guard += 1
	endwhile
	if !picked || IsBeastRace(picked)
		picked = NordRace()
	endif
	if !picked || IsBeastRace(picked)
		return
	endif
	garrison.SetRace(picked)
	if IsBeastRace(garrison.GetRace())
		Race nord = NordRace()
		if nord
			garrison.SetRace(nord)
		endif
	endif
EndFunction

Race Function RandomNonBeastRace()
	FormList list = NonBeastRaces()
	if !list || list.GetSize() <= 0
		list = AllRaces()
	endif
	if !list || list.GetSize() <= 0
		return None
	endif
	Race picked = list.GetAt(Utility.RandomInt(0, list.GetSize() - 1)) as Race
	if !picked || IsBeastRace(picked)
		return None
	endif
	return picked
EndFunction

Race Function NordRace()
	return Game.GetFormFromFile(0x00013746, "Skyrim.esm") as Race
EndFunction

int Function ReinforcementSlots()
	FormList males = Game.GetFormFromFile(0x00000832, "DynamicWarlords.esp") as FormList
	FormList females = Game.GetFormFromFile(0x00000833, "DynamicWarlords.esp") as FormList
	if !males || !females
		return 0
	endif
	int n = males.GetSize()
	if females.GetSize() < n
		n = females.GetSize()
	endif
	return n
EndFunction

Cell Function CellOf(Actor who)
	if !who
		return None
	endif
	return who.GetParentCell()
EndFunction

int Function PushCell(Cell[] cells, int n, Cell candidate)
	if !candidate || n >= cells.Length
		return n
	endif
	int i = 0
	while i < n
		if cells[i] == candidate
			return n
		endif
		i += 1
	endwhile
	cells[n] = candidate
	return n + 1
EndFunction

string[] Function FemaleNames()
	string[] names = new string[40]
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
	names[16] = "Runa"
	names[17] = "Freja"
	names[18] = "Sigrid"
	names[19] = "Revna"
	names[20] = "Bodil"
	names[21] = "Gunnhild"
	names[22] = "Thyra"
	names[23] = "Solveig"
	names[24] = "Hrefna"
	names[25] = "Ashild"
	names[26] = "Eydis"
	names[27] = "Haldis"
	names[28] = "Jorunn"
	names[29] = "Magnhild"
	names[30] = "Sigrun"
	names[31] = "Tove"
	names[32] = "Unn"
	names[33] = "Valdis"
	names[34] = "Yrsa"
	names[35] = "Dagny"
	names[36] = "Hildr"
	names[37] = "Idunn"
	names[38] = "Kelda"
	names[39] = "Nessa"
	return names
EndFunction

string[] Function MaleNames()
	string[] names = new string[40]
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
	names[16] = "Bram"
	names[17] = "Einar"
	names[18] = "Frode"
	names[19] = "Gunnar"
	names[20] = "Harald"
	names[21] = "Ingmar"
	names[22] = "Knut"
	names[23] = "Magnus"
	names[24] = "Orm"
	names[25] = "Ragnar"
	names[26] = "Sigurd"
	names[27] = "Stig"
	names[28] = "Torsten"
	names[29] = "Viggo"
	names[30] = "Yngvar"
	names[31] = "Haldor"
	names[32] = "Kjell"
	names[33] = "Marden"
	names[34] = "Rurik"
	names[35] = "Torbjorn"
	names[36] = "Valtar"
	names[37] = "Korvir"
	names[38] = "Logar"
	names[39] = "Sten"
	return names
EndFunction

string[] Function Epithets()
	string[] names = new string[24]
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
	names[12] = "the Keen"
	names[13] = "the Bold"
	names[14] = "the Silent"
	names[15] = "the Cruel"
	names[16] = "the Stone"
	names[17] = "the Wolf"
	names[18] = "the Storm"
	names[19] = "the Shield"
	names[20] = "the Hollow"
	names[21] = "the Burning"
	names[22] = "the Cunning"
	names[23] = "the Unbroken"
	return names
EndFunction

int[] Function EpithetTraits()
	int[] traits = new int[24]
	int i = 0
	while i < 12
		traits[i] = i
		i += 1
	endwhile
	traits[12] = 4
	traits[13] = 5
	traits[14] = 6
	traits[15] = 1
	traits[16] = 11
	traits[17] = 4
	traits[18] = 2
	traits[19] = 3
	traits[20] = 9
	traits[21] = 7
	traits[22] = 10
	traits[23] = 0
	return traits
EndFunction

bool Function LivingName(Actor who, string name)
	if !who || name == "" || who.IsDead()
		return false
	endif
	return who.GetDisplayName() == name
EndFunction

DW_Hunt Function HuntQuest()
	return Game.GetFormFromFile(0x00000822, "DynamicWarlords.esp") as DW_Hunt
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
		who.SetActorValue("Aggression", 2)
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

Function PullToPlayer(Actor who, int slot)
	Actor player = Game.GetPlayer()
	if !who || !player || who.IsDead()
		return
	endif
	Cell here = player.GetParentCell()
	Cell there = who.GetParentCell()
	if here && there && here == there
		float dist = who.GetDistance(player)
		if dist > 0.0 && dist < 4096.0
			return
		endif
	endif
	MoveNear(who, player, slot)
	who.EvaluatePackage()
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
	who.StartCombat(enemy)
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
	if !who.Is3DLoaded()
		return
	endif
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

EffectShader Function SummonGlow()
	return Game.GetFormFromFile(0x0003F811, "Skyrim.esm") as EffectShader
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

Faction Function SwornFaction()
	return Game.GetFormFromFile(0x000008C1, "DynamicWarlords.esp") as Faction
EndFunction

ActorBase Function SwornBase(Actor who)
	int id = 0x000008BF
	ActorBase base = who.GetActorBase()
	if base && base.GetSex() == 1
		id = 0x000008C0
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as ActorBase
EndFunction

ActorBase Function PoolBase(bool woman, int index)
	if index < 0 || index > 15
		return None
	endif
	int id = 0x000008D0 + index
	if woman
		id = 0x000008E0 + index
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as ActorBase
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

FormList Function SwornBases()
	return Game.GetFormFromFile(0x000008F0, "DynamicWarlords.esp") as FormList
EndFunction

Function RollSwornLooks(Actor who, bool rerollRace)
	if !who || who.Is3DLoaded()
		return
	endif
	ActorBase base = who.GetActorBase()
	if !IsPoolBase(base)
		return
	endif
	if rerollRace
		ApplyRace(who, false)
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

Function PaintSwornFace(Actor who, bool waitForBody)
	if !who || IsBeastRace(who.GetRace())
		return
	endif
	if waitForBody
		int spins = 0
		while !who.Is3DLoaded() && spins < 25
			WaitSeconds(0.1)
			spins += 1
		endwhile
		if who.Is3DLoaded()
			WaitSeconds(0.2)
		endif
	endif
	if !who.Is3DLoaded()
		Debug.Trace("[DW] head parts skipped, body was not loaded")
		return
	endif
	; The face swap finishes rebuilding the head a moment later. Hair written
	; before that rebuild is replaced, so the style goes on after it settles,
	; and nothing writes the head a second time.
	who.SetScale(1.0)
	ApplyModFace(who)
	WaitSeconds(1.5)
	ActorBase base = who.GetActorBase()
	bool woman = base && base.GetSex() == 1
	ApplyRandomHair(who, woman)
	who.SetScale(1.0)
	Debug.Trace("[DW] wore hair " + PartLabel(faceHair))
EndFunction

string Function PartLabel(HeadPart part)
	if !part
		return "none"
	endif
	string name = part.GetPartName()
	if name == ""
		return "" + part.GetFormID()
	endif
	return name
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
				WearShown(who, head)
				Debug.Trace("[DW] high poly head " + headId)
			endif
		endif
		HeadPart brows = RandomBrows(woman, IsOrcRace(body))
		if brows
			WearShown(who, brows)
		endif
		if !woman
			HeadPart beard = RandomBeard()
			if beard
				WearShown(who, beard)
			endif
		endif
	endif
	if Game.IsPluginInstalled("TheEyesOfBeauty.esp")
		HeadPart eyes = RandomEyes(body, woman)
		if eyes
			WearShown(who, eyes)
			Debug.Trace("[DW] mod eyes " + eyes.GetFormID())
		endif
	endif
EndFunction

Function RestoreVanillaHead(Actor who)
	ActorBase base = who.GetActorBase()
	if !base
		return
	endif
	if base.GetSex() == 1
		PutHeadPart(base, 0x000EC1B2)
		PutHeadPart(base, 0x00051146)
		PutHeadPart(base, 0x0007291A)
		PutHeadPart(base, 0x000E4D91)
	else
		PutHeadPart(base, 0x0008555F)
		PutHeadPart(base, 0x00051405)
		PutHeadPart(base, 0x000CDD71)
		PutHeadPart(base, 0x00024259)
		PutHeadPart(base, 0x000C716E)
	endif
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

bool Function SameRace(Race body, int id)
	if !body
		return false
	endif
	Race other = Game.GetFormFromFile(id, "Skyrim.esm") as Race
	return other && body == other
EndFunction

bool Function IsOrcRace(Race body)
	return SameRace(body, 0x00013747)
EndFunction

bool Function IsElfRace(Race body)
	if SameRace(body, 0x00013742)
		return true
	endif
	if SameRace(body, 0x00013743)
		return true
	endif
	return SameRace(body, 0x00013749)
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

int[] Function FemaleBrows()
	int[] ids = new int[11]
	ids[0] = 0x00000A30
	ids[1] = 0x00000A31
	ids[2] = 0x00000A32
	ids[3] = 0x00000A33
	ids[4] = 0x00000A34
	ids[5] = 0x00000A35
	ids[6] = 0x00000A36
	ids[7] = 0x00000A37
	ids[8] = 0x00000A38
	ids[9] = 0x00000A39
	ids[10] = 0x00000A3A
	return ids
EndFunction

int[] Function MaleBrows()
	int[] ids = new int[11]
	ids[0] = 0x00000931
	ids[1] = 0x00000932
	ids[2] = 0x00000933
	ids[3] = 0x00000934
	ids[4] = 0x00000935
	ids[5] = 0x00000936
	ids[6] = 0x00000937
	ids[7] = 0x00000938
	ids[8] = 0x00000939
	ids[9] = 0x0000093A
	ids[10] = 0x0000093B
	return ids
EndFunction

int[] Function OrcBrows()
	int[] ids = new int[5]
	ids[0] = 0x00000941
	ids[1] = 0x00000942
	ids[2] = 0x00000943
	ids[3] = 0x00000944
	ids[4] = 0x00000945
	return ids
EndFunction

int[] Function Beards()
	int[] ids = new int[12]
	ids[0] = 0x00000901
	ids[1] = 0x00000903
	ids[2] = 0x00000906
	ids[3] = 0x00000909
	ids[4] = 0x0000090C
	ids[5] = 0x0000090F
	ids[6] = 0x00000912
	ids[7] = 0x00000915
	ids[8] = 0x00000918
	ids[9] = 0x0000091B
	ids[10] = 0x0000091E
	ids[11] = 0x00000922
	return ids
EndFunction

int[] Function FemaleHumanEyes()
	int[] ids = new int[12]
	ids[0] = 0x0000B03C
	ids[1] = 0x0000B03D
	ids[2] = 0x0000B038
	ids[3] = 0x0000B050
	ids[4] = 0x0000B051
	ids[5] = 0x0000B052
	ids[6] = 0x000012CD
	ids[7] = 0x000012CE
	ids[8] = 0x000012D0
	ids[9] = 0x0000438B
	ids[10] = 0x0000183A
	ids[11] = 0x000012D3
	return ids
EndFunction

int[] Function MaleHumanEyes()
	int[] ids = new int[12]
	ids[0] = 0x0000B5C9
	ids[1] = 0x0000B5C8
	ids[2] = 0x0000B5CA
	ids[3] = 0x0000B5CC
	ids[4] = 0x0000B5CD
	ids[5] = 0x0000B5CE
	ids[6] = 0x00002DCA
	ids[7] = 0x00002DCC
	ids[8] = 0x00002DCE
	ids[9] = 0x0000B5CF
	ids[10] = 0x0000B5D0
	ids[11] = 0x0000B5D1
	return ids
EndFunction

int[] Function FemaleElfEyes()
	int[] ids = new int[10]
	ids[0] = 0x00005ECE
	ids[1] = 0x00004E68
	ids[2] = 0x00004E6F
	ids[3] = 0x00004E71
	ids[4] = 0x00004E70
	ids[5] = 0x00004E69
	ids[6] = 0x00004E72
	ids[7] = 0x00004E6D
	ids[8] = 0x00004E6E
	ids[9] = 0x00004E6C
	return ids
EndFunction

int[] Function MaleElfEyes()
	int[] ids = new int[8]
	ids[0] = 0x00005EE3
	ids[1] = 0x00005ED2
	ids[2] = 0x00005ED3
	ids[3] = 0x00005ED1
	ids[4] = 0x00005EDF
	ids[5] = 0x00005EDE
	ids[6] = 0x00005EDC
	ids[7] = 0x00005EDD
	return ids
EndFunction

int[] Function FemaleOrcEyes()
	int[] ids = new int[4]
	ids[0] = 0x00007487
	ids[1] = 0x00007489
	ids[2] = 0x00006F20
	ids[3] = 0x00007488
	return ids
EndFunction

int[] Function MaleOrcEyes()
	int[] ids = new int[4]
	ids[0] = 0x0000748A
	ids[1] = 0x0000748C
	ids[2] = 0x00006F21
	ids[3] = 0x0000748B
	return ids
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
	if modCount > 0 && TryModHair(who, woman, true)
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
				who.ChangeHeadPart(hair)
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

FormList Function VanillaHairs(bool woman)
	int id = 0x000008F3
	if woman
		id = 0x000008F2
	endif
	return Game.GetFormFromFile(id, "DynamicWarlords.esp") as FormList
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
	int col = slot % 5
	int row = slot / 5
	float ox = (col - 2) * 90.0
	float oy = row * 90.0
	who.MoveTo(marker, ox, oy, 0.0, true)
EndFunction

Spell Function PlantSpell()
	return Game.GetFormFromFile(0x000008B7, "DynamicWarlords.esp") as Spell
EndFunction

Spell Function CallSpell()
	return Game.GetFormFromFile(0x000008B9, "DynamicWarlords.esp") as Spell
EndFunction

Spell Function MusterAbility()
	return Game.GetFormFromFile(0x000008BB, "DynamicWarlords.esp") as Spell
EndFunction

Armor Function DominionRing()
	return Game.GetFormFromFile(0x000008B1, "DynamicWarlords.esp") as Armor
EndFunction

Activator Function BannerBase()
	return Game.GetFormFromFile(0x000008B2, "DynamicWarlords.esp") as Activator
EndFunction

FormList Function BannerBearers()
	return Game.GetFormFromFile(0x000008B3, "DynamicWarlords.esp") as FormList
EndFunction

FormList Function ActiveMuster()
	return Game.GetFormFromFile(0x000008B4, "DynamicWarlords.esp") as FormList
EndFunction

Faction Function MusterFaction()
	return Game.GetFormFromFile(0x000008B5, "DynamicWarlords.esp") as Faction
EndFunction

Keyword Function CallToken()
	return Game.GetFormFromFile(0x000008B0, "DynamicWarlords.esp") as Keyword
EndFunction

Keyword Function CityKeyword()
	return Game.GetFormFromFile(0x00013168, "Skyrim.esm") as Keyword
EndFunction

ObjectReference Function RallyMarker()
	return Game.GetFormFromFile(0x000008BE, "DynamicWarlords.esp") as ObjectReference
EndFunction

Message Function NoFortMessage()
	return Game.GetFormFromFile(0x000008BC, "DynamicWarlords.esp") as Message
EndFunction

Message Function NoOneMessage()
	return Game.GetFormFromFile(0x000008BD, "DynamicWarlords.esp") as Message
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

Function DropModel(Actor who)
	if !who
		return
	endif
	if !who.Is3DLoaded()
		if !who.IsDisabled()
			who.Disable(false)
			WaitSeconds(0.1)
		endif
		return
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

Function WaitSeconds(float seconds)
	if Utility.IsInMenuMode()
		Utility.WaitMenuMode(seconds)
	else
		Utility.Wait(seconds)
	endif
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

bool Function PartIsSmp(HeadPart hair)
	if !hair
		return true
	endif
	string part = hair.GetPartName()
	if part == ""
		return false
	endif
	if StringUtil.Find(part, "SMP") >= 0 || StringUtil.Find(part, "smp") >= 0
		return true
	endif
	if StringUtil.Find(part, "HDT") >= 0 || StringUtil.Find(part, "hdt") >= 0
		return true
	endif
	return false
EndFunction

bool Function IsBeastRace(Race actorRace)
	if !actorRace
		return false
	endif
	Race khajiit = Game.GetFormFromFile(0x00013745, "Skyrim.esm") as Race
	Race argonian = Game.GetFormFromFile(0x00013740, "Skyrim.esm") as Race
	Race khajiitVampire = Game.GetFormFromFile(0x0008883C, "Skyrim.esm") as Race
	Race argonianVampire = Game.GetFormFromFile(0x0008883A, "Skyrim.esm") as Race
	if actorRace == khajiit || actorRace == argonian || actorRace == khajiitVampire || actorRace == argonianVampire
		return true
	endif
	string name = actorRace.GetName()
	if name == ""
		return false
	endif
	if StringUtil.Find(name, "Khajiit") >= 0 || StringUtil.Find(name, "khajiit") >= 0
		return true
	endif
	if StringUtil.Find(name, "Argonian") >= 0 || StringUtil.Find(name, "argonian") >= 0
		return true
	endif
	return false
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

Function ScrubBeast(Actor who)
	if !who || who.IsDead() || !IsBeastRace(who.GetRace())
		return
	endif
	bool enableAgain = !who.IsDisabled()
	if !ModelIsDown(who)
		Debug.Trace("[DW] beast body left in place, model stayed loaded.")
		return
	endif
	ApplyRace(who, false)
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

int[] Function KsFemaleHairs()
	int[] ids = new int[30]
	ids[0] = 0x00016203
	ids[1] = 0x0002D725
	ids[2] = 0x0002D71D
	ids[3] = 0x00000D62
	ids[4] = 0x00000D64
	ids[5] = 0x00000D66
	ids[6] = 0x00000D68
	ids[7] = 0x00000D6A
	ids[8] = 0x00000D6E
	ids[9] = 0x00000D70
	ids[10] = 0x00000D72
	ids[11] = 0x000012D6
	ids[12] = 0x000012D8
	ids[13] = 0x000012DA
	ids[14] = 0x000012DC
	ids[15] = 0x000012DE
	ids[16] = 0x00001842
	ids[17] = 0x00001844
	ids[18] = 0x00002872
	ids[19] = 0x00002874
	ids[20] = 0x00002876
	ids[21] = 0x00002878
	ids[22] = 0x0000287A
	ids[23] = 0x0000287C
	ids[24] = 0x0000287E
	ids[25] = 0x00002880
	ids[26] = 0x00002882
	ids[27] = 0x00002DE6
	ids[28] = 0x0000334A
	ids[29] = 0x00003E12
	return ids
EndFunction

int[] Function KsMaleHairs()
	int[] ids = new int[20]
	ids[0] = 0x000ADC57
	ids[1] = 0x0000230C
	ids[2] = 0x0000230E
	ids[3] = 0x00006ECA
	ids[4] = 0x00007438
	ids[5] = 0x0000743B
	ids[6] = 0x0000799F
	ids[7] = 0x00009491
	ids[8] = 0x00009493
	ids[9] = 0x0000AA29
	ids[10] = 0x0000CA99
	ids[11] = 0x0000CFFD
	ids[12] = 0x0000DAC5
	ids[13] = 0x0000DAC7
	ids[14] = 0x0000F062
	ids[15] = 0x0000F075
	ids[16] = 0x0000F077
	ids[17] = 0x0000F079
	ids[18] = 0x000100B0
	ids[19] = 0x000100B2
	return ids
EndFunction

int[] Function ApachiiFemaleHairs()
	; Human styles only. Elf and Orc-only Apachii entries are skipped so a
	; Nord-templated face keeps a matching hair.
	int[] ids = new int[16]
	ids[0] = 0x00001DA7
	ids[1] = 0x00001DA8
	ids[2] = 0x00001DAA
	ids[3] = 0x00000D65
	ids[4] = 0x0000230F
	ids[5] = 0x00000D62
	ids[6] = 0x000012C9
	ids[7] = 0x000038A6
	ids[8] = 0x000012CB
	ids[9] = 0x000012CD
	ids[10] = 0x000012CF
	ids[11] = 0x00001836
	ids[12] = 0x00001837
	ids[13] = 0x00001838
	ids[14] = 0x0000693A
	ids[15] = 0x00006EA7
	return ids
EndFunction

int[] Function ApachiiMaleHairs()
	int[] ids = new int[11]
	ids[0] = 0x00002317
	ids[1] = 0x00002318
	ids[2] = 0x00002319
	ids[3] = 0x00003E17
	ids[4] = 0x00003E18
	ids[5] = 0x00003E19
	ids[6] = 0x00003E1A
	ids[7] = 0x00003E1B
	ids[8] = 0x00003E1C
	ids[9] = 0x00003E1D
	ids[10] = 0x00007EDD
	return ids
EndFunction
