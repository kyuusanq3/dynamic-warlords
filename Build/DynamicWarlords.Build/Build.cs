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

static partial class Build
{
    const string skyrimData = @"C:\Games\Steam\steamapps\common\Skyrim Special Edition\Data";
    const string espName = "DynamicWarlords.esp";
    static string espPath = null!;
    static ISkyrimModDisposableGetter skyrim = null!;
    static SkyrimMod mod = null!;
    static IFormLink<IFactionGetter> banditFaction = null!;
    static IFormLink<IPackageGetter> sandboxPackage = null!;
    static IFormLink<INpcGetter> banditBossTemplate = null!;
    static IFormLink<INpcGetter> femaleBossTemplate = null!;
    static Npc raidBossNpc = null!;
    static Npc raidBossNpcF = null!;
    static Npc raidArcher = null!;
    static Npc raidWarrior = null!;
    static Npc raidArcherF = null!;
    static Npc raidWarriorF = null!;
    static IFormLink<IPackageGetter> homePackage = null!;
    static Npc sworn = null!;
    static Npc swornF = null!;
    static Dictionary<FormKey, List<PlacedNpc>> garrisonByCell = null!;
    static List<(FormKey Cell, PlacedObject Placed)> extraPlaced = null!;
    static List<(ICellGetter Cell, P3Float Pos)> exteriorSamples = null!;
    static Dictionary<FormKey, float[,]> raidHeights = null!;
    static Dictionary<(int X, int Y), ICellGetter>? exteriorByGrid;
    static Quest controller = null!;

    internal static void Run()
    {
        var outputDir = Path.GetFullPath(Path.Combine(AppContext.BaseDirectory, "..", "..", "..", "..", ".."));
        espPath = Path.Combine(outputDir, espName);

        skyrim = SkyrimMod.CreateFromBinaryOverlay(Path.Combine(skyrimData, "Skyrim.esm"), SkyrimRelease.SkyrimSE);
        try
        {
            mod = new SkyrimMod(new ModKey("DynamicWarlords", ModType.Plugin), SkyrimRelease.SkyrimSE);
            mod.ModHeader.Flags |= SkyrimModHeader.HeaderFlag.Small;

            // ---- Vanilla links ------------------------------------------------------------
            var greymoorLocation = Link<ILocationGetter>(skyrim, "FortGreymoorLocation");
            var bossRefType = Link<ILocationReferenceTypeGetter>(skyrim, "Boss");
            banditFaction = Link<IFactionGetter>(skyrim, "BanditFaction");
            sandboxPackage = Link<IPackageGetter>(skyrim, "DefaultSandboxEditorLocation512");
            var meleeTemplate = Link<INpcGetter>(skyrim, "EncBandit06Melee1HNordM");
            var rangedTemplate = Link<INpcGetter>(skyrim, "EncBandit06MissileNordM");
            banditBossTemplate = Link<INpcGetter>(skyrim, "EncBandit06Boss1HNordM");

            // AI packages come from us, not the bandit template, so they sandbox on the
            // post where they are placed (walls, chairs, idle markers) instead of charging
            // the player the moment they appear.

            // Face, hair, and weight live on the actor base. A shared sworn base would
            // restyle every copy of that sex, so each roster slot gets its own record.

            var namedBoss = MakeGarrison(0x800, "DW_KragTheBloodied", "Krag the Bloodied", banditBossTemplate, true);
            var wallGuard = MakeGarrison(0x802, "DW_WallGuard", null, rangedTemplate);
            var lounger = MakeGarrison(0x803, "DW_Lounger", null, meleeTemplate);
            femaleBossTemplate = Link<INpcGetter>(skyrim, "EncBandit06Boss1HNordF");
            var femaleRangedTemplate = Link<INpcGetter>(skyrim, "EncBandit06MissileNordF");
            var femaleMeleeTemplate = Link<INpcGetter>(skyrim, "EncBandit06Melee1HNordF");
            var namedBossF = MakeGarrison(0x804, "DW_SigridTheBloodied", "Sigrid the Bloodied", femaleBossTemplate, true);
            var wallGuardF = MakeGarrison(0x805, "DW_WallGuardF", null, femaleRangedTemplate);
            var loungerF = MakeGarrison(0x806, "DW_LoungerF", null, femaleMeleeTemplate);
            raidBossNpc = MakeGarrison(0x807, "DW_RaidBoss", "Raider", banditBossTemplate, true);
            raidBossNpcF = MakeGarrison(0x808, "DW_RaidBossF", "Raider", femaleBossTemplate, true);
            // Separate from the fort posts. Those archers keep the vanilla missile style,
            // which plants them at bow range and backs them off after the first losses.
            raidArcher = MakeGarrison(0x943, "DW_RaidArcher", null, rangedTemplate);
            raidWarrior = MakeGarrison(0x944, "DW_RaidWarrior", null, meleeTemplate);
            raidArcherF = MakeGarrison(0x945, "DW_RaidArcherF", null, femaleRangedTemplate);
            raidWarriorF = MakeGarrison(0x946, "DW_RaidWarriorF", null, femaleMeleeTemplate);
            // Editor location is where PlaceActorAtMe first stood them. Moving the banner
            // later leaves that spot behind, so they walk back to the fort. Current
            // location sandboxes where they are standing once the script has moved them
            // onto the banner. The copy keeps that target. Aiming a copy at a quest
            // alias never finished loading and the game stayed on the logo.
            homePackage = CopySwornHome();
            sworn = MakeSworn(0x8BF, "DW_Sworn", banditBossTemplate, homePackage);
            swornF = MakeSworn(0x8C0, "DW_SwornF", femaleBossTemplate, homePackage);
            Console.WriteLine($"Sworn bases {sworn.EditorID} {swornF.EditorID}");

            garrisonByCell = new Dictionary<FormKey, List<PlacedNpc>>();
            extraPlaced = new List<(FormKey Cell, PlacedObject Placed)>();
            exteriorSamples = new List<(ICellGetter Cell, P3Float Pos)>();
            raidHeights = new Dictionary<FormKey, float[,]>();
            exteriorByGrid = null;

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
            controller = new Quest(new FormKey(mod.ModKey, 0x801), SkyrimRelease.SkyrimSE)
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

            // The curtain-wall gate piece. The map marker sits inside the walls and
            // points the wrong way.

            // Archers still shoot on the way in. Fallback stays tiny so a few deaths
            // do not send them walking backwards out of the fight.

            // Straight at the fort. A missile style was parking swordsmen behind the bows.

            // VHGT is a 33x33 grid, 128 units per vertex. Each byte is a signed step
            // from the previous vertex, and the first vertex of a row steps from the
            // first vertex of the row before it. World height is that sum times 8.
        }
        finally
        {
            skyrim.Dispose();
        }
    }
}
