using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

static partial class Build
{
    static Faction MakeGuardFaction()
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
    static void PlaceGuardAnchors()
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
    static Cell FindModCell(FormKey cellKey)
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
}
