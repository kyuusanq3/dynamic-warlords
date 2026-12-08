using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

static partial class Build
{
    static void WriteFateDialogue(Quest controller)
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

        DialogResponsesAdapter Fragment(string scriptName, int? choice)
        {
            var properties = new ExtendedList<ScriptProperty>();
            if (choice.HasValue)
            {
                // 1 servitude, 2 alliance, 3 slay. One fragment for both bosses.
                properties.Add(new ScriptIntProperty
                {
                    Name = "Choice",
                    Flags = ScriptProperty.Flag.Edited,
                    Data = choice.Value
                });
            }
            return new DialogResponsesAdapter
            {
                Version = 5,
                ObjectFormat = 2,
                Scripts = new ExtendedList<ScriptEntry>
                {
                    new()
                    {
                        Name = scriptName,
                        Properties = properties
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

        ConditionFloat NotThisNpc(Npc npc)
        {
            var data = new GetIsIDConditionData();
            data.Object = new FormLinkOrIndex<IReferenceableObjectGetter>(data, npc.FormKey);
            return new ConditionFloat
            {
                CompareOperator = CompareOperator.EqualTo,
                ComparisonValue = 0,
                Data = data
            };
        }

        DialogTopic Choice(uint branchId, uint topicId, uint infoId, string editorId, string prompt, string reply, string scriptName, int? choice, params Condition[] conditions)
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
                        Conditions = new ExtendedList<Condition>(conditions),
                        Responses = new ExtendedList<DialogResponse> { Line(reply) },
                        VirtualMachineAdapter = Fragment(scriptName, choice)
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

        Choice(0x8A5, 0x8A6, 0x8A7, "DW_FateAlliance", "Hold this fort in my name.", "The fort stands for you.", "DW_FateChoice", 2, InYield(), NotThisNpc(raidBossNpc), NotThisNpc(raidBossNpcF));
        Choice(0x8A8, 0x8A9, 0x8AA, "DW_FateServitude", "Swear yourself to me.", "Point me to your banner.", "DW_FateChoice", 1, InYield());
        Choice(0x8AB, 0x8AC, 0x8AD, "DW_FateSlay", "Then die.", "So be it.", "DW_FateChoice", 3, InYield());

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
        Choice(0x91B, 0x91C, 0x91D, "DW_ContractShop", "You need defenders.", "I can spare some. Look over my contracts.", "DW_ContractShop", null, InVendor());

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
    static void WriteFateRecords()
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
        // Friend, not Ally: Ally copies the player's drawn weapon with no enemy.
        ally.Relations.Add(Relate(playerFaction, CombatReaction.Friend));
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
    static Message Box(uint id, string editorId, string text, params string[] buttons)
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
    static FormList RaceList(uint id, string editorId, params string[] raceIds)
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
    static Relation Relate(IFormLinkGetter faction, CombatReaction reaction)
    {
        return new Relation
        {
            Target = new FormLink<IFactionGetter>(faction.FormKey),
            Reaction = reaction
        };
    }
}
