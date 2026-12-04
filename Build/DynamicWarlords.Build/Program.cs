using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

// DynamicWarlords.esp builder.
//
// Phase 0: start-game-enabled controller quest + player alias. OnInit prints
//          "Dynamic Warlords loaded." so we know the plugin and script fired.
// Phase 1: watches Fort Greymoor. After a clear + RespawnDays, once the player
//          has left, a garrison enables: five in the keep, ten watching outside.
//          Boss death restarts the wait.

const string skyrimData = @"C:\Games\Steam\steamapps\common\Skyrim Special Edition\Data";
const string espName = "DynamicWarlords.esp";
var outputDir = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "..", ".."));
var espPath = Path.Combine(outputDir, espName);

using var skyrim = SkyrimMod.CreateFromBinaryOverlay(Path.Combine(skyrimData, "Skyrim.esm"), SkyrimRelease.SkyrimSE);

var mod = new SkyrimMod(new ModKey("DynamicWarlords", ModType.Plugin), SkyrimRelease.SkyrimSE);
mod.ModHeader.Flags |= SkyrimModHeader.HeaderFlag.Small;

// ---- Vanilla links ------------------------------------------------------------
var greymoorLocation = Link<ILocationGetter>(skyrim, "FortGreymoorLocation");
var bossRefType = Link<ILocationReferenceTypeGetter>(skyrim, "Boss");
var banditFaction = Link<IFactionGetter>(skyrim, "BanditFaction");
var sandboxPackage = Link<IPackageGetter>(skyrim, "DefaultSandboxEditorLocation512");
var meleeTemplate = Link<INpcGetter>(skyrim, "EncBandit06Melee1HNordM");
var rangedTemplate = Link<INpcGetter>(skyrim, "EncBandit06MissileNordM");
var banditBossTemplate = Link<INpcGetter>(skyrim, "EncBandit06Boss1HNordM");

// AI packages come from us, not the bandit template, so they sandbox on the
// post where they are placed (walls, chairs, idle markers) instead of charging
// the player the moment they appear.
NpcConfiguration GarrisonConfig() => new()
{
    TemplateFlags = NpcConfiguration.TemplateFlag.Traits
        | NpcConfiguration.TemplateFlag.Stats
        | NpcConfiguration.TemplateFlag.Factions
        | NpcConfiguration.TemplateFlag.SpellList
        | NpcConfiguration.TemplateFlag.AIData
        | NpcConfiguration.TemplateFlag.ModelAnimation
        | NpcConfiguration.TemplateFlag.BaseData
        | NpcConfiguration.TemplateFlag.Inventory
        | NpcConfiguration.TemplateFlag.Script
        | NpcConfiguration.TemplateFlag.DefPackList
        | NpcConfiguration.TemplateFlag.AttackData
        | NpcConfiguration.TemplateFlag.Keywords
};

Npc MakeGarrison(uint id, string editorId, string? name, IFormLinkGetter<INpcGetter> template, bool boss = false)
{
    var config = GarrisonConfig();
    // Own the faction list. A templated BanditFaction cannot be removed when a
    // beaten warlord is hired for, so the new guards stay enemies of her.
    config.TemplateFlags &= ~NpcConfiguration.TemplateFlag.Factions;
    if (boss)
    {
        // Bosses carry DW_BossActor. Templated scripts would replace it.
        config.TemplateFlags &= ~NpcConfiguration.TemplateFlag.Script;
    }
    var npc = new Npc(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
    {
        EditorID = editorId,
        Configuration = config,
        Template = new FormLinkNullable<INpcSpawnGetter>(template.FormKey),
        Factions = new ExtendedList<RankPlacement>
        {
            new()
            {
                Faction = new FormLink<IFactionGetter>(banditFaction.FormKey),
                Rank = 0
            }
        },
        Packages = new ExtendedList<IFormLinkGetter<IPackageGetter>>
        {
            sandboxPackage
        }
    };
    if (name != null)
    {
        npc.Name = name;
    }
    mod.Npcs.Add(npc);
    return npc;
}

Npc MakeSworn(uint id, string editorId, IFormLinkGetter<INpcGetter> template, IFormLinkGetter<IPackageGetter> home)
{
    var config = GarrisonConfig();
    config.TemplateFlags &= ~NpcConfiguration.TemplateFlag.Script;
    config.TemplateFlags &= ~NpcConfiguration.TemplateFlag.DefPackList;
    config.TemplateFlags &= ~NpcConfiguration.TemplateFlag.Factions;
    config.TemplateFlags &= ~NpcConfiguration.TemplateFlag.AIData;
    var npc = new Npc(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
    {
        EditorID = editorId,
        Name = "Sworn",
        Configuration = config,
        Template = new FormLinkNullable<INpcSpawnGetter>(template.FormKey),
        Packages = new ExtendedList<IFormLinkGetter<IPackageGetter>> { home },
        AIData = new AIData
        {
            Aggression = Aggression.Unaggressive,
            Confidence = Confidence.Average,
            Responsibility = Responsibility.NoCrime,
            Assistance = Assistance.HelpsNobody,
            AggroRadiusBehavior = false
        }
    };
    mod.Npcs.Add(npc);
    return npc;
}

// Face, hair, and weight live on the actor base. A shared sworn base would
// restyle every copy of that sex, so each roster slot gets its own record.
Npc CopySwornFace(INpcGetter face, uint id, string editorId, IFormLinkGetter<IPackageGetter> followPkg, IFormLinkGetter<IPackageGetter> home)
{
    var npc = face.DeepCopy();
    var setter = npc.GetType().GetProperty("FormKey")?.GetSetMethod(true)
        ?? throw new InvalidOperationException("Npc form key is not writable.");
    setter.Invoke(npc, new object[] { new FormKey(mod.ModKey, id) });
    npc.EditorID = editorId;
    npc.Name = "Sworn";
    npc.VirtualMachineAdapter = null;
    if (npc.Configuration == null)
    {
        throw new InvalidOperationException($"{editorId} has no configuration.");
    }
    npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.Script;
    npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.DefPackList;
    npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.Factions;
    npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.AIData;
    npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.AIPackages;
    npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.Traits;
    npc.Factions?.Clear();
    npc.AIData = new AIData
    {
        Aggression = Aggression.Unaggressive,
        Confidence = Confidence.Average,
        Responsibility = Responsibility.NoCrime,
        Assistance = Assistance.HelpsNobody,
        AggroRadiusBehavior = false
    };
    if (npc.Packages == null)
    {
        throw new InvalidOperationException($"{editorId} has no package list.");
    }
    npc.Packages.Clear();
    npc.Packages.Add(followPkg);
    npc.Packages.Add(home);
    if (npc.HeadParts == null || npc.HeadParts.Count == 0 || npc.FaceMorph == null)
    {
        throw new InvalidOperationException($"{editorId} lost its face in the copy.");
    }
    mod.Npcs.Add(npc);
    return npc;
}

static bool HumanHair(string? editorId, bool female)
{
    if (string.IsNullOrEmpty(editorId))
    {
        return false;
    }
    if (editorId.Contains("Child", StringComparison.OrdinalIgnoreCase))
    {
        return false;
    }
    if (editorId.Contains("Khajiit", StringComparison.OrdinalIgnoreCase)
        || editorId.Contains("Argonian", StringComparison.OrdinalIgnoreCase))
    {
        return false;
    }
    bool isFemale = editorId.Contains("Female", StringComparison.OrdinalIgnoreCase);
    if (female)
    {
        return isFemale;
    }
    return editorId.Contains("Male", StringComparison.OrdinalIgnoreCase) && !isFemale;
}

FormList AppearanceList(uint id, string editorId)
{
    var list = new FormList(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
    {
        EditorID = editorId,
        Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
    };
    mod.FormLists.Add(list);
    return list;
}

void AddRecord(FormList list, FormKey key)
{
    list.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(key));
}

var namedBoss = MakeGarrison(0x800, "DW_KragTheBloodied", "Krag the Bloodied", banditBossTemplate, true);
var wallGuard = MakeGarrison(0x802, "DW_WallGuard", null, rangedTemplate);
var lounger = MakeGarrison(0x803, "DW_Lounger", null, meleeTemplate);
var femaleBossTemplate = Link<INpcGetter>(skyrim, "EncBandit06Boss1HNordF");
var femaleRangedTemplate = Link<INpcGetter>(skyrim, "EncBandit06MissileNordF");
var femaleMeleeTemplate = Link<INpcGetter>(skyrim, "EncBandit06Melee1HNordF");
var namedBossF = MakeGarrison(0x804, "DW_SigridTheBloodied", "Sigrid the Bloodied", femaleBossTemplate, true);
var wallGuardF = MakeGarrison(0x805, "DW_WallGuardF", null, femaleRangedTemplate);
var loungerF = MakeGarrison(0x806, "DW_LoungerF", null, femaleMeleeTemplate);
var raidBossNpc = MakeGarrison(0x807, "DW_RaidBoss", "Raider", banditBossTemplate, true);
var raidBossNpcF = MakeGarrison(0x808, "DW_RaidBossF", "Raider", femaleBossTemplate, true);
// Editor-location sandbox sends sworn copies back to the banner they were
// PlaceActorAtMe'd on. Current-location sandbox leaves them stranded wherever
// Call to Arms dropped them after the fight.
var homePackage = Link<IPackageGetter>(skyrim, "DefaultSandboxEditorLocation512");
var sworn = MakeSworn(0x8BF, "DW_Sworn", banditBossTemplate, homePackage);
var swornF = MakeSworn(0x8C0, "DW_SwornF", femaleBossTemplate, homePackage);
Console.WriteLine($"Sworn bases {sworn.EditorID} {swornF.EditorID}");

var garrisonByCell = new Dictionary<string, List<PlacedNpc>>(StringComparer.OrdinalIgnoreCase);
var extraPlaced = new List<(string Cell, PlacedObject Placed)>();
var exteriorSamples = new List<(string Cell, P3Float Pos)>();

// Posts copied from vanilla idle markers / chairs so they already occupy the fort.
var wallEast = PlaceAtVanillaMarker(0x810, wallGuard, 0x000A935D);
var wallWest = PlaceAtVanillaMarker(0x811, wallGuard, 0x000A935A);
var yardFire = PlaceAtVanillaMarker(0x812, lounger, 0x000A9358);
var yardChair = PlaceAtVanillaMarker(0x813, lounger, 0x000A9350);
var hallBench = PlaceAtVanillaMarker(0x814, lounger, 0x000516FD);
var bossRef = PlaceAtVanillaMarker(0x815, namedBoss, 0x0010F259);
var wallEastF = PlaceAtVanillaMarker(0x816, wallGuardF, 0x000A935D);
var wallWestF = PlaceAtVanillaMarker(0x817, wallGuardF, 0x000A935A);
var yardFireF = PlaceAtVanillaMarker(0x818, loungerF, 0x000A9358);
var yardChairF = PlaceAtVanillaMarker(0x819, loungerF, 0x000A9350);
var hallBenchF = PlaceAtVanillaMarker(0x81A, loungerF, 0x000516FD);
var bossRefF = PlaceAtVanillaMarker(0x81B, namedBossF, 0x0010F259);

// List order is the spawn contract. 0x832 / 0x833 are the local form ids.
// 0..3  four more inside the keep. HallBench is the fifth, so the hall stays at five.
// 4..9  six outside watch posts. The two walls and the courtyard are the other four.
// 10..13 four more outside posts. A later rank or a larger party wakes these.
// Hiring only enables empty posts from index 4 on, so paid defenders stay outside.
var reinforcements = new FormList(new FormKey(mod.ModKey, 0x832), SkyrimRelease.SkyrimSE)
{
    EditorID = "DW_Reinforcements",
    Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
};
var reinforcementsF = new FormList(new FormKey(mod.ModKey, 0x833), SkyrimRelease.SkyrimSE)
{
    EditorID = "DW_ReinforcementsF",
    Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
};
mod.FormLists.Add(reinforcements);
mod.FormLists.Add(reinforcementsF);
// Vanilla idle markers and soldier posts, so every guard stands on navmesh.
// Inside the keep first, then the outer watch.
(uint Marker, bool Ranged)[] garrisonPosts =
[
    (0x000E5F99, false), // barracks
    (0x00051475, false), // bench beside the boss
    (0x000E5FAC, true),  // upper hall
    (0x000E5F9E, false), // lower hall
    (0x0001B6A1, true),  // south gate
    (0x0001B6F4, false), // south patrol
    (0x0001B6FB, true),  // west wall
    (0x000A935C, true),  // east rail
    (0x0001B696, false), // north gate
    (0x000A9359, true),  // courtyard overlook
    (0x00051B38, false), // south yard
    (0x0001B705, true),  // north wall
    (0x000A935B, true),  // smith wall
    (0x00051B4E, false), // south command
];
for (int i = 0; i < garrisonPosts.Length; i++)
{
    var post = garrisonPosts[i];
    uint maleId = i < 7 ? (uint)(0x840 + i) : (uint)(0x880 + (i - 7));
    uint femaleId = i < 7 ? (uint)(0x848 + i) : (uint)(0x88C + (i - 7));
    Npc maleNpc = post.Ranged ? wallGuard : lounger;
    Npc femaleNpc = post.Ranged ? wallGuardF : loungerF;
    var male = PlaceAtVanillaMarker(maleId, maleNpc, post.Marker);
    var female = PlaceAtVanillaMarker(femaleId, femaleNpc, post.Marker);
    reinforcements.Items.Add(male.ToLink());
    reinforcementsF.Items.Add(female.ToLink());
}
Console.WriteLine($"Reinforcements {reinforcements.Items.Count}");

WriteFateRecords();
PlaceRaidLine();

WriteGarrisonCells();

// ---- Controller quest ---------------------------------------------------------
var playerKey = new FormKey(skyrim.ModKey, 0x14);
var controller = new Quest(new FormKey(mod.ModKey, 0x801), SkyrimRelease.SkyrimSE)
{
    EditorID = "DW_Controller",
    Name = "Dynamic Warlords",
    Flags = Quest.Flag.StartGameEnabled,
    Priority = 50,
    Aliases = new ExtendedList<QuestAlias>
    {
        new QuestAlias
        {
            ID = 0,
            Name = "PlayerAlias",
            Type = QuestAlias.TypeEnum.Reference,
            // The player is a reserved reference. Without this, the alias stays empty
            // and OnLocationChange / OnPlayerLoadGame never arrive.
            Flags = QuestAlias.Flag.AllowReserved,
            ForcedReference = new FormLinkNullable<IPlacedGetter>(playerKey)
        }
    }
};
mod.Quests.Add(controller);

var mcm = new Quest(new FormKey(mod.ModKey, 0x821), SkyrimRelease.SkyrimSE)
{
    EditorID = "DW_MCM",
    Name = "Dynamic Warlords",
    Flags = Quest.Flag.StartGameEnabled,
    Priority = 40
};
mcm.VirtualMachineAdapter = new QuestAdapter
{
    Version = 5,
    ObjectFormat = 2,
    Scripts = new ExtendedList<ScriptEntry>
    {
        new()
        {
            Name = "DW_MCM",
            Properties = new ExtendedList<ScriptProperty>
            {
                ObjectProp("Controller", controller.ToLink())
            }
        }
    }
};
mod.Quests.Add(mcm);

controller.VirtualMachineAdapter = new QuestAdapter
{
    Version = 5,
    ObjectFormat = 2,
    Scripts = new ExtendedList<ScriptEntry>
    {
        new()
        {
            Name = "DW_MainController",
            Properties = new ExtendedList<ScriptProperty>
            {
                ObjectProp("TargetLocation", greymoorLocation),
                ObjectProp("BossRefType", bossRefType),
                ObjectProp("BanditFaction", banditFaction),
                ObjectProp("WallEast", wallEast.ToLink()),
                ObjectProp("WallWest", wallWest.ToLink()),
                ObjectProp("YardFire", yardFire.ToLink()),
                ObjectProp("YardChair", yardChair.ToLink()),
                ObjectProp("HallBench", hallBench.ToLink()),
                ObjectProp("BossRef", bossRef.ToLink()),
                ObjectProp("WallEastF", wallEastF.ToLink()),
                ObjectProp("WallWestF", wallWestF.ToLink()),
                ObjectProp("YardFireF", yardFireF.ToLink()),
                ObjectProp("YardChairF", yardChairF.ToLink()),
                ObjectProp("HallBenchF", hallBenchF.ToLink()),
                ObjectProp("BossRefF", bossRefF.ToLink()),
                new ScriptBoolProperty
                {
                    Name = "FemalesOnly",
                    Flags = ScriptProperty.Flag.Edited,
                    Data = true
                },
                new ScriptFloatProperty
                {
                    Name = "RespawnDays",
                    Flags = ScriptProperty.Flag.Edited,
                    // 0.25 days ~= 6 in-game hours — short for Phase-1 playtests.
                    // Bump back to 3.0 once the loop feels solid.
                    Data = 0.25f
                },
                new ScriptFloatProperty
                {
                    Name = "PollHours",
                    Flags = ScriptProperty.Flag.Edited,
                    Data = 1.0f
                },
                new ScriptFloatProperty
                {
                    Name = "CombatScale",
                    Flags = ScriptProperty.Flag.Edited,
                    Data = 1.0f
                },
                ObjectProp("Company", controller.ToLink())
            }
        },
        new()
        {
            Name = "DW_Company",
            Properties = new ExtendedList<ScriptProperty>
            {
                ObjectProp("Main", controller.ToLink())
            }
        }
    },
    Aliases = new ExtendedList<QuestFragmentAlias>
    {
        new()
        {
            Version = 5,
            ObjectFormat = 2,
            Property = new ScriptObjectProperty
            {
                // Alias -1 attaches the script to the quest form. It must be the
                // player alias index or a ReferenceAlias script never binds.
                Flags = ScriptProperty.Flag.Edited,
                Alias = 0,
                Object = new FormLinkNullable<ISkyrimMajorRecordGetter>(controller.FormKey)
            },
            Scripts = new ExtendedList<ScriptEntry>
            {
                new()
                {
                    Name = "DW_PlayerAlias"
                }
            }
        }
    }
};

WriteFateDialogue(controller);

WriteDominionRecords();

// ---- Master reference & write -------------------------------------------------
if (!mod.ModHeader.MasterReferences.Any(m => m.Master == skyrim.ModKey))
{
    mod.ModHeader.MasterReferences.Insert(0, new MasterReference { Master = skyrim.ModKey });
}

// Started by the controller when the player reaches the fort. Kept out of the
// SEQ file so it does not run, empty, at every game start.
var huntAliases = new ExtendedList<QuestAlias>
{
    new QuestAlias
    {
        ID = 0,
        Name = "Warlord",
        Type = QuestAlias.TypeEnum.Reference,
        Flags = QuestAlias.Flag.Optional | QuestAlias.Flag.AllowDisabled | QuestAlias.Flag.AllowDead | QuestAlias.Flag.AllowDestroyed | QuestAlias.Flag.QuestObject
    }
};
var musterTargets = new ExtendedList<QuestObjectiveTarget>();
for (int aliasId = 1; aliasId <= 8; aliasId++)
{
    huntAliases.Add(new QuestAlias
    {
        ID = (uint)aliasId,
        Name = "Muster" + aliasId,
        Type = QuestAlias.TypeEnum.Reference,
        Flags = QuestAlias.Flag.Optional | QuestAlias.Flag.AllowDisabled | QuestAlias.Flag.AllowDead | QuestAlias.Flag.AllowDestroyed | QuestAlias.Flag.QuestObject
    });
    musterTargets.Add(new QuestObjectiveTarget { AliasID = aliasId });
}
var hunt = new Quest(new FormKey(mod.ModKey, 0x822), SkyrimRelease.SkyrimSE)
{
    EditorID = "DW_Hunt",
    Name = "Dynamic Warlords",
    Priority = 45,
    Aliases = huntAliases,
    Objectives = new ExtendedList<QuestObjective>
    {
        new QuestObjective
        {
            Index = 10,
            DisplayText = "Defeat <Alias=Warlord>",
            Targets = new ExtendedList<QuestObjectiveTarget>
            {
                new QuestObjectiveTarget
                {
                    AliasID = 0
                }
            }
        },
        new QuestObjective
        {
            Index = 20,
            DisplayText = "Your sworn warlord is answering the call",
            Targets = musterTargets
        }
    }
};
hunt.VirtualMachineAdapter = new QuestAdapter
{
    Version = 5,
    ObjectFormat = 2,
    Scripts = new ExtendedList<ScriptEntry>
    {
        new()
        {
            Name = "DW_Hunt",
            Properties = new ExtendedList<ScriptProperty>
            {
                ObjectProp("Controller", controller.ToLink()),
                new ScriptObjectProperty
                {
                    Name = "WarlordAlias",
                    Flags = ScriptProperty.Flag.Edited,
                    Alias = 0,
                    Object = new FormLinkNullable<ISkyrimMajorRecordGetter>(hunt.FormKey)
                }
            }
        }
    }
};
mod.Quests.Add(hunt);

AttachBossScript(namedBoss);
AttachBossScript(namedBossF);
AttachBossScript(raidBossNpc);
AttachBossScript(raidBossNpcF);

Directory.CreateDirectory(outputDir);
mod.WriteToBinary(espPath);
WriteSeq(espPath, Path.Combine(outputDir, "Seq", "DynamicWarlords.seq"), 0x801, 0x821);
Console.WriteLine($"Wrote {espPath}");

using var written = SkyrimMod.CreateFromBinaryOverlay(espPath, SkyrimRelease.SkyrimSE);
Console.WriteLine($"Masters: {string.Join(", ", written.ModHeader.MasterReferences.Select(m => m.Master.ToString()))}");
Console.WriteLine($"Flags:   {written.ModHeader.Flags}");
foreach (var cell in written.EnumerateMajorRecords<ICellGetter>())
{
    var loc = cell.Location.IsNull ? "none" : cell.Location.FormKey.ToString();
    Console.WriteLine($"  written {cell.EditorID} name='{cell.Name?.String}' loc={loc} zone={(cell.EncounterZone.IsNull ? "none" : cell.EncounterZone.FormKey.ToString())}");
}
Console.WriteLine($"NPCs:    {string.Join(", ", written.Npcs.Select(n => $"{n.EditorID} {n.FormKey}"))}");
var writtenQuest = written.Quests.First(q => q.EditorID == "DW_Controller");
var writtenHunt = written.Quests.First(q => q.EditorID == "DW_Hunt");
Console.WriteLine($"Hunt {writtenHunt.EditorID} {writtenHunt.FormKey} aliases {writtenHunt.Aliases.Count} objectives {writtenHunt.Objectives?.Count} text '{writtenHunt.Objectives?.FirstOrDefault()?.DisplayText}'");
Console.WriteLine($"Quest {writtenQuest.EditorID} {writtenQuest.FormKey} aliases {writtenQuest.Aliases.Count}");
Console.WriteLine($"Dialogue branches {written.DialogBranches.Count} topics {written.DialogTopics.Count}");
foreach (var topic in written.DialogTopics)
{
    if (topic.SubtypeName == RecordType.Null)
    {
        throw new InvalidOperationException($"{topic.EditorID} has a blank SNAM marker; that CTDs the game at load.");
    }
    Console.WriteLine($"  topic {topic.EditorID} {topic.FormKey} sub={topic.Subtype} snam={topic.SubtypeName} infos={topic.Responses.Count}");
}
foreach (var script in writtenQuest.VirtualMachineAdapter!.Scripts)
{
    Console.WriteLine($"  quest script {script.Name}");
    foreach (var prop in script.Properties)
    {
        if (prop is IScriptObjectPropertyGetter obj)
        {
            Console.WriteLine($"    {prop.Name} {obj.Object.FormKey}");
        }
        else if (prop is IScriptFloatPropertyGetter num)
        {
            Console.WriteLine($"    {prop.Name} {num.Data}");
        }
    }
}
foreach (var alias in writtenQuest.VirtualMachineAdapter.Aliases ?? [])
{
    foreach (var script in alias.Scripts ?? [])
    {
        Console.WriteLine($"  alias script {script.Name}");
    }
}

static void WriteSeq(string espPath, string seqPath, params int[] includeFormIds)
{
    var bytes = File.ReadAllBytes(espPath);
    var formIds = new List<int>();
    for (int i = 0; i < bytes.Length - 24; i++)
    {
        if (bytes[i] != (byte)'Q' || bytes[i + 1] != (byte)'U' || bytes[i + 2] != (byte)'S' || bytes[i + 3] != (byte)'T')
        {
            continue;
        }
        uint size = BitConverter.ToUInt32(bytes, i + 4);
        if (size == 0 || size > 10_000)
        {
            continue;
        }
        int questFormId = BitConverter.ToInt32(bytes, i + 12);
        int localId = questFormId & 0xFFFFFF;
        if (questFormId > 0 && includeFormIds.Contains(localId) && !formIds.Contains(questFormId))
        {
            formIds.Add(questFormId);
        }
    }
    if (formIds.Count == 0)
    {
        throw new InvalidOperationException("Could not read the quest form id for the SEQ file.");
    }
    Directory.CreateDirectory(Path.GetDirectoryName(seqPath)!);
    var seq = new byte[formIds.Count * 4];
    for (int i = 0; i < formIds.Count; i++)
    {
        BitConverter.GetBytes(formIds[i]).CopyTo(seq, i * 4);
    }
    File.WriteAllBytes(seqPath, seq);
    Console.WriteLine($"SEQ {seqPath} forms {string.Join(", ", formIds.Select(id => id.ToString("X8")))}");
}

PlacedNpc PlaceAtVanillaMarker(uint refId, Npc npc, uint markerId, float dx = 0f, float dy = 0f)
{
    var (cellName, marker) = FindMarker(markerId);
    var placement = marker.Placement ?? throw new InvalidOperationException($"Marker {markerId:X8} has no placement.");
    var placed = new PlacedNpc(new FormKey(mod.ModKey, refId), SkyrimRelease.SkyrimSE)
    {
        EditorID = $"DW_{npc.EditorID}_{refId:X}",
        Base = new FormLinkNullable<INpcGetter>(npc.FormKey),
        Placement = new Placement
        {
            Position = new P3Float(placement.Position.X + dx, placement.Position.Y + dy, placement.Position.Z),
            Rotation = placement.Rotation
        },
        MajorFlags = PlacedNpc.MajorFlag.Persistent | PlacedNpc.MajorFlag.InitiallyDisabled
    };
    if (dx == 0f && dy == 0f && cellName.Contains("Exterior", StringComparison.Ordinal))
    {
        exteriorSamples.Add((cellName, placement.Position));
    }
    if (!garrisonByCell.TryGetValue(cellName, out var list))
    {
        list = new List<PlacedNpc>();
        garrisonByCell[cellName] = list;
    }
    list.Add(placed);
    return placed;
}

(string CellName, IPlacedGetter Marker) FindMarker(uint markerId)
{
    var key = new FormKey(skyrim.ModKey, markerId);
    foreach (var cell in skyrim.EnumerateMajorRecords<ICellGetter>())
    {
        foreach (var placed in cell.Persistent.Concat(cell.Temporary))
        {
            if (placed.FormKey == key)
            {
                return (cell.EditorID ?? throw new InvalidOperationException($"Cell for {markerId:X8} has no editor id."), placed);
            }
        }
    }
    throw new InvalidOperationException($"Skyrim.esm has no placed ref {markerId:X8}.");
}

void WriteGarrisonCells()
{
    var tamriel = skyrim.Worldspaces.First(w => w.EditorID == "Tamriel");
    Worldspace? exteriorWorld = null;
    foreach (var (cellName, guards) in garrisonByCell)
    {
        var source = skyrim.EnumerateMajorRecords<ICellGetter>().First(c => c.EditorID == cellName);
        var cell = SparseCell(source);
        foreach (var guard in guards)
        {
            cell.Persistent.Add(guard);
        }
        foreach (var extra in extraPlaced)
        {
            if (extra.Cell.Equals(cellName, StringComparison.OrdinalIgnoreCase))
            {
                cell.Persistent.Add(extra.Placed);
            }
        }
        if (cellName.Contains("Exterior", StringComparison.Ordinal))
        {
            exteriorWorld ??= CopyWorldHeader(tamriel);
            AddExteriorCell(tamriel, exteriorWorld, source, cell);
        }
        else
        {
            AddInteriorCell(source, cell);
        }
    }
    if (exteriorWorld != null)
    {
        mod.Worldspaces.Add(exteriorWorld);
    }
    Console.WriteLine("Garrison posts: " + string.Join(", ", garrisonByCell.Select(p => $"{p.Key}:{p.Value.Count}")));
}

Worldspace CopyWorldHeader(IWorldspaceGetter source)
{
    // Do not deep-copy Tamriel. This plugin is light, and a copied header
    // (map data, large refs, height grid) crashes while a save loads a
    // character into a cell. The fields that actually broke the game were a
    // blank name ("Unknown Location") and a blank water height (the flood).
    var defaults = source.LandDefaults ?? throw new InvalidOperationException("Tamriel has no land defaults.");
    var world = new Worldspace(source.FormKey, SkyrimRelease.SkyrimSE)
    {
        EditorID = source.EditorID,
        Name = source.Name?.String,
        Flags = source.Flags,
        LandDefaults = new WorldspaceLandDefaults
        {
            DefaultLandHeight = defaults.DefaultLandHeight,
            DefaultWaterHeight = defaults.DefaultWaterHeight
        },
        LodWaterHeight = source.LodWaterHeight
    };
    if (!source.Water.IsNull)
    {
        world.Water = new FormLinkNullable<IWaterGetter>(source.Water.FormKey);
    }
    if (!source.LodWater.IsNull)
    {
        world.LodWater = new FormLinkNullable<IWaterGetter>(source.LodWater.FormKey);
    }
    if (!source.Climate.IsNull)
    {
        world.Climate = new FormLinkNullable<IClimateGetter>(source.Climate.FormKey);
    }
    if (!source.Location.IsNull)
    {
        world.Location = new FormLinkNullable<ILocationGetter>(source.Location.FormKey);
    }
    if (!source.Music.IsNull)
    {
        world.Music = new FormLinkNullable<IMusicTypeGetter>(source.Music.FormKey);
    }
    // A new worldspace record writes these as 0. Zero bounds shrink Tamriel to
    // the origin, so forts and dungeons lose their location names. A 0 map
    // scale also hides map markers. These are four integers and four floats,
    // not the map image or the height grid that crashed save loads.
    world.ObjectBoundsMin = source.ObjectBoundsMin;
    world.ObjectBoundsMax = source.ObjectBoundsMax;
    world.WorldMapOffsetScale = source.WorldMapOffsetScale;
    world.WorldMapCellOffset = source.WorldMapCellOffset;
    var name = world.Name?.String ?? "(none)";
    var worldLoc = source.Location.IsNull ? "none" : source.Location.FormKey.ToString();
    Console.WriteLine($"Tamriel name '{name}' location {worldLoc} bounds {world.ObjectBoundsMin}..{world.ObjectBoundsMax} mapScale {world.WorldMapOffsetScale} water {defaults.DefaultWaterHeight}");
    if (string.IsNullOrWhiteSpace(name))
    {
        throw new InvalidOperationException("Tamriel override has no worldspace name.");
    }
    return world;
}

Cell SparseCell(ICellGetter source)
{
    var cell = new Cell(source.FormKey, SkyrimRelease.SkyrimSE)
    {
        EditorID = source.EditorID,
        Flags = source.Flags
    };
    if (source.Grid != null)
    {
        cell.Grid = new CellGrid
        {
            Point = source.Grid.Point,
            Flags = source.Grid.Flags
        };
    }
    // The override replaces the cell. Dropping the name or the location link
    // is what the HUD prints as "Unknown Location" inside the fort.
    var name = source.Name?.String;
    if (!string.IsNullOrWhiteSpace(name))
    {
        cell.Name = name;
    }
    if (!source.Location.IsNull)
    {
        cell.Location = new FormLinkNullable<ILocationGetter>(source.Location.FormKey);
    }
    if (!source.EncounterZone.IsNull)
    {
        cell.EncounterZone = new FormLinkNullable<IEncounterZoneGetter>(source.EncounterZone.FormKey);
    }
    if (!source.LightingTemplate.IsNull)
    {
        cell.LightingTemplate = new FormLinkNullable<ILightingTemplateGetter>(source.LightingTemplate.FormKey);
    }
    // Exterior cells with the water flag and no height inherit 0 and flood.
    cell.WaterHeight = source.WaterHeight;
    if (!source.Water.IsNull)
    {
        cell.Water = new FormLinkNullable<IWaterGetter>(source.Water.FormKey);
    }
    var loc = source.Location.IsNull ? "none" : source.Location.FormKey.ToString();
    Console.WriteLine($"Cell {source.EditorID} name '{name}' loc {loc}");
    return cell;
}

void AddInteriorCell(ICellGetter sourceCell, Cell cell)
{
    foreach (var block in skyrim.Cells)
    {
        foreach (var sub in block.SubBlocks)
        {
            if (!sub.Cells.Any(c => c.FormKey == sourceCell.FormKey))
            {
                continue;
            }
            var destBlock = mod.Cells.FirstOrDefault(b => b.BlockNumber == block.BlockNumber);
            if (destBlock == null)
            {
                destBlock = new CellBlock { BlockNumber = block.BlockNumber };
                mod.Cells.Add(destBlock);
            }
            var destSub = destBlock.SubBlocks.FirstOrDefault(s => s.BlockNumber == sub.BlockNumber);
            if (destSub == null)
            {
                destSub = new CellSubBlock { BlockNumber = sub.BlockNumber };
                destBlock.SubBlocks.Add(destSub);
            }
            destSub.Cells.Add(cell);
            return;
        }
    }
    throw new InvalidOperationException($"Could not find interior block for {sourceCell.EditorID}.");
}

void AddExteriorCell(IWorldspaceGetter sourceWorld, Worldspace world, ICellGetter sourceCell, Cell cell)
{
    foreach (var block in sourceWorld.SubCells)
    {
        foreach (var sub in block.Items)
        {
            if (!sub.Items.Any(c => c.FormKey == sourceCell.FormKey))
            {
                continue;
            }
            var destBlock = world.SubCells.FirstOrDefault(b => b.BlockNumberX == block.BlockNumberX && b.BlockNumberY == block.BlockNumberY);
            if (destBlock == null)
            {
                destBlock = new WorldspaceBlock { BlockNumberX = block.BlockNumberX, BlockNumberY = block.BlockNumberY };
                world.SubCells.Add(destBlock);
            }
            var destSub = destBlock.Items.FirstOrDefault(s => s.BlockNumberX == sub.BlockNumberX && s.BlockNumberY == sub.BlockNumberY);
            if (destSub == null)
            {
                destSub = new WorldspaceSubBlock { BlockNumberX = sub.BlockNumberX, BlockNumberY = sub.BlockNumberY };
                destBlock.Items.Add(destSub);
            }
            destSub.Items.Add(cell);
            return;
        }
    }
    throw new InvalidOperationException($"Could not find exterior block for {sourceCell.EditorID}.");
}

static IFormLink<T> Link<T>(ISkyrimModDisposableGetter source, string editorId)
    where T : class, IMajorRecordGetter
{
    var record = source.EnumerateMajorRecords().OfType<T>().FirstOrDefault(r => r.EditorID == editorId);
    if (record == null)
    {
        var near = source.EnumerateMajorRecords().OfType<T>()
            .Select(r => r.EditorID)
            .Where(id => id != null && id.Contains(editorId[..Math.Min(6, editorId.Length)], StringComparison.OrdinalIgnoreCase))
            .Take(30);
        throw new InvalidOperationException($"Skyrim.esm has no {editorId}. Near: {string.Join(", ", near)}");
    }
    return record.ToLink();
}

static ScriptObjectProperty ObjectProp(string name, IFormLinkGetter link)
{
    return new ScriptObjectProperty
    {
        Name = name,
        Flags = ScriptProperty.Flag.Edited,
        Object = new FormLinkNullable<ISkyrimMajorRecordGetter>(link.FormKey)
    };
}

void AttachBossScript(Npc npc)
{
    npc.VirtualMachineAdapter = new VirtualMachineAdapter
    {
        Version = 5,
        ObjectFormat = 2,
        Scripts = new ExtendedList<ScriptEntry>
        {
            new()
            {
                Name = "DW_BossActor",
                Properties = new ExtendedList<ScriptProperty>
                {
                    ObjectProp("Controller", controller.ToLink())
                }
            }
        }
    };
}

void PlaceRally(string cellName, P3Float pos)
{
    var marker = Link<IStaticGetter>(skyrim, "XMarkerHeading");
    var placed = new PlacedObject(new FormKey(mod.ModKey, 0x8BE), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_RallyMarker",
        Base = new FormLinkNullable<IPlaceableObjectGetter>(marker.FormKey),
        Placement = new Placement { Position = pos },
        MajorRecordFlagsRaw = 0x00000400
    };
    extraPlaced.Add((cellName, placed));
    Console.WriteLine($"Rally {cellName} {pos.X:0},{pos.Y:0},{pos.Z:0}");
}

void WriteDominionRecords()
{
    var token = new Keyword(new FormKey(mod.ModKey, 0x8B0), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_CallToken"
    };
    mod.Keywords.Add(token);

    var ringSource = skyrim.Armors.First(a => a.EditorID == "JewelryRingGold");
    var ring = new Armor(new FormKey(mod.ModKey, 0x8B1), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_RingOfDominion",
        Name = "Ring of Dominion",
        Value = ringSource.Value,
        Weight = ringSource.Weight,
        ObjectBounds = ringSource.ObjectBounds == null
            ? null
            : new ObjectBounds
            {
                First = ringSource.ObjectBounds.First,
                Second = ringSource.ObjectBounds.Second
            },
        BodyTemplate = ringSource.BodyTemplate?.DeepCopy(),
        Keywords = new ExtendedList<IFormLinkGetter<IKeywordGetter>>(),
        Armature = new ExtendedList<IFormLinkGetter<IArmorAddonGetter>>()
    };
    if (ringSource.Keywords != null)
    {
        foreach (var keyword in ringSource.Keywords)
        {
            ring.Keywords.Add(keyword);
        }
    }
    ring.Keywords.Add(token.ToLink());
    if (ringSource.Armature != null)
    {
        foreach (var addon in ringSource.Armature)
        {
            ring.Armature.Add(addon);
        }
    }
    ring.VirtualMachineAdapter = new VirtualMachineAdapter
    {
        Version = 5,
        ObjectFormat = 2,
        Scripts = new ExtendedList<ScriptEntry>
        {
            new() { Name = "DW_Token" }
        }
    };
    mod.Armors.Add(ring);

    var bannerStatic = skyrim.Statics.FirstOrDefault(s =>
        s.EditorID != null && s.Model != null && s.EditorID.Contains("Banner", StringComparison.OrdinalIgnoreCase));
    if (bannerStatic == null)
    {
        throw new InvalidOperationException("Skyrim.esm has no banner static.");
    }
    var bannerFile = bannerStatic.Model?.File.DataRelativePath.Path;
    if (string.IsNullOrWhiteSpace(bannerFile))
    {
        throw new InvalidOperationException($"Banner static {bannerStatic.EditorID} has no model file.");
    }
    Console.WriteLine($"Banner model {bannerStatic.EditorID} {bannerFile}");
    var banner = new Mutagen.Bethesda.Skyrim.Activator(new FormKey(mod.ModKey, 0x8B2), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_PlantedBanner",
        Name = "War Banner",
        Model = new Model { File = bannerFile },
        ObjectBounds = new ObjectBounds
        {
            First = new P3Int16(-32, -32, 0),
            Second = new P3Int16(32, 32, 180)
        }
    };
    mod.Activators.Add(banner);

    FormList EmptyList(uint id, string editorId)
    {
        var list = new FormList(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId,
            Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
        };
        mod.FormLists.Add(list);
        return list;
    }
    EmptyList(0x8B3, "DW_BannerBearers");
    EmptyList(0x8B4, "DW_ActiveMuster");

    var playerFaction = Link<IFactionGetter>(skyrim, "PlayerFaction");
    var ally = mod.Factions.First(f => f.EditorID == "DW_AllyFaction");
    var raid = mod.Factions.First(f => f.EditorID == "DW_RaidFaction");
    var muster = new Faction(new FormKey(mod.ModKey, 0x8B5), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_MusterFaction",
        Name = "Banner Muster",
        Relations = new ExtendedList<Relation>()
    };
    muster.Relations.Add(Relate(playerFaction, CombatReaction.Ally));
    muster.Relations.Add(Relate(banditFaction, CombatReaction.Enemy));
    muster.Relations.Add(Relate(ally.ToLink(), CombatReaction.Friend));
    muster.Relations.Add(Relate(raid.ToLink(), CombatReaction.Enemy));
    ally.Relations.Add(Relate(muster.ToLink(), CombatReaction.Friend));
    mod.Factions.Add(muster);

    var swornFaction = new Faction(new FormKey(mod.ModKey, 0x8C1), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_SwornFaction",
        Name = "Sworn Warlords",
        Relations = new ExtendedList<Relation>()
    };
    swornFaction.Relations.Add(Relate(playerFaction, CombatReaction.Ally));
    swornFaction.Relations.Add(Relate(ally.ToLink(), CombatReaction.Friend));
    swornFaction.Relations.Add(Relate(muster.ToLink(), CombatReaction.Friend));
    ally.Relations.Add(Relate(swornFaction.ToLink(), CombatReaction.Friend));
    muster.Relations.Add(Relate(swornFaction.ToLink(), CombatReaction.Friend));
    mod.Factions.Add(swornFaction);

    // Highest package on the sworn bases. It only runs while they are in the
    // muster faction, so a call follows the player through the fort door.
    // The editor-location sandbox underneath still holds them at the banner
    // once the faction is removed.
    var followSrc = skyrim.Packages.First(p => p.EditorID == "DefaultFollowPlayer");
    var follow = followSrc.DeepCopy();
    var keySetter = follow.GetType().GetProperty("FormKey")?.GetSetMethod(true)
        ?? throw new InvalidOperationException("Package form key is not writable.");
    keySetter.Invoke(follow, new object[] { new FormKey(mod.ModKey, 0x8C2) });
    follow.EditorID = "DW_MusterFollow";
    var musterCheck = new GetInFactionConditionData();
    musterCheck.Faction = new FormLinkOrIndex<IFactionGetter>(musterCheck, muster.FormKey);
    follow.Conditions.Add(new ConditionFloat
    {
        CompareOperator = CompareOperator.EqualTo,
        ComparisonValue = 1,
        Data = musterCheck
    });
    mod.Packages.Add(follow);
    sworn.Packages.Insert(0, follow.ToLink());
    swornF.Packages.Insert(0, follow.ToLink());
    Console.WriteLine($"Muster follow {follow.FormKey} on {sworn.EditorID} {swornF.EditorID}");

    var swornBases = AppearanceList(0x8F0, "DW_SwornBases");
    AddRecord(swornBases, sworn.FormKey);
    AddRecord(swornBases, swornF.FormKey);
    var maleFace = skyrim.Npcs.First(n => n.FormKey == banditBossTemplate.FormKey);
    var femaleFace = skyrim.Npcs.First(n => n.FormKey == femaleBossTemplate.FormKey);
    for (int i = 0; i < 16; i++)
    {
        var male = CopySwornFace(maleFace, (uint)(0x8D0 + i), $"DW_SwornM{i:00}", follow.ToLink(), homePackage);
        var female = CopySwornFace(femaleFace, (uint)(0x8E0 + i), $"DW_SwornF{i:00}", follow.ToLink(), homePackage);
        AddRecord(swornBases, male.FormKey);
        AddRecord(swornBases, female.FormKey);
        if (i == 0)
        {
            Console.WriteLine($"Sworn faces {male.EditorID} parts {male.HeadParts?.Count}, {female.EditorID} parts {female.HeadParts?.Count}");
        }
    }

    var hairColors = AppearanceList(0x8F1, "DW_HairColors");
    var colorMatches = skyrim.Colors
        .Where(c => c.EditorID != null && c.EditorID.Contains("Hair", StringComparison.OrdinalIgnoreCase))
        .ToList();
    int colorStep = Math.Max(1, colorMatches.Count / 40);
    for (int i = 0; i < colorMatches.Count && hairColors.Items.Count < 40; i += colorStep)
    {
        AddRecord(hairColors, colorMatches[i].FormKey);
    }
    Console.WriteLine($"Hair colors {hairColors.Items.Count} of {colorMatches.Count}");

    void AddHairs(uint id, string editorId, bool female)
    {
        var list = AppearanceList(id, editorId);
        var matches = skyrim.HeadParts
            .Where(p => p.Type == HeadPart.TypeEnum.Hair && HumanHair(p.EditorID, female))
            .ToList();
        int step = Math.Max(1, matches.Count / 32);
        for (int i = 0; i < matches.Count && list.Items.Count < 32; i += step)
        {
            AddRecord(list, matches[i].FormKey);
        }
        Console.WriteLine($"{editorId} {list.Items.Count} of {matches.Count}");
    }
    AddHairs(0x8F2, "DW_FemaleHairs", true);
    AddHairs(0x8F3, "DW_MaleHairs", false);

    var equip = Link<IEquipTypeGetter>(skyrim, "EitherHand");
    var voice = Link<IEquipTypeGetter>(skyrim, "Voice");
    var plantEffect = ScriptEffect(0x8B6, "DW_PlantBannerEffect", "Plant Banner", "DW_Banner", false);
    var callEffect = ScriptEffect(0x8B8, "DW_CallToArmsEffect", "Call to Arms", "DW_CallEffect", false);
    var musterEffect = ScriptEffect(0x8BA, "DW_MusterEffect", "Muster", "DW_MusterEffect", true);
    mod.MagicEffects.Add(plantEffect);
    mod.MagicEffects.Add(callEffect);
    mod.MagicEffects.Add(musterEffect);

    mod.Spells.Add(Power(0x8B7, "DW_PlantBanner", "Plant Banner", SpellType.LesserPower, plantEffect, equip, 1));
    mod.Spells.Add(Power(0x8B9, "DW_CallToArms", "Call to Arms", SpellType.Power, callEffect, voice, 1));
    mod.Spells.Add(Power(0x8BB, "DW_MusterAbility", "Muster", SpellType.Ability, musterEffect, equip, 0));

    mod.Messages.Add(Box(0x8BC, "DW_NoFortMessage", "No garrisoned fort answers the call.", "OK"));
    mod.Messages.Add(Box(0x8BD, "DW_NoOneMessage", "No one answers the call.", "OK"));
}

MagicEffect ScriptEffect(uint id, string editorId, string name, string scriptName, bool constant)
{
    var props = new ExtendedList<ScriptProperty>
    {
        ObjectProp("Controller", controller.ToLink())
    };
    var flags = MagicEffect.Flag.NoMagnitude | MagicEffect.Flag.NoArea | MagicEffect.Flag.HideInUI | MagicEffect.Flag.NoHitEvent;
    return new MagicEffect(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
    {
        EditorID = editorId,
        Name = name,
        Flags = flags,
        BaseCost = 0,
        CastType = constant ? CastType.ConstantEffect : CastType.FireAndForget,
        TargetType = TargetType.Self,
        CastingSoundLevel = SoundLevel.Silent,
        Archetype = new MagicEffectArchetype
        {
            Type = MagicEffectArchetype.TypeEnum.Script
        },
        VirtualMachineAdapter = new VirtualMachineAdapter
        {
            Version = 5,
            ObjectFormat = 2,
            Scripts = new ExtendedList<ScriptEntry>
            {
                new()
                {
                    Name = scriptName,
                    Properties = props
                }
            }
        }
    };
}

Spell Power(uint id, string editorId, string name, SpellType type, MagicEffect effect, IFormLink<IEquipTypeGetter> equip, int duration)
{
    return new Spell(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
    {
        EditorID = editorId,
        Name = name,
        Type = type,
        CastType = type == SpellType.Ability ? CastType.ConstantEffect : CastType.FireAndForget,
        TargetType = TargetType.Self,
        ChargeTime = 0,
        CastDuration = 0,
        EquipmentType = new FormLinkNullable<IEquipTypeGetter>(equip.FormKey),
        Effects = new ExtendedList<Effect>
        {
            new()
            {
                BaseEffect = new FormLinkNullable<IMagicEffectGetter>(effect.FormKey),
                Data = new EffectData
                {
                    Magnitude = 0,
                    Area = 0,
                    Duration = duration
                }
            }
        }
    };
}

void WriteFateDialogue(Quest controller)
{
    var playerFaction = Link<IFactionGetter>(skyrim, "PlayerFaction");
    var yield = new Faction(new FormKey(mod.ModKey, 0x8A4), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_YieldFaction",
        Name = "Yielding Warlord",
        Relations = new ExtendedList<Relation>()
    };
    // Friend of the player so a beaten warlord can be spoken to. She is not
    // an ally yet: that happens only if the player says so.
    yield.Relations.Add(Relate(playerFaction, CombatReaction.Friend));
    mod.Factions.Add(yield);

    ConditionFloat InYield()
    {
        var data = new GetInFactionConditionData();
        data.Faction = new FormLinkOrIndex<IFactionGetter>(data, yield.FormKey);
        return new ConditionFloat
        {
            CompareOperator = CompareOperator.EqualTo,
            ComparisonValue = 1,
            Data = data
        };
    }

    DialogResponsesAdapter Fragment(string scriptName)
    {
        return new DialogResponsesAdapter
        {
            Version = 5,
            ObjectFormat = 2,
            Scripts = new ExtendedList<ScriptEntry>
            {
                new()
                {
                    Name = scriptName,
                    Properties = new ExtendedList<ScriptProperty>()
                }
            },
            ScriptFragments = new ScriptFragments
            {
                FileName = scriptName,
                ExtraBindDataVersion = 2,
                OnEnd = new ScriptFragment
                {
                    ScriptName = scriptName,
                    FragmentName = "Fragment_0",
                    ExtraBindDataVersion = 1
                }
            }
        };
    }

    DialogResponseFlags InfoFlags(DialogResponses.Flag flags)
    {
        return new DialogResponseFlags { Flags = flags };
    }

    DialogResponse Line(string text)
    {
        // No sound descriptor. A placeholder silence never finishes, and the
        // dialogue menu then waits on a line that will not play.
        return new DialogResponse
        {
            ResponseNumber = 1,
            Emotion = Emotion.Neutral,
            EmotionValue = 30,
            Text = text,
            Sound = new FormLink<ISoundDescriptorGetter>()
        };
    }

    DialogTopic Choice(uint branchId, uint topicId, uint infoId, string editorId, string prompt, string reply, string scriptName)
    {
        var topic = new DialogTopic(new FormKey(mod.ModKey, topicId), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId + "Topic",
            Name = prompt,
            Priority = 80,
            Category = DialogTopic.CategoryEnum.Topic,
            Subtype = DialogTopic.SubtypeEnum.Custom,
            // Mutagen 0.51 writes SNAM from this field, not from Subtype.
            // A blank marker (0000) is a TESTopic load CTD at the main menu.
            SubtypeName = new RecordType("CUST"),
            Quest = new FormLinkNullable<IQuestGetter>(controller.FormKey),
            Branch = new FormLinkNullable<IDialogBranchGetter>(new FormKey(mod.ModKey, branchId)),
            Responses = new ExtendedList<DialogResponses>
            {
                new(new FormKey(mod.ModKey, infoId), SkyrimRelease.SkyrimSE)
                {
                    EditorID = editorId + "Info",
                    Flags = InfoFlags(DialogResponses.Flag.Goodbye | DialogResponses.Flag.ForceSubtitle | DialogResponses.Flag.NoLipFile),
                    FavorLevel = FavorLevel.None,
                    Prompt = prompt,
                    Conditions = new ExtendedList<Condition> { InYield() },
                    Responses = new ExtendedList<DialogResponse> { Line(reply) },
                    VirtualMachineAdapter = Fragment(scriptName)
                }
            }
        };
        var branch = new DialogBranch(new FormKey(mod.ModKey, branchId), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId + "Branch",
            Quest = new FormLink<IQuestGetter>(controller.FormKey),
            Category = DialogBranch.CategoryType.Player,
            Flags = DialogBranch.Flag.TopLevel,
            StartingTopic = new FormLinkNullable<IDialogTopicGetter>(topic.FormKey)
        };
        mod.DialogBranches.Add(branch);
        mod.DialogTopics.Add(topic);
        return topic;
    }

    Choice(0x8A5, 0x8A6, 0x8A7, "DW_FateAlliance", "Hold this fort in my name.", "The fort stands for you.", "DW_FateAlliance");
    Choice(0x8A8, 0x8A9, 0x8AA, "DW_FateServitude", "Swear yourself to me.", "Point me to your banner.", "DW_FateServitude");
    Choice(0x8AB, 0x8AC, 0x8AD, "DW_FateSlay", "Then die.", "So be it.", "DW_FateSlay");

    var hello = new DialogTopic(new FormKey(mod.ModKey, 0x8AE), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_FateHello",
        Name = "Fate",
        Priority = 90,
        Category = DialogTopic.CategoryEnum.Misc,
        Subtype = DialogTopic.SubtypeEnum.Hello,
        SubtypeName = new RecordType("HELO"),
        Quest = new FormLinkNullable<IQuestGetter>(controller.FormKey),
        Responses = new ExtendedList<DialogResponses>
        {
            new(new FormKey(mod.ModKey, 0x8AF), SkyrimRelease.SkyrimSE)
            {
                EditorID = "DW_FateHelloInfo",
                Flags = InfoFlags(DialogResponses.Flag.ForceSubtitle | DialogResponses.Flag.NoLipFile),
                FavorLevel = FavorLevel.None,
                Conditions = new ExtendedList<Condition> { InYield() },
                Responses = new ExtendedList<DialogResponse> { Line("I am beaten. Speak your judgment.") }
            }
        }
    };
    mod.DialogTopics.Add(hello);
    Console.WriteLine($"Fate dialogue yield {yield.FormKey} hello {hello.FormKey}");
}

void WriteFateRecords()
{
    var playerFaction = Link<IFactionGetter>(skyrim, "PlayerFaction");
    var ally = new Faction(new FormKey(mod.ModKey, 0x850), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_AllyFaction",
        Name = "Warlord Allies",
        Relations = new ExtendedList<Relation>()
    };
    var raid = new Faction(new FormKey(mod.ModKey, 0x851), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_RaidFaction",
        Name = "Warlord Raiders",
        Relations = new ExtendedList<Relation>()
    };
    ally.Relations.Add(Relate(playerFaction, CombatReaction.Ally));
    ally.Relations.Add(Relate(ally.ToLink(), CombatReaction.Ally));
    ally.Relations.Add(Relate(banditFaction, CombatReaction.Enemy));
    ally.Relations.Add(Relate(raid.ToLink(), CombatReaction.Enemy));
    raid.Relations.Add(Relate(playerFaction, CombatReaction.Enemy));
    raid.Relations.Add(Relate(ally.ToLink(), CombatReaction.Enemy));
    raid.Relations.Add(Relate(banditFaction, CombatReaction.Friend));
    mod.Factions.Add(ally);
    mod.Factions.Add(raid);

    mod.Messages.Add(Box(0x855, "DW_FateMessage", "She is beaten. She will not rise unless you decide.", "Servitude", "Alliance", "Slay"));
    mod.Messages.Add(Box(0x856, "DW_RaidFateMessage", "The raider is beaten. Decide their fate.", "Servitude", "Slay"));
    mod.Messages.Add(Box(0x857, "DW_HireMessage", "Pay 500 gold to post two more watchers outside?", "Pay 500 gold", "Not now"));

    // Nord-templated NPCs keep their human face when SetRace swaps the body.
    // Beast races therefore spawn as hybrids, so both lists stay non-beast.
    var races = RaceList(0x852, "DW_Races",
        "NordRace", "ImperialRace", "BretonRace", "RedguardRace", "OrcRace",
        "DarkElfRace", "WoodElfRace", "HighElfRace");
    var nonBeast = RaceList(0x853, "DW_NonBeastRaces",
        "NordRace", "ImperialRace", "BretonRace", "RedguardRace", "OrcRace",
        "DarkElfRace", "WoodElfRace", "HighElfRace");
    mod.FormLists.Add(races);
    mod.FormLists.Add(nonBeast);

    var idles = new FormList(new FormKey(mod.ModKey, 0x854), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_ExecutionIdles",
        Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
    };
    // Fists, one-handed, greatsword, axe or hammer, bow.
    string[][] idlePrefer =
    [
        ["KillMoveH2H", "H2HKill"],
        ["KillMove1HM", "1HMKill", "KillMoveDagger"],
        ["KillMove2HM", "2HMKill"],
        ["KillMove2HW", "2HWKill", "KillMove2HA"],
        ["KillMoveBow", "BowKill", "pa_Bow"]
    ];
    var killMoves = skyrim.IdleAnimations
        .Where(i => i.EditorID != null)
        .ToList();
    foreach (var prefer in idlePrefer)
    {
        var hit = killMoves.FirstOrDefault(i => prefer.Any(p => i.EditorID!.Contains(p, StringComparison.OrdinalIgnoreCase)));
        if (hit == null && prefer[0] == "KillMoveBow")
        {
            hit = killMoves.FirstOrDefault(i => i.EditorID!.Contains("BackStab", StringComparison.OrdinalIgnoreCase));
            Console.WriteLine("No bow killmove. Bows use " + (hit?.EditorID ?? "(none)"));
        }
        if (hit == null)
        {
            var near = killMoves
                .Select(i => i.EditorID!)
                .Where(id => id.Contains("Bow", StringComparison.OrdinalIgnoreCase) || id.Contains("Kill", StringComparison.OrdinalIgnoreCase))
                .Take(40);
            Console.WriteLine("Idle names: " + string.Join(", ", near));
            throw new InvalidOperationException("No execution idle matching " + string.Join("/", prefer));
        }
        idles.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(hit.FormKey));
        Console.WriteLine($"Execution idle {prefer[0]} -> {hit.EditorID}");
    }
    mod.FormLists.Add(idles);
}

Message Box(uint id, string editorId, string text, params string[] buttons)
{
    var message = new Message(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
    {
        EditorID = editorId,
        Description = text,
        Flags = Message.Flag.MessageBox,
        MenuButtons = new ExtendedList<MessageButton>()
    };
    foreach (var button in buttons)
    {
        message.MenuButtons.Add(new MessageButton { Text = button });
    }
    return message;
}

FormList RaceList(uint id, string editorId, params string[] raceIds)
{
    var list = new FormList(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
    {
        EditorID = editorId,
        Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
    };
    foreach (var raceId in raceIds)
    {
        var race = Link<IRaceGetter>(skyrim, raceId);
        list.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(race.FormKey));
    }
    return list;
}

Relation Relate(IFormLinkGetter faction, CombatReaction reaction)
{
    return new Relation
    {
        Target = new FormLink<IFactionGetter>(faction.FormKey),
        Reaction = reaction
    };
}

void PlaceRaidLine()
{
    if (exteriorSamples.Count == 0)
    {
        throw new InvalidOperationException("No exterior posts to anchor the raid.");
    }
    float cx = exteriorSamples.Average(s => s.Pos.X);
    float cy = exteriorSamples.Average(s => s.Pos.Y);
    var far = exteriorSamples.OrderByDescending(s =>
    {
        float sx = s.Pos.X - cx;
        float sy = s.Pos.Y - cy;
        return sx * sx + sy * sy;
    }).First();
    float dx = far.Pos.X - cx;
    float dy = far.Pos.Y - cy;
    float len = MathF.Sqrt(dx * dx + dy * dy);
    if (len < 1f)
    {
        dx = 1f;
        dy = 0f;
        len = 1f;
    }
    dx /= len;
    dy /= len;
    string? cellName = null;
    var pos = far.Pos;
    float push = len + 2800f;
    while (push > 400f)
    {
        float x = cx + dx * push;
        float y = cy + dy * push;
        cellName = ExteriorCellAt(x, y);
        if (cellName != null)
        {
            pos = new P3Float(x, y, far.Pos.Z);
            break;
        }
        push -= 400f;
    }
    cellName ??= far.Cell;
    Console.WriteLine($"Raid anchor {cellName} {pos.X:0},{pos.Y:0},{pos.Z:0}");
    float px = -dy;
    float py = dx;
    var males = new FormList(new FormKey(mod.ModKey, 0x85B), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_RaidMales",
        Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
    };
    var females = new FormList(new FormKey(mod.ModKey, 0x85C), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_RaidFemales",
        Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
    };
    mod.FormLists.Add(males);
    mod.FormLists.Add(females);
    PlaceRaid(0x870, raidBossNpc, cellName, pos);
    PlaceRaid(0x871, raidBossNpcF, cellName, new P3Float(pos.X + px * 140f, pos.Y + py * 140f, pos.Z));
    for (int i = 0; i < 6; i++)
    {
        float along = (i - 2.5f) * 180f;
        var spot = new P3Float(pos.X + px * along + dx * 220f, pos.Y + py * along + dy * 220f, pos.Z);
        bool ranged = i % 2 == 0;
        PlaceRaid((uint)(0x872 + i), ranged ? wallGuard : lounger, cellName, spot, males);
        PlaceRaid((uint)(0x878 + i), ranged ? wallGuardF : loungerF, cellName, new P3Float(spot.X + dx * 90f, spot.Y + dy * 90f, spot.Z), females);
    }
    for (int i = 0; i < 6; i++)
    {
        float along = (i - 2.5f) * 180f;
        var spot = new P3Float(pos.X + px * along + dx * 460f, pos.Y + py * along + dy * 460f, pos.Z);
        bool ranged = i % 2 == 1;
        PlaceRaid((uint)(0x898 + i), ranged ? wallGuard : lounger, cellName, spot, males);
        PlaceRaid((uint)(0x89E + i), ranged ? wallGuardF : loungerF, cellName, new P3Float(spot.X + dx * 90f, spot.Y + dy * 90f, spot.Z), females);
    }
    PlaceRally(cellName, new P3Float(pos.X - dx * 350f, pos.Y - dy * 350f, pos.Z));
}

void PlaceRaid(uint refId, Npc npc, string cellName, P3Float pos, FormList? list = null)
{
    var placed = new PlacedNpc(new FormKey(mod.ModKey, refId), SkyrimRelease.SkyrimSE)
    {
        EditorID = $"DW_Raid_{refId:X}",
        Base = new FormLinkNullable<INpcGetter>(npc.FormKey),
        Placement = new Placement { Position = pos },
        MajorFlags = PlacedNpc.MajorFlag.Persistent | PlacedNpc.MajorFlag.InitiallyDisabled
    };
    if (!garrisonByCell.TryGetValue(cellName, out var refs))
    {
        refs = new List<PlacedNpc>();
        garrisonByCell[cellName] = refs;
    }
    refs.Add(placed);
    list?.Items.Add(placed.ToLink());
}

string? ExteriorCellAt(float x, float y)
{
    int cx = (int)Math.Floor(x / 4096.0);
    int cy = (int)Math.Floor(y / 4096.0);
    var tamriel = skyrim.Worldspaces.First(w => w.EditorID == "Tamriel");
    foreach (var block in tamriel.SubCells)
    {
        foreach (var sub in block.Items)
        {
            foreach (var cell in sub.Items)
            {
                if (cell.Grid == null || string.IsNullOrEmpty(cell.EditorID))
                {
                    continue;
                }
                if (cell.Grid.Point.X == cx && cell.Grid.Point.Y == cy)
                {
                    return cell.EditorID;
                }
            }
        }
    }
    return null;
}
