using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

static partial class Build
{
    static NpcConfiguration GarrisonConfig() => new()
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
    static Npc MakeGarrison(uint id, string editorId, string? name, IFormLinkGetter<INpcGetter> template, bool boss = false)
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
        // Inventory comes from the template, so this record's own outfit is empty.
        // The root of the chain wears a different outfit than the boss and the
        // shielded rank. Copy the outfit the inventory flag actually uses, so a
        // reload can read it back and put it on. Vanilla bandits already store
        // an outfit on records that still use a template's inventory.
        StampInventoryOutfit(npc, template);
        mod.Npcs.Add(npc);
        return npc;
    }
    static void StampInventoryOutfit(Npc npc, IFormLinkGetter<INpcGetter> template)
    {
        INpcGetter? current = skyrim.Npcs.FirstOrDefault(n => n.FormKey == template.FormKey);
        for (int guard = 0; guard < 12 && current != null; guard++)
        {
            var flags = current.Configuration?.TemplateFlags ?? 0;
            if ((flags & NpcConfiguration.TemplateFlag.Inventory) == 0)
            {
                if (current.DefaultOutfit.IsNull)
                {
                    throw new InvalidOperationException($"{npc.EditorID} inventory owner {current.EditorID} has no outfit.");
                }
                npc.DefaultOutfit = new FormLinkNullable<IOutfitGetter>(current.DefaultOutfit.FormKey);
                var outfit = skyrim.Outfits.First(o => o.FormKey == current.DefaultOutfit.FormKey);
                Console.WriteLine($"Outfit {npc.EditorID} <- {outfit.EditorID}");
                return;
            }
            if (current.Template.IsNull)
            {
                break;
            }
            current = skyrim.Npcs.FirstOrDefault(n => n.FormKey == current.Template.FormKey);
        }
        throw new InvalidOperationException($"{npc.EditorID} has no inventory owner.");
    }
    static Npc MakeSworn(uint id, string editorId, IFormLinkGetter<INpcGetter> template, IFormLinkGetter<IPackageGetter> home)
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
            AIData = SwornHomeAi()
        };
        mod.Npcs.Add(npc);
        return npc;
    }
    static Npc CopySwornFace(INpcGetter face, uint id, string editorId, IFormLinkGetter<IPackageGetter> followPkg, IFormLinkGetter<IPackageGetter> home)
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
        npc.AIData = SwornHomeAi();
        AttachGuardScript(npc);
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
    // Same actor script as the hired guards. It stands down from anyone the
    // player is not hostile to. Sworn bases are filled before the controller
    // quest exists, so the two fallback records are attached later.
    static void AttachGuardScript(Npc npc)
    {
        npc.VirtualMachineAdapter = new VirtualMachineAdapter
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
        };
    }
    // Unaggressive at the banner, so the sight radius does nothing until a call
    // raises aggression. 2048 is enough to keep a fight once that happens.
    static AIData SwornHomeAi() => new()
    {
        Aggression = Aggression.Unaggressive,
        Confidence = Confidence.Average,
        Responsibility = Responsibility.NoCrime,
        Assistance = Assistance.HelpsNobody,
        AggroRadiusBehavior = true,
        Warn = 2048,
        WarnOrAttack = 2048,
        Attack = 2048
    };
    // Same sandbox as DefaultSandboxCurrentLocation256, plus "not in combat",
    // so a fight does not fall through into the calm idle.
    static IFormLink<IPackageGetter> CopySwornHome()
    {
        var src = skyrim.Packages.First(p => p.EditorID == "DefaultSandboxCurrentLocation256");
        var home = src.DeepCopy();
        var keySetter = home.GetType().GetProperty("FormKey")?.GetSetMethod(true)
            ?? throw new InvalidOperationException("Package form key is not writable.");
        keySetter.Invoke(home, new object[] { new FormKey(mod.ModKey, 0x8C3) });
        home.EditorID = "DW_SwornHome";
        home.OwnerQuest.Clear();
        if (home.Conditions == null)
        {
            throw new InvalidOperationException("DW_SwornHome has no condition list.");
        }
        home.Conditions.Add(NotInCombat());
        mod.Packages.Add(home);
        Console.WriteLine($"Sworn home {home.EditorID} conditions {home.Conditions.Count}");
        return home.ToLink();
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
    static FormList AppearanceList(uint id, string editorId)
    {
        var list = new FormList(new FormKey(mod.ModKey, id), SkyrimRelease.SkyrimSE)
        {
            EditorID = editorId,
            Items = new ExtendedList<IFormLinkGetter<ISkyrimMajorRecordGetter>>()
        };
        mod.FormLists.Add(list);
        return list;
    }
    static void AddRecord(FormList list, FormKey key)
    {
        list.Items.Add(new FormLink<ISkyrimMajorRecordGetter>(key));
    }
}
