using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

static partial class Build
{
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
    static PlacedNpc PlaceAtVanillaMarker(uint refId, Npc npc, uint markerId, float dx = 0f, float dy = 0f)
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
    static (ICellGetter Cell, IPlacedGetter Marker) FindMarker(uint markerId)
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
    static void WriteGarrisonCells()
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
    static string CellLabel(ICellGetter cell)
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
    static Worldspace CopyWorldHeader(IWorldspaceGetter source)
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
    static Cell SparseCell(ICellGetter source)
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
    static void AddInteriorCell(ICellGetter sourceCell, Cell cell)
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
    static void AddExteriorCell(IWorldspaceGetter sourceWorld, Worldspace world, ICellGetter sourceCell, Cell cell)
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
    static void AttachBossScript(Npc npc)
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
    static void PlaceRally(ICellGetter cell, P3Float pos)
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
    static PlacedObject PlaceRaidTarget(ICellGetter cell, P3Float pos)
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
}
