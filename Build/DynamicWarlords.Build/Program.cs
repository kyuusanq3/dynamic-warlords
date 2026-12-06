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
// Separate from the fort posts. Those archers keep the vanilla missile style,
// which plants them at bow range and backs them off after the first losses.
var raidArcher = MakeGarrison(0x943, "DW_RaidArcher", null, rangedTemplate);
var raidWarrior = MakeGarrison(0x944, "DW_RaidWarrior", null, meleeTemplate);
var raidArcherF = MakeGarrison(0x945, "DW_RaidArcherF", null, femaleRangedTemplate);
var raidWarriorF = MakeGarrison(0x946, "DW_RaidWarriorF", null, femaleMeleeTemplate);
// Editor location is where PlaceActorAtMe first stood them. Moving the banner
// later leaves that spot behind, so they walk back to the fort. Current
// location sandboxes where they are standing once the script has moved them
// onto the banner. A copied package aimed at a quest alias never finished
// loading and the game stayed on the logo.
var homePackage = Link<IPackageGetter>(skyrim, "DefaultSandboxCurrentLocation256");
var sworn = MakeSworn(0x8BF, "DW_Sworn", banditBossTemplate, homePackage);
var swornF = MakeSworn(0x8C0, "DW_SwornF", femaleBossTemplate, homePackage);
Console.WriteLine($"Sworn bases {sworn.EditorID} {swornF.EditorID}");

var garrisonByCell = new Dictionary<FormKey, List<PlacedNpc>>();
var extraPlaced = new List<(FormKey Cell, PlacedObject Placed)>();
var exteriorSamples = new List<(ICellGetter Cell, P3Float Pos)>();
var raidHeights = new Dictionary<FormKey, float[,]>();
Dictionary<(int X, int Y), ICellGetter>? exteriorByGrid = null;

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

WriteContractRecords();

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

// Started when a raid rises. Kept out of the SEQ file, same as the hunt.
// Aliases 1-8 are the sworn warlords who answer Call to Arms.
var raidAliases = new ExtendedList<QuestAlias>
{
    new QuestAlias
    {
        ID = 0,
        Name = "Raider",
        Type = QuestAlias.TypeEnum.Reference,
        Flags = QuestAlias.Flag.Optional | QuestAlias.Flag.AllowDisabled | QuestAlias.Flag.AllowDead | QuestAlias.Flag.AllowDestroyed | QuestAlias.Flag.QuestObject
    }
};
var raidMuster = new ExtendedList<QuestObjectiveTarget>();
for (int aliasId = 1; aliasId <= 8; aliasId++)
{
    raidAliases.Add(new QuestAlias
    {
        ID = (uint)aliasId,
        Name = "Muster" + aliasId,
        Type = QuestAlias.TypeEnum.Reference,
        Flags = QuestAlias.Flag.Optional | QuestAlias.Flag.AllowDisabled | QuestAlias.Flag.AllowDead | QuestAlias.Flag.AllowDestroyed | QuestAlias.Flag.QuestObject
    });
    raidMuster.Add(new QuestObjectiveTarget { AliasID = aliasId });
}
var raidQuest = new Quest(new FormKey(mod.ModKey, 0x823), SkyrimRelease.SkyrimSE)
{
    EditorID = "DW_Raid",
    Name = "Warlord Raid",
    Priority = 46,
    Aliases = raidAliases,
    Objectives = new ExtendedList<QuestObjective>
    {
        new QuestObjective
        {
            Index = 10,
            DisplayText = "Defeat <Alias=Raider>",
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
            Targets = raidMuster
        }
    }
};
raidQuest.VirtualMachineAdapter = new QuestAdapter
{
    Version = 5,
    ObjectFormat = 2,
    Scripts = new ExtendedList<ScriptEntry>
    {
        new()
        {
            Name = "DW_Raid",
            Properties = new ExtendedList<ScriptProperty>
            {
                ObjectProp("Controller", controller.ToLink()),
                new ScriptObjectProperty
                {
                    Name = "RaiderAlias",
                    Flags = ScriptProperty.Flag.Edited,
                    Alias = 0,
                    Object = new FormLinkNullable<ISkyrimMajorRecordGetter>(raidQuest.FormKey)
                }
            }
        }
    }
};
mod.Quests.Add(raidQuest);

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
var writtenRaid = written.Quests.First(q => q.EditorID == "DW_Raid");
Console.WriteLine($"Hunt {writtenHunt.EditorID} {writtenHunt.FormKey} aliases {writtenHunt.Aliases.Count} objectives {writtenHunt.Objectives?.Count} text '{writtenHunt.Objectives?.FirstOrDefault()?.DisplayText}'");
Console.WriteLine($"Raid {writtenRaid.EditorID} {writtenRaid.FormKey} aliases {writtenRaid.Aliases.Count} objectives {writtenRaid.Objectives?.Count} text '{writtenRaid.Objectives?.FirstOrDefault()?.DisplayText}'");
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
    var (cell, marker) = FindMarker(markerId);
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
    // A grid means an exterior cell. Interior posts stay out of the raid anchor.
    if (dx == 0f && dy == 0f && cell.Grid != null)
    {
        exteriorSamples.Add((cell, placement.Position));
    }
    if (!garrisonByCell.TryGetValue(cell.FormKey, out var list))
    {
        list = new List<PlacedNpc>();
        garrisonByCell[cell.FormKey] = list;
    }
    list.Add(placed);
    return placed;
}

(ICellGetter Cell, IPlacedGetter Marker) FindMarker(uint markerId)
{
    var key = new FormKey(skyrim.ModKey, markerId);
    foreach (var cell in skyrim.EnumerateMajorRecords<ICellGetter>())
    {
        foreach (var placed in cell.Persistent.Concat(cell.Temporary))
        {
            if (placed.FormKey == key)
            {
                return (cell, placed);
            }
        }
    }
    throw new InvalidOperationException($"Skyrim.esm has no placed ref {markerId:X8}.");
}

void WriteGarrisonCells()
{
    var tamriel = skyrim.Worldspaces.First(w => w.EditorID == "Tamriel");
    Worldspace? exteriorWorld = null;
    var labels = new List<string>();
    foreach (var (cellKey, guards) in garrisonByCell)
    {
        var source = skyrim.EnumerateMajorRecords<ICellGetter>().First(c => c.FormKey == cellKey);
        var cell = SparseCell(source);
        foreach (var guard in guards)
        {
            cell.Persistent.Add(guard);
        }
        foreach (var extra in extraPlaced)
        {
            if (extra.Cell == cellKey)
            {
                cell.Persistent.Add(extra.Placed);
            }
        }
        // Wilderness cells have no editor id. A grid is what makes a cell exterior.
        if (source.Grid != null)
        {
            exteriorWorld ??= CopyWorldHeader(tamriel);
            AddExteriorCell(tamriel, exteriorWorld, source, cell);
        }
        else
        {
            AddInteriorCell(source, cell);
        }
        labels.Add($"{CellLabel(source)}:{guards.Count}");
    }
    if (exteriorWorld != null)
    {
        mod.Worldspaces.Add(exteriorWorld);
    }
    Console.WriteLine("Garrison posts: " + string.Join(", ", labels));
}

string CellLabel(ICellGetter cell)
{
    if (!string.IsNullOrEmpty(cell.EditorID))
    {
        return cell.EditorID;
    }
    if (cell.Grid != null)
    {
        return $"wilderness {cell.Grid.Point.X},{cell.Grid.Point.Y}";
    }
    return cell.FormKey.ToString();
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

void PlaceRally(ICellGetter cell, P3Float pos)
{
    var marker = Link<IStaticGetter>(skyrim, "XMarkerHeading");
    var placed = new PlacedObject(new FormKey(mod.ModKey, 0x8BE), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_RallyMarker",
        Base = new FormLinkNullable<IPlaceableObjectGetter>(marker.FormKey),
        Placement = new Placement { Position = pos },
        MajorRecordFlagsRaw = 0x00000400
    };
    if (!garrisonByCell.ContainsKey(cell.FormKey))
    {
        garrisonByCell[cell.FormKey] = new List<PlacedNpc>();
    }
    extraPlaced.Add((cell.FormKey, placed));
    Console.WriteLine($"Rally {CellLabel(cell)} {pos.X:0},{pos.Y:0},{pos.Z:0}");
}

PlacedObject PlaceRaidTarget(ICellGetter cell, P3Float pos)
{
    var marker = Link<IStaticGetter>(skyrim, "XMarkerHeading");
    var placed = new PlacedObject(new FormKey(mod.ModKey, 0x940), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_RaidTargetMarker",
        Base = new FormLinkNullable<IPlaceableObjectGetter>(marker.FormKey),
        Placement = new Placement { Position = pos },
        MajorRecordFlagsRaw = 0x00000400
    };
    if (!garrisonByCell.ContainsKey(cell.FormKey))
    {
        garrisonByCell[cell.FormKey] = new List<PlacedNpc>();
    }
    extraPlaced.Add((cell.FormKey, placed));
    Console.WriteLine($"Raid target {CellLabel(cell)} {pos.X:0},{pos.Y:0},{pos.Z:0}");
    return placed;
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
    muster.Relations.Add(Relate(ally.ToLink(), CombatReaction.Ally));
    muster.Relations.Add(Relate(raid.ToLink(), CombatReaction.Enemy));
    raid.Relations.Add(Relate(muster.ToLink(), CombatReaction.Enemy));
    ally.Relations.Add(Relate(muster.ToLink(), CombatReaction.Ally));
    mod.Factions.Add(muster);

    var swornFaction = new Faction(new FormKey(mod.ModKey, 0x8C1), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_SwornFaction",
        Name = "Sworn Warlords",
        Relations = new ExtendedList<Relation>()
    };
    swornFaction.Relations.Add(Relate(playerFaction, CombatReaction.Ally));
    swornFaction.Relations.Add(Relate(ally.ToLink(), CombatReaction.Ally));
    swornFaction.Relations.Add(Relate(muster.ToLink(), CombatReaction.Friend));
    ally.Relations.Add(Relate(swornFaction.ToLink(), CombatReaction.Ally));
    muster.Relations.Add(Relate(swornFaction.ToLink(), CombatReaction.Friend));
    mod.Factions.Add(swornFaction);

    // Muster and sworn are created here, after the guard faction.
    var guards = mod.Factions.First(f => f.EditorID == "DW_GuardFaction");
    guards.Relations.Add(Relate(muster.ToLink(), CombatReaction.Ally));
    guards.Relations.Add(Relate(swornFaction.ToLink(), CombatReaction.Ally));
    muster.Relations.Add(Relate(guards.ToLink(), CombatReaction.Ally));
    swornFaction.Relations.Add(Relate(guards.ToLink(), CombatReaction.Ally));
    Console.WriteLine($"Guard faction allied to muster and sworn");

    // Highest package on the sworn bases. It only runs while they are in the
    // muster faction, so a call follows the player through the fort door.
    // The banner-alias sandbox underneath holds them on the planted banner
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

void WriteContractRecords()
{
    // Form ids 0x900-0x91E. The chest is a new ref in FortGreymoor01, not its
    // own interior: a light plugin cell never loaded as a merchant container,
    // so barter sold the warlord's own gear.

    void Retarget(ISkyrimMajorRecord record, uint id)
    {
        var setter = record.GetType().GetProperty("FormKey")?.GetSetMethod(true)
            ?? throw new InvalidOperationException($"{record.GetType().Name} form key is not writable.");
        setter.Invoke(record, new object[] { new FormKey(mod.ModKey, id) });
    }

    MagicEffect ContractEffect(uint id, string editorId, int kind)
    {
        var effect = ScriptEffect(id, editorId, "Contract", "DW_ContractEffect", false);
        effect.VirtualMachineAdapter!.Scripts[0].Properties.Add(new ScriptIntProperty
        {
            Name = "Kind",
            Flags = ScriptProperty.Flag.Edited,
            Data = kind
        });
        return effect;
    }

    var archerEffect = ContractEffect(0x900, "DW_ContractArcherEffect", 0);
    var warriorEffect = ContractEffect(0x901, "DW_ContractWarriorEffect", 1);
    var mageEffect = ContractEffect(0x902, "DW_ContractMageEffect", 2);
    mod.MagicEffects.Add(archerEffect);
    mod.MagicEffects.Add(warriorEffect);
    mod.MagicEffects.Add(mageEffect);

    var note = skyrim.Books.FirstOrDefault(b => b.EditorID == "DA14SamNote" && b.Model != null)
        ?? throw new InvalidOperationException("Skyrim.esm has no DA14SamNote mesh.");
    var noteMesh = note.Model!.File.DataRelativePath.Path
        ?? throw new InvalidOperationException("DA14SamNote has no model path.");
    Console.WriteLine($"Contract mesh {note.EditorID} {noteMesh}");
    var eitherHand = Link<IEquipTypeGetter>(skyrim, "EitherHand");
    var foodKeyword = skyrim.Keywords.FirstOrDefault(k => k.EditorID == "VendorItemFood");

    Ingestible MakeContract(uint id, string editorId, string name, MagicEffect effect)
    {
        var item = new Ingestible(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId,
            Name = name,
            Weight = 0.1f,
            Value = 50,
            Flags = Ingestible.Flag.NoAutoCalc | Ingestible.Flag.FoodItem,
            Model = new Model { File = noteMesh },
            EquipmentType = new FormLinkNullable<IEquipTypeGetter>(eitherHand.FormKey),
            Effects = new ExtendedList<Effect>
            {
                new()
                {
                    BaseEffect = new FormLinkNullable<IMagicEffectGetter>(effect.FormKey),
                    Data = new EffectData
                    {
                        Magnitude = 0,
                        Area = 0,
                        Duration = 1
                    }
                }
            }
        };
        if (foodKeyword != null)
        {
            item.Keywords = new ExtendedList<IFormLinkGetter<IKeywordGetter>> { foodKeyword.ToLink() };
        }
        if (note.Icons != null)
        {
            item.Icons = note.Icons.DeepCopy();
        }
        mod.Ingestibles.Add(item);
        return item;
    }

    var archerContract = MakeContract(0x903, "DW_ArcherContract", "Archer Contract", archerEffect);
    var warriorContract = MakeContract(0x904, "DW_WarriorContract", "Warrior Contract", warriorEffect);
    var mageContract = MakeContract(0x905, "DW_MageContract", "Mage Contract", mageEffect);

    Armor CopyArmor(IArmorGetter source, uint id, string editorId, string name)
    {
        var armor = source.DeepCopy();
        Retarget(armor, id);
        armor.EditorID = editorId;
        armor.Name = name;
        armor.Description = "";
        armor.ObjectEffect = new FormLinkNullable<IObjectEffectGetter>();
        armor.EnchantmentAmount = null;
        armor.TemplateArmor = new FormLinkNullable<IArmorGetter>();
        armor.VirtualMachineAdapter = null;
        mod.Armors.Add(armor);
        return armor;
    }

    IArmorGetter VanillaArmor(string editorId)
    {
        return skyrim.Armors.FirstOrDefault(a => a.EditorID == editorId)
            ?? throw new InvalidOperationException($"Skyrim.esm has no armor {editorId}.");
    }

    IArmorGetter VanillaArmorId(uint id)
    {
        var key = new FormKey(skyrim.ModKey, id);
        return skyrim.Armors.FirstOrDefault(a => a.FormKey == key)
            ?? throw new InvalidOperationException($"Skyrim.esm has no armor {id:X8}.");
    }

    var rogueBody = CopyArmor(VanillaArmor("ArmorLinweCuirass"), 0x906, "DW_RogueArmor", "Rogue Armor");
    var rogueBoots = CopyArmor(VanillaArmor("ArmorLinweBoots"), 0x907, "DW_RogueBoots", "Rogue Boots");
    var rogueGloves = CopyArmor(VanillaArmor("ArmorLinweGauntlets"), 0x908, "DW_RogueGloves", "Rogue Gloves");
    var rogueHood = CopyArmor(VanillaArmor("ArmorLinweHelmet"), 0x909, "DW_RogueHood", "Rogue Hood");
    Console.WriteLine($"Rogue armor {rogueBody.EditorID} stripped enchant {rogueBody.ObjectEffect.IsNull}");

    var nordBody = VanillaArmorId(0x00018388);
    var nordBoots = VanillaArmorId(0x00056A9D);
    var nordGloves = VanillaArmorId(0x00056B17);
    var nordHelm = VanillaArmorId(0x00056A9E);
    Console.WriteLine($"Ancient Nord {nordBody.EditorID} {nordBoots.EditorID} {nordGloves.EditorID} {nordHelm.EditorID}");
    var robe = VanillaArmor("TemplateClothesRobesMageAdept");
    var mageBoots = VanillaArmor("ClothesBoots01");
    if (!robe.ObjectEffect.IsNull)
    {
        throw new InvalidOperationException($"{robe.EditorID} is enchanted. The mage outfit needs a plain robe.");
    }

    Outfit MakeOutfit(uint id, string editorId, params IFormLinkGetter[] pieces)
    {
        var outfit = new Outfit(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId,
            Items = new ExtendedList<IFormLinkGetter<IOutfitTargetGetter>>()
        };
        foreach (var piece in pieces)
        {
            outfit.Items.Add(new FormLink<IOutfitTargetGetter>(piece.FormKey));
        }
        mod.Outfits.Add(outfit);
        return outfit;
    }

    var archerOutfit = MakeOutfit(0x90A, "DW_ArcherOutfit", rogueBody.ToLink(), rogueBoots.ToLink(), rogueGloves.ToLink(), rogueHood.ToLink());
    var warriorOutfit = MakeOutfit(0x90B, "DW_WarriorOutfit", nordBody.ToLink(), nordBoots.ToLink(), nordGloves.ToLink(), nordHelm.ToLink());
    var mageOutfit = MakeOutfit(0x90C, "DW_MageOutfit", robe.ToLink(), mageBoots.ToLink());

    var sandboxSrc = skyrim.Packages.First(p => p.EditorID == "DefaultSandboxLinkCustom02512");
    var sandbox = sandboxSrc.DeepCopy();
    Retarget(sandbox, 0x910);
    sandbox.EditorID = "DW_PostSandbox";
    sandbox.Conditions.Clear();
    sandbox.OwnerQuest.Clear();
    if (sandbox.Data == null || !sandbox.Data.TryGetValue(0, out var sandboxData) || sandboxData is not PackageDataLocation sandboxLocation)
    {
        throw new InvalidOperationException("Sandbox package has no location input.");
    }
    sandboxLocation.Location.Radius = 600;
    mod.Packages.Add(sandbox);
    Console.WriteLine($"Post sandbox {sandbox.EditorID} radius {sandboxLocation.Location.Radius} target {sandboxLocation.Location.Target.GetType().Name}");

    var guardFaction = MakeGuardFaction();
    var watch = sandbox.DeepCopy();
    Retarget(watch, 0x924);
    watch.EditorID = "DW_WatchSandbox";
    watch.Conditions.Clear();
    watch.OwnerQuest.Clear();
    if (watch.Data == null || !watch.Data.TryGetValue(0, out var watchData) || watchData is not PackageDataLocation watchLocation)
    {
        throw new InvalidOperationException("Watch sandbox has no location input.");
    }
    watchLocation.Location.Radius = 256;
    var rankCheck = new GetFactionRankConditionData();
    rankCheck.Faction = new FormLinkOrIndex<IFactionGetter>(rankCheck, guardFaction.FormKey);
    watch.Conditions.Add(new ConditionFloat
    {
        CompareOperator = CompareOperator.GreaterThanOrEqualTo,
        ComparisonValue = 1,
        Data = rankCheck
    });
    mod.Packages.Add(watch);
    Console.WriteLine($"Watch sandbox {watch.EditorID} radius {watchLocation.Location.Radius}");

    var sword = Link<IWeaponGetter>(skyrim, "DraugrSword");
    var shield = Link<IArmorGetter>(skyrim, "ArmorSteelShield");
    var bow = Link<IWeaponGetter>(skyrim, "HuntingBow");
    var arrows = Link<IAmmunitionGetter>(skyrim, "SteelArrow");
    var dagger = Link<IWeaponGetter>(skyrim, "SteelDagger");

    ContainerEntry Gear(IFormLinkGetter item, int count)
    {
        return new ContainerEntry
        {
            Item = new ContainerItem
            {
                Item = new FormLink<IItemGetter>(item.FormKey),
                Count = count
            }
        };
    }

    // Walk past template flags. A leveled actor at the end of the chain is an error:
    // those records have no race or stats of their own to copy.
    INpcGetter FieldOwner(INpcGetter start, NpcConfiguration.TemplateFlag flag)
    {
        var current = start;
        for (int guard = 0; guard < 12; guard++)
        {
            var flags = current.Configuration?.TemplateFlags ?? 0;
            if ((flags & flag) == 0)
            {
                return current;
            }
            if (current.Template.IsNull)
            {
                throw new InvalidOperationException($"{current.EditorID} templates {flag} but has no template.");
            }
            var key = current.Template.FormKey;
            var next = skyrim.Npcs.FirstOrDefault(n => n.FormKey == key);
            if (next == null)
            {
                var leveled = skyrim.LeveledNpcs.FirstOrDefault(n => n.FormKey == key);
                if (leveled != null)
                {
                    throw new InvalidOperationException($"{start.EditorID} template chain ends at leveled actor {leveled.EditorID}.");
                }
                throw new InvalidOperationException($"{current.EditorID} template {key} is not an NPC.");
            }
            current = next;
        }
        throw new InvalidOperationException($"{start.EditorID} template chain is too long.");
    }

    // One vanilla face per race, sex, and weapon variant. Traits on the hired
    // base copy race, sex, skin, and that face together, so they cannot drift.
    LeveledNpc GuardLooks()
    {
        var races = new Dictionary<uint, string>
        {
            [0x13746] = "Nord",
            [0x13744] = "Imperial",
            [0x13741] = "Breton",
            [0x13748] = "Redguard"
        };
        var obisNpcs = new HashSet<FormKey>();
        var obisPath = @"C:\Games\Modding\MO2 OSTIM v2\mods\GAMEPLAY - OBIS SE - Organized Bandits In Skyrim Special Edition\OBIS SE.esp";
        if (File.Exists(obisPath))
        {
            using var obis = SkyrimMod.CreateFromBinaryOverlay(obisPath, SkyrimRelease.SkyrimSE);
            foreach (var npc in obis.Npcs)
            {
                obisNpcs.Add(npc.FormKey);
            }
            Console.WriteLine($"OBIS loaded, {obisNpcs.Count} npc overrides");
        }
        var grouped = new Dictionary<(uint Race, bool Woman, string Variant), List<(INpcGetter Npc, int Score)>>();
        foreach (var npc in skyrim.Npcs)
        {
            var editorId = npc.EditorID;
            if (string.IsNullOrEmpty(editorId)
                || !editorId.StartsWith("EncBandit", StringComparison.Ordinal)
                || editorId.Contains("Template", StringComparison.Ordinal))
            {
                continue;
            }
            string? variant = null;
            if (editorId.Contains("Missile", StringComparison.Ordinal))
            {
                variant = "missile";
            }
            else if (editorId.Contains("Melee1H", StringComparison.Ordinal))
            {
                variant = "melee";
            }
            else if (editorId.Contains("Magic", StringComparison.Ordinal))
            {
                // Breton bandits only exist as mages.
                variant = "magic";
            }
            if (variant == null)
            {
                continue;
            }
            INpcGetter traits;
            try
            {
                traits = FieldOwner(npc, NpcConfiguration.TemplateFlag.Traits);
            }
            catch (InvalidOperationException)
            {
                continue;
            }
            if (traits.Race.IsNull || traits.HeadParts == null || traits.HeadParts.Count == 0)
            {
                continue;
            }
            var raceId = traits.Race.FormKey.ID;
            if (!races.ContainsKey(raceId))
            {
                continue;
            }
            bool woman = traits.Configuration?.Flags.HasFlag(NpcConfiguration.Flag.Female) ?? false;
            int score = traits.HeadParts.Count;
            if (!(npc.Configuration?.TemplateFlags.HasFlag(NpcConfiguration.TemplateFlag.Traits) ?? false))
            {
                score += 1000;
            }
            if (editorId.Contains("06", StringComparison.Ordinal))
            {
                score += 100;
            }
            if (obisNpcs.Contains(npc.FormKey))
            {
                // An override wins at runtime and can swap the face. Prefer a record it leaves alone.
                score -= 5000;
            }
            var key = (raceId, woman, variant);
            if (!grouped.TryGetValue(key, out var bucket))
            {
                bucket = new List<(INpcGetter, int)>();
                grouped[key] = bucket;
            }
            bucket.Add((npc, score));
        }
        IEnumerable<INpcGetter> Ranked(uint raceId, bool woman, string variant)
        {
            if (!grouped.TryGetValue((raceId, woman, variant), out var bucket))
            {
                return Array.Empty<INpcGetter>();
            }
            return bucket
                .OrderByDescending(entry => entry.Score)
                .ThenBy(entry => entry.Npc.EditorID, StringComparer.Ordinal)
                .Select(entry => entry.Npc);
        }
        var picks = new List<INpcGetter>();
        foreach (var race in races)
        {
            foreach (var woman in new[] { false, true })
            {
                var chosen = new List<INpcGetter>();
                foreach (var variant in new[] { "melee", "missile" })
                {
                    var top = Ranked(race.Key, woman, variant).FirstOrDefault();
                    if (top != null)
                    {
                        chosen.Add(top);
                    }
                }
                if (chosen.Count < 2)
                {
                    foreach (var magic in Ranked(race.Key, woman, "magic"))
                    {
                        if (chosen.Count >= 2)
                        {
                            break;
                        }
                        chosen.Add(magic);
                    }
                }
                if (chosen.Count == 0)
                {
                    var sex = woman ? "female" : "male";
                    throw new InvalidOperationException($"DW_GuardLooks has no {sex} {race.Value}.");
                }
                picks.AddRange(chosen);
            }
        }
        var list = new LeveledNpc(new FormKey(mod.ModKey, 0x929), SkyrimRelease.SkyrimSE)
        {
            EditorID = "DW_GuardLooks",
            Flags = LeveledNpc.Flag.CalculateFromAllLevelsLessThanOrEqualPlayer,
            Entries = new ExtendedList<LeveledNpcEntry>()
        };
        foreach (var pick in picks.OrderBy(npc => npc.EditorID, StringComparer.Ordinal))
        {
            list.Entries.Add(new LeveledNpcEntry
            {
                Data = new LeveledNpcEntryData
                {
                    Level = 1,
                    Count = 1,
                    Reference = new FormLink<INpcSpawnGetter>(pick.FormKey)
                }
            });
            Console.WriteLine($"Guard look {pick.EditorID}");
        }
        mod.LeveledNpcs.Add(list);
        return list;
    }

    Npc MakeHired(uint id, string editorId, string name, INpcGetter source, Outfit outfit, bool woman, bool highWatch, LeveledNpc looks, params ContainerEntry[] gear)
    {
        var traits = FieldOwner(source, NpcConfiguration.TemplateFlag.Traits);
        var stats = FieldOwner(source, NpcConfiguration.TemplateFlag.Stats);
        var spells = FieldOwner(source, NpcConfiguration.TemplateFlag.SpellList);
        var ai = FieldOwner(source, NpcConfiguration.TemplateFlag.AIData);
        var attacks = FieldOwner(source, NpcConfiguration.TemplateFlag.AttackData);
        var keywords = FieldOwner(source, NpcConfiguration.TemplateFlag.Keywords);
        if (traits.Race.IsNull)
        {
            throw new InvalidOperationException($"{source.EditorID} has no race.");
        }
        var classKey = stats.Class.IsNull ? traits.Class : stats.Class;
        if (classKey.IsNull || stats.PlayerSkills == null || stats.Configuration?.Level == null)
        {
            throw new InvalidOperationException($"{source.EditorID} has no class, skills, or level.");
        }
        var config = GarrisonConfig();
        // Traits alone. Race, sex, skin, voice, and the face come from DW_GuardLooks.
        config.TemplateFlags = NpcConfiguration.TemplateFlag.Traits;
        config.Flags = NpcConfiguration.Flag.AutoCalcStats
            | NpcConfiguration.Flag.LoopedScript
            | NpcConfiguration.Flag.LoopedAudio
            | NpcConfiguration.Flag.Respawn;
        config.Level = stats.Configuration.Level.DeepCopy();
        config.HealthOffset = stats.Configuration.HealthOffset;
        config.MagickaOffset = stats.Configuration.MagickaOffset;
        config.StaminaOffset = stats.Configuration.StaminaOffset;
        config.SpeedMultiplier = stats.Configuration.SpeedMultiplier;
        config.CalcMinLevel = stats.Configuration.CalcMinLevel;
        config.CalcMaxLevel = stats.Configuration.CalcMaxLevel;
        config.DispositionBase = stats.Configuration.DispositionBase;
        config.BleedoutOverride = stats.Configuration.BleedoutOverride;
        var packages = new ExtendedList<IFormLinkGetter<IPackageGetter>>();
        if (highWatch)
        {
            packages.Add(watch.ToLink());
        }
        packages.Add(sandbox.ToLink());
        var npc = new Npc(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId,
            Name = name,
            Configuration = config,
            Class = new FormLink<IClassGetter>(classKey.FormKey),
            Template = new FormLinkNullable<INpcSpawnGetter>(looks.FormKey),
            DefaultOutfit = new FormLinkNullable<IOutfitGetter>(outfit.FormKey),
            SoundLevel = traits.SoundLevel,
            PlayerSkills = stats.PlayerSkills.DeepCopy(),
            Factions = new ExtendedList<RankPlacement>
            {
                new()
                {
                    Faction = new FormLink<IFactionGetter>(guardFaction.FormKey),
                    Rank = 0
                }
            },
            AIData = new AIData
            {
                Aggression = Aggression.Aggressive,
                Confidence = Confidence.Brave,
                EnergyLevel = 50,
                Responsibility = Responsibility.ViolenceAgainstEnemies,
                Assistance = Assistance.HelpsAllies,
                AggroRadiusBehavior = true,
                Warn = 2000,
                WarnOrAttack = 1500,
                Attack = 1000
            },
            Packages = packages,
            Items = new ExtendedList<ContainerEntry>(gear),
            VirtualMachineAdapter = new VirtualMachineAdapter
            {
                Version = 5,
                ObjectFormat = 2,
                Scripts = new ExtendedList<ScriptEntry>
                {
                    new()
                    {
                        Name = "DW_GuardActor",
                        Properties = new ExtendedList<ScriptProperty>
                        {
                            ObjectProp("Controller", controller.ToLink())
                        }
                    }
                }
            }
        };
        if (!ai.CombatStyle.IsNull)
        {
            npc.CombatStyle = new FormLinkNullable<ICombatStyleGetter>(ai.CombatStyle.FormKey);
        }
        if (!attacks.AttackRace.IsNull)
        {
            npc.AttackRace = new FormLinkNullable<IRaceGetter>(attacks.AttackRace.FormKey);
        }
        if (spells.ActorEffect != null && spells.ActorEffect.Count > 0)
        {
            npc.ActorEffect = new ExtendedList<IFormLinkGetter<ISpellRecordGetter>>();
            foreach (var spell in spells.ActorEffect)
            {
                npc.ActorEffect.Add(new FormLink<ISpellRecordGetter>(spell.FormKey));
            }
        }
        if (spells.Perks != null && spells.Perks.Count > 0)
        {
            npc.Perks = new ExtendedList<PerkPlacement>();
            foreach (var perk in spells.Perks)
            {
                npc.Perks.Add(perk.DeepCopy());
            }
        }
        if (keywords.Keywords != null && keywords.Keywords.Count > 0)
        {
            npc.Keywords = new ExtendedList<IFormLinkGetter<IKeywordGetter>>();
            foreach (var keyword in keywords.Keywords)
            {
                npc.Keywords.Add(new FormLink<IKeywordGetter>(keyword.FormKey));
            }
        }
        if (npc.Template.FormKey != looks.FormKey || npc.Configuration.TemplateFlags != NpcConfiguration.TemplateFlag.Traits)
        {
            throw new InvalidOperationException($"{editorId} traits template is wrong.");
        }
        mod.Npcs.Add(npc);
        Console.WriteLine($"Hired {npc.EditorID} from {source.EditorID} outfit {outfit.EditorID} female slot {woman} traits {looks.EditorID} spells {npc.ActorEffect?.Count ?? 0} perks {npc.Perks?.Count ?? 0}");
        return npc;
    }

    var meleeMan = skyrim.Npcs.First(n => n.EditorID == "EncBandit06Melee1HNordM");
    var meleeWoman = skyrim.Npcs.First(n => n.EditorID == "EncBandit06Melee1HNordF");
    var missileMan = skyrim.Npcs.First(n => n.EditorID == "EncBandit06MissileNordM");
    var missileWoman = skyrim.Npcs.First(n => n.EditorID == "EncBandit06MissileNordF");
    var warlock = skyrim.Npcs.First(n => n.EditorID == "EncWarlock06TemplateFire");
    var looks = GuardLooks();
    var hiredArcher = MakeHired(0x90D, "DW_HiredArcher", "Hired Archer", missileMan, archerOutfit, false, true, looks,
        Gear(bow, 1), Gear(arrows, 40));
    var hiredWarrior = MakeHired(0x90E, "DW_HiredWarrior", "Hired Warrior", meleeMan, warriorOutfit, false, false, looks,
        Gear(sword, 1), Gear(shield, 1));
    var hiredMage = MakeHired(0x90F, "DW_HiredMage", "Hired Mage", warlock, mageOutfit, false, true, looks, Gear(dagger, 1));
    MakeHired(0x921, "DW_HiredWarriorF", "Hired Warrior", meleeWoman, warriorOutfit, true, false, looks,
        Gear(sword, 1), Gear(shield, 1));
    MakeHired(0x922, "DW_HiredArcherF", "Hired Archer", missileWoman, archerOutfit, true, true, looks,
        Gear(bow, 1), Gear(arrows, 40));
    MakeHired(0x923, "DW_HiredMageF", "Hired Mage", warlock, mageOutfit, true, true, looks, Gear(dagger, 1));

    (string Path, ObjectBounds? Bounds) PlaceableMesh(string editorId)
    {
        var stat = skyrim.Statics.FirstOrDefault(s => s.EditorID == editorId && s.Model != null);
        if (stat?.Model != null)
        {
            var path = stat.Model.File.DataRelativePath.Path;
            if (!string.IsNullOrWhiteSpace(path))
            {
                Console.WriteLine($"Post mesh {editorId} {path}");
                return (path, stat.ObjectBounds == null ? null : new ObjectBounds
                {
                    First = stat.ObjectBounds.First,
                    Second = stat.ObjectBounds.Second
                });
            }
        }
        var act = skyrim.Activators.FirstOrDefault(s => s.EditorID == editorId && s.Model != null);
        if (act?.Model != null)
        {
            var path = act.Model.File.DataRelativePath.Path;
            if (!string.IsNullOrWhiteSpace(path))
            {
                Console.WriteLine($"Post mesh {editorId} {path}");
                return (path, act.ObjectBounds == null ? null : new ObjectBounds
                {
                    First = act.ObjectBounds.First,
                    Second = act.ObjectBounds.Second
                });
            }
        }
        throw new InvalidOperationException($"Skyrim.esm has no placeable mesh {editorId}.");
    }

    var linkKeyword = Link<IKeywordGetter>(skyrim, "LinkCustom02");
    Mutagen.Bethesda.Skyrim.Activator MakePost(uint id, string editorId, string name, string meshEditorId, int kind, int cap, int cost, Npc guard, Ingestible contract)
    {
        var mesh = PlaceableMesh(meshEditorId);
        var post = new Mutagen.Bethesda.Skyrim.Activator(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId,
            Name = name,
            Model = new Model { File = mesh.Path },
            ObjectBounds = mesh.Bounds ?? new ObjectBounds(),
            ActivateTextOverride = "Hire",
            VirtualMachineAdapter = new VirtualMachineAdapter
            {
                Version = 5,
                ObjectFormat = 2,
                Scripts = new ExtendedList<ScriptEntry>
                {
                    new()
                    {
                        Name = "DW_HirePost",
                        Properties = new ExtendedList<ScriptProperty>
                        {
                            new ScriptIntProperty { Name = "Kind", Flags = ScriptProperty.Flag.Edited, Data = kind },
                            new ScriptIntProperty { Name = "Cap", Flags = ScriptProperty.Flag.Edited, Data = cap },
                            new ScriptIntProperty { Name = "HireCost", Flags = ScriptProperty.Flag.Edited, Data = cost },
                            ObjectProp("GuardBase", guard.ToLink()),
                            ObjectProp("Contract", contract.ToLink()),
                            ObjectProp("Controller", controller.ToLink()),
                            ObjectProp("LinkKeyword", linkKeyword)
                        }
                    }
                }
            }
        };
        mod.Activators.Add(post);
        return post;
    }

    MakePost(0x911, "DW_ArcherPost", "Archer Post", "ArcheryTargetTripod", 0, 3, 150, hiredArcher, archerContract);
    MakePost(0x912, "DW_WarriorPost", "Warrior Post", "PracticeDummy01", 1, 5, 100, hiredWarrior, warriorContract);
    MakePost(0x913, "DW_MagePost", "Mage Post", "ShrineofJulianos", 2, 1, 300, hiredMage, mageContract);

    var goods = new FormList(new FormKey(mod.ModKey, 0x914), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_ContractGoods",
        Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>
        {
            new FormLink<ISkyrimMajorRecordGetter>(archerContract.FormKey),
            new FormLink<ISkyrimMajorRecordGetter>(warriorContract.FormKey),
            new FormLink<ISkyrimMajorRecordGetter>(mageContract.FormKey)
        }
    };
    // Barter matches vendor keywords, and these contracts are flagged as food.
    // The item forms alone never appeared in the menu.
    if (foodKeyword != null)
    {
        goods.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(foodKeyword.FormKey));
    }
    mod.FormLists.Add(goods);

    var chestSource = skyrim.Containers.FirstOrDefault(c => c.EditorID != null && c.Model != null && c.EditorID.Contains("MerchantChest", StringComparison.OrdinalIgnoreCase))
        ?? skyrim.Containers.FirstOrDefault(c => c.Model != null && c.EditorID != null && c.EditorID.Contains("Chest", StringComparison.OrdinalIgnoreCase))
        ?? throw new InvalidOperationException("Skyrim.esm has no chest mesh.");
    var chestMesh = chestSource.Model!.File.DataRelativePath.Path
        ?? throw new InvalidOperationException($"{chestSource.EditorID} has no model path.");
    Console.WriteLine($"Contract chest mesh {chestSource.EditorID} {chestMesh}");
    var chest = new Container(new FormKey(mod.ModKey, 0x915), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_ContractChest",
        Name = "Contract Stores",
        Model = new Model { File = chestMesh },
        Items = new ExtendedList<ContainerEntry>
        {
            Gear(archerContract.ToLink(), 5),
            Gear(warriorContract.ToLink(), 5),
            Gear(mageContract.ToLink(), 5)
        }
    };
    mod.Containers.Add(chest);

    Cell? fort = null;
    foreach (var block in mod.Cells)
    {
        foreach (var sub in block.SubBlocks)
        {
            fort = sub.Cells.FirstOrDefault(c => c.EditorID == "FortGreymoor01");
            if (fort != null)
            {
                break;
            }
        }
        if (fort != null)
        {
            break;
        }
    }
    if (fort == null)
    {
        throw new InvalidOperationException("FortGreymoor01 is not overridden; cannot place the contract chest.");
    }
    var hide = new P3Float(0, 0, -2000);
    var anchor = fort.Persistent.FirstOrDefault(p => p.Placement != null);
    if (anchor?.Placement != null)
    {
        var at = anchor.Placement.Position;
        hide = new P3Float(at.X, at.Y, at.Z - 2000f);
    }
    // 0x91E, not 0x917. The old ref was already saved inside the unused cell.
    var chestRef = new PlacedObject(new FormKey(mod.ModKey, 0x91E), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_ContractChestRef",
        Base = new FormLinkNullable<IPlaceableObjectGetter>(chest.FormKey),
        Placement = new Placement { Position = hide },
        MajorRecordFlagsRaw = 0x00000400
    };
    fort.Persistent.Add(chestRef);
    Console.WriteLine($"Contract chest in {fort.EditorID} at {hide.X:0},{hide.Y:0},{hide.Z:0}");

    var vendor = new Faction(new FormKey(mod.ModKey, 0x918), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_ContractVendorFaction",
        Name = "Contract Vendor",
        Flags = Faction.FactionFlag.Vendor,
        Relations = new ExtendedList<Relation>(),
        VendorBuySellList = new FormLinkNullable<IFormListGetter>(goods.FormKey),
        // No merchant chest. The chest ref never reached the barter menu, so the
        // list filtered her gear down to an empty shop. She carries the contracts
        // herself, and the list hides everything else she owns.
        VendorLocation = new LocationTargetRadius
        {
            Radius = 0,
            Target = new LocationFallback
            {
                Type = LocationTargetRadius.LocationType.NearSelf,
                Data = 0
            }
        },
        VendorValues = new VendorValues
        {
            StartHour = 0,
            EndHour = 24,
            // Caravan factions use 0 so the merchant can sell from any cell.
            Radius = 0,
            NotSellBuy = false,
            OnlyBuysStolenItems = false
        }
    };
    mod.Factions.Add(vendor);

    mod.Messages.Add(Box(0x919, "DW_HirePostMessage", "Hired %.0f of %.0f. Another costs %.0f gold.", "Hire", "Dismiss all", "Pack up", "Leave"));

    var postAliases = new ExtendedList<QuestAlias>();
    var postTargets = new ExtendedList<QuestObjectiveTarget>();
    for (int aliasId = 0; aliasId < 12; aliasId++)
    {
        postAliases.Add(new QuestAlias
        {
            ID = (uint)aliasId,
            Name = "Post" + aliasId,
            Type = QuestAlias.TypeEnum.Reference,
            Flags = QuestAlias.Flag.Optional | QuestAlias.Flag.AllowDisabled | QuestAlias.Flag.QuestObject
        });
        postTargets.Add(new QuestObjectiveTarget { AliasID = aliasId });
    }
    var posts = new Quest(new FormKey(mod.ModKey, 0x91A), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_Posts",
        Name = "Hiring Posts",
        Priority = 30,
        Aliases = postAliases,
        Objectives = new ExtendedList<QuestObjective>
        {
            new QuestObjective
            {
                Index = 10,
                DisplayText = "Hiring post",
                Targets = postTargets
            }
        }
    };
    posts.VirtualMachineAdapter = new QuestAdapter
    {
        Version = 5,
        ObjectFormat = 2,
        Scripts = new ExtendedList<ScriptEntry>
        {
            new()
            {
                Name = "DW_Posts",
                Properties = new ExtendedList<ScriptProperty>
                {
                    ObjectProp("Controller", controller.ToLink())
                }
            }
        }
    };
    mod.Quests.Add(posts);
    Console.WriteLine($"Contract shop {vendor.FormKey} posts {posts.FormKey}");
    PlaceGuardAnchors();
}

Faction MakeGuardFaction()
{
    var playerFaction = Link<IFactionGetter>(skyrim, "PlayerFaction");
    var currentFollowers = Link<IFactionGetter>(skyrim, "CurrentFollowerFaction");
    var potentialFollowers = Link<IFactionGetter>(skyrim, "PotentialFollowerFaction");
    var ally = mod.Factions.First(f => f.EditorID == "DW_AllyFaction");
    var raid = mod.Factions.First(f => f.EditorID == "DW_RaidFaction");
    var guards = new Faction(new FormKey(mod.ModKey, 0x920), SkyrimRelease.SkyrimSE)
    {
        EditorID = "DW_GuardFaction",
        Name = "Fort Guards",
        Relations = new ExtendedList<Relation>()
    };
    // Ally forgives stray hits. Friend does not. Vanilla follower factions are
    // not edited; the guard script covers the follower's side of a clash.
    guards.Relations.Add(Relate(guards.ToLink(), CombatReaction.Ally));
    guards.Relations.Add(Relate(playerFaction, CombatReaction.Ally));
    guards.Relations.Add(Relate(ally.ToLink(), CombatReaction.Ally));
    guards.Relations.Add(Relate(currentFollowers, CombatReaction.Ally));
    guards.Relations.Add(Relate(potentialFollowers, CombatReaction.Ally));
    guards.Relations.Add(Relate(banditFaction, CombatReaction.Enemy));
    guards.Relations.Add(Relate(raid.ToLink(), CombatReaction.Enemy));
    ally.Relations.Add(Relate(guards.ToLink(), CombatReaction.Ally));
    ally.Relations.Add(Relate(currentFollowers, CombatReaction.Ally));
    ally.Relations.Add(Relate(potentialFollowers, CombatReaction.Ally));
    raid.Relations.Add(Relate(guards.ToLink(), CombatReaction.Enemy));
    mod.Factions.Add(guards);
    Console.WriteLine($"Guard faction {guards.FormKey} relations {guards.Relations.Count}");
    return guards;
}

void PlaceGuardAnchors()
{
    var xmarker = Link<IStaticGetter>(skyrim, "XMarker");
    FormList Posts(uint id, string editorId)
    {
        var list = new FormList(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId,
            Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
        };
        mod.FormLists.Add(list);
        return list;
    }
    var highOut = Posts(0x925, "DW_GuardHighOut");
    var lowOut = Posts(0x926, "DW_GuardLowOut");
    var highKeep = Posts(0x927, "DW_GuardHighKeep");
    var lowKeep = Posts(0x928, "DW_GuardLowKeep");
    uint next = 0x930;
    void AddAnchor(FormList list, uint markerId)
    {
        var (cell, marker) = FindMarker(markerId);
        var placement = marker.Placement ?? throw new InvalidOperationException($"Marker {markerId:X8} has no placement.");
        var placed = new PlacedObject(new FormKey(mod.ModKey, next), SkyrimRelease.SkyrimSE)
        {
            EditorID = $"DW_GuardAnchor_{next:X}",
            Base = new FormLinkNullable<IPlaceableObjectGetter>(xmarker.FormKey),
            Placement = new Placement
            {
                Position = placement.Position,
                Rotation = placement.Rotation
            },
            MajorRecordFlagsRaw = 0x00000400
        };
        FindModCell(cell.FormKey).Persistent.Add(placed);
        list.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(placed.FormKey));
        Console.WriteLine($"Guard anchor {placed.EditorID} at {markerId:X8} in {CellLabel(cell)}");
        next++;
    }
    foreach (var markerId in new uint[] { 0x000A935D, 0x000A935A, 0x0001B6A1, 0x0001B6FB, 0x000A935C, 0x000A9359 })
    {
        AddAnchor(highOut, markerId);
    }
    foreach (var markerId in new uint[] { 0x000A9358, 0x000A9350, 0x0001B6F4, 0x0001B696 })
    {
        AddAnchor(lowOut, markerId);
    }
    AddAnchor(highKeep, 0x000E5FAC);
    foreach (var markerId in new uint[] { 0x000516FD, 0x000E5F99, 0x00051475, 0x000E5F9E })
    {
        AddAnchor(lowKeep, markerId);
    }
    if (next != 0x93F)
    {
        throw new InvalidOperationException($"Expected 15 guard anchors, placed {next - 0x930}.");
    }
}

Cell FindModCell(FormKey cellKey)
{
    foreach (var block in mod.Cells)
    {
        foreach (var sub in block.SubBlocks)
        {
            var found = sub.Cells.FirstOrDefault(c => c.FormKey == cellKey);
            if (found != null)
            {
                return found;
            }
        }
    }
    foreach (var world in mod.Worldspaces)
    {
        foreach (var block in world.SubCells)
        {
            foreach (var sub in block.Items)
            {
                var found = sub.Items.FirstOrDefault(c => c.FormKey == cellKey);
                if (found != null)
                {
                    return found;
                }
            }
        }
    }
    throw new InvalidOperationException($"Mod has no cell override {cellKey}. Guard anchors must sit in garrison cells.");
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

    DialogTopic Choice(uint branchId, uint topicId, uint infoId, string editorId, string prompt, string reply, string scriptName, Condition condition)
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
                    Conditions = new ExtendedList<Condition> { condition },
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

    Choice(0x8A5, 0x8A6, 0x8A7, "DW_FateAlliance", "Hold this fort in my name.", "The fort stands for you.", "DW_FateAlliance", InYield());
    Choice(0x8A8, 0x8A9, 0x8AA, "DW_FateServitude", "Swear yourself to me.", "Point me to your banner.", "DW_FateServitude", InYield());
    Choice(0x8AB, 0x8AC, 0x8AD, "DW_FateSlay", "Then die.", "So be it.", "DW_FateSlay", InYield());

    var vendors = mod.Factions.First(f => f.EditorID == "DW_ContractVendorFaction");
    ConditionFloat InVendor()
    {
        var data = new GetInFactionConditionData();
        data.Faction = new FormLinkOrIndex<IFactionGetter>(data, vendors.FormKey);
        return new ConditionFloat
        {
            CompareOperator = CompareOperator.EqualTo,
            ComparisonValue = 1,
            Data = data
        };
    }
    Choice(0x91B, 0x91C, 0x91D, "DW_ContractShop", "You need defenders.", "I can spare some. Look over my contracts.", "DW_ContractShop", InVendor());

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
    }).First().Pos;
    var near = exteriorSamples.OrderBy(s =>
    {
        float sx = s.Pos.X - cx;
        float sy = s.Pos.Y - cy;
        return sx * sx + sy * sy;
    }).First();
    float len = MathF.Sqrt((far.X - cx) * (far.X - cx) + (far.Y - cy) * (far.Y - cy));
    if (len < 1f)
    {
        len = 1f;
    }
    // Same standoff as before, but on the gate side. The outermost post faced
    // the tundra flank, so the line stood off to the side of the walls.
    var entrance = FortEntrance(cx, cy);
    float dx = entrance.X - cx;
    float dy = entrance.Y - cy;
    float elen = MathF.Sqrt(dx * dx + dy * dy);
    if (elen < 1f)
    {
        dx = far.X - cx;
        dy = far.Y - cy;
        elen = len;
    }
    dx /= elen;
    dy /= elen;
    Console.WriteLine($"Raid facing entrance {entrance.X:0},{entrance.Y:0} from centre {cx:0},{cy:0} dir {dx:0.00},{dy:0.00}");
    // The line used to stand 5000 past the outermost post. From there a failed
    // march fell through to the editor sandbox and they never left the spot.
    // Stand on the midpoint between that old anchor and the fort, still
    // outside the outermost post so they do not pop inside the walls.
    const float OldStandoff = 5000f;
    float push = (len + OldStandoff) * 0.5f;
    float minOutside = len + 800f;
    if (push < minOutside)
    {
        push = minOutside;
    }
    ICellGetter? found = null;
    float ax = far.X;
    float ay = far.Y;
    for (int step = 0; step < 8 && found == null; step++)
    {
        float dist = push + step * 400f;
        ax = cx + dx * dist;
        ay = cy + dy * dist;
        found = ExteriorCellAt(ax, ay);
        if (found != null)
        {
            push = dist;
        }
    }
    if (found == null)
    {
        throw new InvalidOperationException("No wilderness cell for the raid anchor.");
    }
    ICellGetter anchor = found;
    float az = GroundZ(anchor, ax, ay, far.Z) + 64f;
    float fromCentre = MathF.Sqrt((ax - cx) * (ax - cx) + (ay - cy) * (ay - cy));
    bool land = anchor.Landscape?.VertexHeightMap != null;
    Console.WriteLine($"Raid anchor {CellLabel(anchor)} {ax:0},{ay:0},{az:0} dist {fromCentre:0} land {(land ? "yes" : "no")}");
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
    PlaceRaidSpot(0x870, raidBossNpc, ax, ay, far.Z);
    PlaceRaidSpot(0x871, raidBossNpcF, ax + px * 140f, ay + py * 140f, far.Z);
    // List order is the wake order. Melee ranks sit closer to the fort than the
    // archer rank that wakes with them, so swords start in front of the bows.
    PlaceRaidRank(180f, 0x872, 0x878, true, ax, ay, dx, dy, px, py, far.Z, males, females);
    PlaceRaidRank(520f, 0x898, 0x89E, false, ax, ay, dx, dy, px, py, far.Z, males, females);
    PlaceRaidRank(300f, 0x947, 0x94D, true, ax, ay, dx, dy, px, py, far.Z, males, females);
    PlaceRaidRank(760f, 0x953, 0x959, false, ax, ay, dx, dy, px, py, far.Z, males, females);
    float rallyX = ax - dx * 350f;
    float rallyY = ay - dy * 350f;
    var rallyCell = ExteriorCellAt(rallyX, rallyY) ?? anchor;
    PlaceRally(rallyCell, new P3Float(rallyX, rallyY, GroundZ(rallyCell, rallyX, rallyY, far.Z) + 64f));
    var target = PlaceRaidTarget(near.Cell, near.Pos);
    AddRaidMarch(target);
}

// The curtain-wall gate piece. The map marker sits inside the walls and
// points the wrong way.
P3Float FortEntrance(float cx, float cy)
{
    var gates = skyrim.Statics
        .Where(s => s.EditorID != null && s.EditorID.StartsWith("ImpExtWallGate", StringComparison.OrdinalIgnoreCase))
        .Select(s => s.FormKey)
        .ToHashSet();
    int gx = (int)Math.Floor(cx / 4096.0);
    int gy = (int)Math.Floor(cy / 4096.0);
    P3Float? best = null;
    float bestDist = float.MaxValue;
    for (int x = gx - 1; x <= gx + 1; x++)
    {
        for (int y = gy - 1; y <= gy + 1; y++)
        {
            var cell = ExteriorCellAt(x * 4096f + 1f, y * 4096f + 1f);
            if (cell == null)
            {
                continue;
            }
            foreach (var placed in cell.Persistent.Concat(cell.Temporary))
            {
                if (placed is not IPlacedObjectGetter obj || obj.Placement == null || !gates.Contains(obj.Base.FormKey))
                {
                    continue;
                }
                var p = obj.Placement.Position;
                float d = (p.X - cx) * (p.X - cx) + (p.Y - cy) * (p.Y - cy);
                if (d < bestDist)
                {
                    bestDist = d;
                    best = p;
                }
            }
        }
    }
    if (best == null || bestDist > 3000f * 3000f)
    {
        throw new InvalidOperationException("No gate found near Fort Greymoor.");
    }
    Console.WriteLine($"Fort gate {best.Value.X:0},{best.Value.Y:0} dist {MathF.Sqrt(bestDist):0}");
    return best.Value;
}

void AddRaidMarch(PlacedObject target)
{
    // Archers stop short and shoot. Melee and the boss keep walking onto the post,
    // so they are not stuck in the archer line.
    var archerMarch = MakeRaidTravel(0x941, "DW_RaidMarch", 640, target);
    var meleeMarch = MakeRaidTravel(0x960, "DW_RaidChargeMarch", 128, target);
    var shoot = RaidArcherStyle();
    var rush = RaidMeleeStyle();
    foreach (var npc in new[] { raidArcher, raidArcherF })
    {
        GiveRaidOrders(npc, archerMarch, shoot, false);
    }
    foreach (var npc in new[] { raidBossNpc, raidBossNpcF, raidWarrior, raidWarriorF })
    {
        GiveRaidOrders(npc, meleeMarch, rush, true);
    }
}

Package MakeRaidTravel(uint id, string editorId, uint radius, PlacedObject target)
{
    var travelSrc = skyrim.Packages.First(p => p.EditorID == "Travel");
    var march = travelSrc.DeepCopy();
    var keySetter = march.GetType().GetProperty("FormKey")?.GetSetMethod(true)
        ?? throw new InvalidOperationException("Package form key is not writable.");
    keySetter.Invoke(march, new object[] { new FormKey(mod.ModKey, id) });
    march.EditorID = editorId;
    march.Type = Package.Types.Package;
    march.OwnerQuest.Clear();
    march.Conditions.Clear();
    var raidFaction = mod.Factions.First(f => f.EditorID == "DW_RaidFaction");
    var raidCheck = new GetInFactionConditionData();
    raidCheck.Faction = new FormLinkOrIndex<IFactionGetter>(raidCheck, raidFaction.FormKey);
    march.Conditions.Add(new ConditionFloat
    {
        CompareOperator = CompareOperator.EqualTo,
        ComparisonValue = 1,
        Data = raidCheck
    });
    if (march.Data == null || !march.Data.TryGetValue(0, out var marchData) || marchData is not PackageDataLocation marchLocation)
    {
        throw new InvalidOperationException("Travel package has no location input.");
    }
    marchLocation.Location.Radius = radius;
    marchLocation.Location.Target = new LocationTarget
    {
        Link = new FormLink<IPlacedGetter>(target.FormKey)
    };
    // Arrival used to finish the package, and the sandbox under it walks them
    // back to the wilderness editor location. Leave the travel running so they
    // hold on the fort marker until combat takes over.
    if (march.ProcedureTree != null)
    {
        foreach (var branch in march.ProcedureTree)
        {
            if (branch.ProcedureType == "Travel" && branch.Flags != null)
            {
                branch.Flags &= ~PackageBranch.Flag.SuccessCompletesPackage;
            }
        }
    }
    march.PreferredSpeed = Package.Speed.Run;
    march.Flags |= Package.Flag.PreferredSpeed | Package.Flag.WeaponDrawn;
    // Not Interrupt.Combat: that makes this the package run in place of
    // combat, and the raiders marched through the fort without swinging.
    march.InterruptOverride = Package.Interrupt.None;
    mod.Packages.Add(march);
    Console.WriteLine($"Raid march {march.EditorID} radius {radius} template interrupt {travelSrc.InterruptOverride} flags {march.Flags}");
    return march;
}

void GiveRaidOrders(Npc npc, Package march, CombatStyle style, bool charge)
{
    if (npc.Packages == null)
    {
        throw new InvalidOperationException($"{npc.EditorID} has no package list.");
    }
    npc.Packages.Insert(0, march.ToLink());
    // The editor sandbox is what they run when the march does not start.
    // Raid bases are only ever the warband, so it has no job here.
    for (int i = npc.Packages.Count - 1; i >= 0; i--)
    {
        if (npc.Packages[i].FormKey == sandboxPackage.FormKey)
        {
            npc.Packages.RemoveAt(i);
        }
    }
    ArmRaid(npc, style, charge);
}

CombatStyle CopyStyle(uint id, string editorId, string sourceId)
{
    var src = skyrim.CombatStyles.First(c => c.EditorID == sourceId);
    var style = src.DeepCopy();
    var keySetter = style.GetType().GetProperty("FormKey")?.GetSetMethod(true)
        ?? throw new InvalidOperationException("Combat style form key is not writable.");
    keySetter.Invoke(style, new object[] { new FormKey(mod.ModKey, id) });
    style.EditorID = editorId;
    return style;
}

// Archers still shoot on the way in. Fallback stays tiny so a few deaths
// do not send them walking backwards out of the fight.
CombatStyle RaidArcherStyle()
{
    var style = CopyStyle(0x942, "DW_RaidArcherStyle", "csHumanMissile");
    style.OffensiveMult = 0.75f;
    style.DefensiveMult = 0.08f;
    style.GroupOffensiveMult = 0.9f;
    style.EquipmentScoreMultMelee = 1f;
    style.EquipmentScoreMultRanged = 1.15f;
    style.AvoidThreatChance = 0f;
    style.LongRangeStrafeMult = 0f;
    if (style.CloseRange == null)
    {
        throw new InvalidOperationException("Missile combat style has no close-range data.");
    }
    style.CloseRange.FallbackMult = 0.05f;
    style.CloseRange.CircleMult = 0.1f;
    style.CloseRange.StalkTime = 0f;
    mod.CombatStyles.Add(style);
    Console.WriteLine($"Raid archers {style.EditorID} offensive {style.OffensiveMult} fallback {style.CloseRange.FallbackMult}");
    return style;
}

// Straight at the fort. A missile style was parking swordsmen behind the bows.
CombatStyle RaidMeleeStyle()
{
    var style = CopyStyle(0x95F, "DW_RaidMeleeStyle", "csHumanMeleeLvl1");
    style.OffensiveMult = 0.9f;
    style.DefensiveMult = 0.05f;
    style.GroupOffensiveMult = 0.95f;
    style.EquipmentScoreMultMelee = 2f;
    style.EquipmentScoreMultRanged = 0.15f;
    style.AvoidThreatChance = 0f;
    style.LongRangeStrafeMult = 0f;
    if (style.CloseRange == null)
    {
        throw new InvalidOperationException("Melee combat style has no close-range data.");
    }
    style.CloseRange.FallbackMult = 0.02f;
    style.CloseRange.CircleMult = 0.05f;
    style.CloseRange.StalkTime = 0f;
    mod.CombatStyles.Add(style);
    Console.WriteLine($"Raid melee {style.EditorID} offensive {style.OffensiveMult} fallback {style.CloseRange.FallbackMult}");
    return style;
}

void ArmRaid(Npc npc, CombatStyle style, bool charge)
{
    if (npc.Configuration == null)
    {
        throw new InvalidOperationException($"{npc.EditorID} has no configuration.");
    }
    npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.AIData;
    ushort reach = charge ? (ushort)5000 : (ushort)4200;
    npc.AIData = new AIData
    {
        Aggression = Aggression.VeryAggressive,
        Confidence = Confidence.Foolhardy,
        EnergyLevel = 50,
        Responsibility = Responsibility.AnyCrime,
        Assistance = Assistance.HelpsAllies,
        AggroRadiusBehavior = true,
        Warn = reach,
        WarnOrAttack = reach,
        Attack = reach
    };
    npc.CombatStyle = new FormLinkNullable<ICombatStyleGetter>(style.FormKey);
    Console.WriteLine($"Raid AI {npc.EditorID} reach {reach}");
}

void PlaceRaidRank(float depth, uint maleStart, uint femaleStart, bool melee, float ax, float ay, float dx, float dy, float px, float py, float farZ, FormList males, FormList females)
{
    Npc maleNpc = melee ? raidWarrior : raidArcher;
    Npc femaleNpc = melee ? raidWarriorF : raidArcherF;
    for (int i = 0; i < 6; i++)
    {
        float along = (i - 2.5f) * 180f;
        float x = ax + px * along + dx * depth;
        float y = ay + py * along + dy * depth;
        PlaceRaidSpot(maleStart + (uint)i, maleNpc, x, y, farZ, males);
        PlaceRaidSpot(femaleStart + (uint)i, femaleNpc, x + dx * 90f, y + dy * 90f, farZ, females);
    }
}

void PlaceRaidSpot(uint refId, Npc npc, float x, float y, float fallbackZ, FormList? list = null)
{
    var cell = ExteriorCellAt(x, y) ?? throw new InvalidOperationException($"No cell for raid ref {refId:X} at {x:0},{y:0}.");
    PlaceRaid(refId, npc, cell, new P3Float(x, y, GroundZ(cell, x, y, fallbackZ) + 64f), list);
}

void PlaceRaid(uint refId, Npc npc, ICellGetter cell, P3Float pos, FormList? list = null)
{
    var placed = new PlacedNpc(new FormKey(mod.ModKey, refId), SkyrimRelease.SkyrimSE)
    {
        EditorID = $"DW_Raid_{refId:X}",
        Base = new FormLinkNullable<INpcGetter>(npc.FormKey),
        Placement = new Placement { Position = pos },
        MajorFlags = PlacedNpc.MajorFlag.Persistent | PlacedNpc.MajorFlag.InitiallyDisabled
    };
    if (!garrisonByCell.TryGetValue(cell.FormKey, out var refs))
    {
        refs = new List<PlacedNpc>();
        garrisonByCell[cell.FormKey] = refs;
    }
    refs.Add(placed);
    list?.Items.Add(placed.ToLink());
}

ICellGetter? ExteriorCellAt(float x, float y)
{
    exteriorByGrid ??= BuildExteriorGrid();
    int cx = (int)Math.Floor(x / 4096.0);
    int cy = (int)Math.Floor(y / 4096.0);
    return exteriorByGrid.TryGetValue((cx, cy), out var cell) ? cell : null;
}

Dictionary<(int X, int Y), ICellGetter> BuildExteriorGrid()
{
    var map = new Dictionary<(int X, int Y), ICellGetter>();
    var tamriel = skyrim.Worldspaces.First(w => w.EditorID == "Tamriel");
    foreach (var block in tamriel.SubCells)
    {
        foreach (var sub in block.Items)
        {
            foreach (var cell in sub.Items)
            {
                if (cell.Grid == null)
                {
                    continue;
                }
                map.TryAdd((cell.Grid.Point.X, cell.Grid.Point.Y), cell);
            }
        }
    }
    return map;
}

// VHGT is a 33x33 grid, 128 units per vertex. Each byte is a signed step
// from the previous vertex, and the first vertex of a row steps from the
// first vertex of the row before it. World height is that sum times 8.
float GroundZ(ICellGetter cell, float x, float y, float fallback)
{
    var vertex = cell.Landscape?.VertexHeightMap;
    if (vertex == null || cell.Grid == null)
    {
        return fallback;
    }
    if (!raidHeights.TryGetValue(cell.FormKey, out var heights))
    {
        heights = DecodeRaidHeights(vertex);
        raidHeights[cell.FormKey] = heights;
    }
    float fx = (x - cell.Grid.Point.X * 4096f) / 128f;
    float fy = (y - cell.Grid.Point.Y * 4096f) / 128f;
    if (fx < 0f || fy < 0f || fx > 32f || fy > 32f)
    {
        return fallback;
    }
    return SampleRaidHeight(heights, fx, fy);
}

float[,] DecodeRaidHeights(ILandscapeVertexHeightMapGetter map)
{
    var heights = new float[33, 33];
    float rowBase = map.Offset;
    for (int y = 0; y < 33; y++)
    {
        float current = rowBase;
        for (int x = 0; x < 33; x++)
        {
            current += (sbyte)map.HeightMap[x, y];
            heights[x, y] = current * 8f;
        }
        rowBase += (sbyte)map.HeightMap[0, y];
    }
    return heights;
}

float SampleRaidHeight(float[,] heights, float fx, float fy)
{
    int x0 = (int)MathF.Floor(fx);
    int y0 = (int)MathF.Floor(fy);
    if (x0 < 0) x0 = 0;
    if (y0 < 0) y0 = 0;
    if (x0 > 31) x0 = 31;
    if (y0 > 31) y0 = 31;
    float tx = Math.Clamp(fx - x0, 0f, 1f);
    float ty = Math.Clamp(fy - y0, 0f, 1f);
    float h00 = heights[x0, y0];
    float h10 = heights[x0 + 1, y0];
    float h01 = heights[x0, y0 + 1];
    float h11 = heights[x0 + 1, y0 + 1];
    return h00 + (h10 - h00) * tx + (h01 - h00) * ty + (h00 - h10 - h01 + h11) * tx * ty;
}
