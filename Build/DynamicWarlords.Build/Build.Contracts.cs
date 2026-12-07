using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

static partial class Build
{
    static void WriteContractRecords()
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
}
