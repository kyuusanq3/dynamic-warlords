using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

static partial class Build
{
    static void WriteDominionRecords()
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
        muster.Relations.Add(Relate(playerFaction, CombatReaction.Friend));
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
        swornFaction.Relations.Add(Relate(playerFaction, CombatReaction.Friend));
        swornFaction.Relations.Add(Relate(ally.ToLink(), CombatReaction.Ally));
        swornFaction.Relations.Add(Relate(muster.ToLink(), CombatReaction.Friend));
        swornFaction.Relations.Add(Relate(banditFaction, CombatReaction.Enemy));
        swornFaction.Relations.Add(Relate(raid.ToLink(), CombatReaction.Enemy));
        raid.Relations.Add(Relate(swornFaction.ToLink(), CombatReaction.Enemy));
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
        SharePlayerFriends(ally, guards, swornFaction);
        AttachGuardScript(sworn);
        AttachGuardScript(swornF);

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
        follow.Conditions.Add(NotInCombat());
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
    static MagicEffect ScriptEffect(uint id, string editorId, string name, string scriptName, bool constant)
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
    // Friend and ally of the player become friend of our people. Enemy reactions
    // stay off this list: the allied warlord still has the bandit boss radius.
    // KhajiitCaravanFaction is the road caravan. It is included unless the
    // player is already its enemy. The crime faction is separate, so one
    // fight does not turn every caravan into an enemy.
    // Reactions are written only on our factions. The list is what the script
    // walks when a hold's crime gold should turn that friendship off.
    static void SharePlayerFriends(Faction ally, Faction guards, Faction swornFaction)
    {
        var player = skyrim.Factions.First(f => f.EditorID == "PlayerFaction");
        var caravan = skyrim.Factions.First(f => f.EditorID == "KhajiitCaravanFaction");
        var friends = new HashSet<FormKey>();
        bool caravanEnemy = false;
        if (player.Relations != null)
        {
            foreach (var relation in player.Relations)
            {
                if (relation.Target.IsNull)
                {
                    continue;
                }
                if (relation.Target.FormKey == caravan.FormKey && relation.Reaction == CombatReaction.Enemy)
                {
                    caravanEnemy = true;
                }
                if (relation.Reaction is CombatReaction.Friend or CombatReaction.Ally)
                {
                    friends.Add(relation.Target.FormKey);
                }
            }
        }
        if (!caravanEnemy)
        {
            friends.Add(caravan.FormKey);
        }
        var blocked = new HashSet<FormKey>
        {
            player.FormKey,
            ally.FormKey,
            guards.FormKey,
            swornFaction.FormKey
        };
        void Block(Faction faction)
        {
            if (faction.Relations == null)
            {
                return;
            }
            foreach (var relation in faction.Relations)
            {
                if (!relation.Target.IsNull)
                {
                    blocked.Add(relation.Target.FormKey);
                }
            }
        }
        Block(ally);
        Block(guards);
        Block(swornFaction);
        var list = new FormList(new FormKey(mod.ModKey, 0x962), SkyrimRelease.SkyrimSE)
        {
            EditorID = "DW_PlayerFriends",
            Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
        };
        foreach (var key in friends.OrderBy(key => key.ModKey.ToString(), StringComparer.Ordinal).ThenBy(key => key.ID))
        {
            if (blocked.Contains(key))
            {
                continue;
            }
            var link = new FormLink<IFactionGetter>(key);
            ally.Relations.Add(Relate(link, CombatReaction.Friend));
            guards.Relations.Add(Relate(link, CombatReaction.Friend));
            swornFaction.Relations.Add(Relate(link, CombatReaction.Friend));
            list.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(key));
        }
        mod.FormLists.Add(list);
        if (list.Items.Count < 1)
        {
            throw new InvalidOperationException("Player friend list is empty.");
        }
        Console.WriteLine($"Player friends {list.Items.Count} caravan {(caravanEnemy ? "enemy" : "friend")}");
    }
    static Spell Power(uint id, string editorId, string name, SpellType type, MagicEffect effect, IFormLink<IEquipTypeGetter> equip, int duration)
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
}
