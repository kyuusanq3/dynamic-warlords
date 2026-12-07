using System.Reflection;
using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;
using Noggog;

static partial class Build
{
    static void PlaceRaidLine()
    {
        // SetOutfit ignores the outfit an actor already has. Redress toggles
        // through this empty one on load so the real outfit is applied again.
        var emptyOutfit = new Outfit(new FormKey(mod.ModKey, 0x961), SkyrimRelease.SkyrimSE)
        {
            EditorID = "DW_EmptyOutfit",
            Items = new ExtendedList<IFormLinkGetter<IOutfitTargetGetter>>()
        };
        mod.Outfits.Add(emptyOutfit);
        Console.WriteLine($"Empty outfit {emptyOutfit.EditorID}");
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
        // Raider mooks are no longer pre-placed. The script spawns them with
        // PlaceActorAtMe on the raid boss ref at raid time and deletes them on
        // dismiss. Pre-placed persistent refs were being pre-styled (Reset,
        // MoveToMyEditorLocation, ApplyRace) each controller tick, which enabled
        // them inside loaded wilderness cells and dumped raiders outside the
        // fort with no warlord. Fresh spawns have no corpse carried between
        // raids, no loaded-cell edge cases, and no save-persistent styling. The
        // male/female FormLists stay (empty) because other scripts and old saves
        // still read them by form id.
        float rallyX = ax - dx * 350f;
        float rallyY = ay - dy * 350f;
        var rallyCell = ExteriorCellAt(rallyX, rallyY) ?? anchor;
        PlaceRally(rallyCell, new P3Float(rallyX, rallyY, GroundZ(rallyCell, rallyX, rallyY, far.Z) + 64f));
        var target = PlaceRaidTarget(near.Cell, near.Pos);
        AddRaidMarch(target);
    }
    static P3Float FortEntrance(float cx, float cy)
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
    static void AddRaidMarch(PlacedObject target)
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
    static Package MakeRaidTravel(uint id, string editorId, uint radius, PlacedObject target)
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
        // No GetCombatState check. Failing the package when combat starts left
        // them with no package, and the engine played a plain idle on contact.
        // Combat interrupts this travel on its own. Interrupt.Combat must stay
        // off: that flag runs the march instead of the fight.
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
        march.Flags |= Package.Flag.PreferredSpeed;
        march.Flags &= ~Package.Flag.WeaponDrawn;
        // Not Interrupt.Combat: that makes this the package run in place of
        // combat, and the raiders marched through the fort without swinging.
        march.InterruptOverride = Package.Interrupt.None;
        mod.Packages.Add(march);
        Console.WriteLine($"Raid march {march.EditorID} radius {radius} template interrupt {travelSrc.InterruptOverride} flags {march.Flags}");
        return march;
    }
    static ConditionFloat NotInCombat()
    {
        return new ConditionFloat
        {
            CompareOperator = CompareOperator.EqualTo,
            ComparisonValue = 0,
            Data = new GetCombatStateConditionData()
        };
    }
    static void GiveRaidOrders(Npc npc, Package march, CombatStyle style, bool charge)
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
    static CombatStyle CopyStyle(uint id, string editorId, string sourceId)
    {
        var src = skyrim.CombatStyles.First(c => c.EditorID == sourceId);
        var style = src.DeepCopy();
        var keySetter = style.GetType().GetProperty("FormKey")?.GetSetMethod(true)
            ?? throw new InvalidOperationException("Combat style form key is not writable.");
        keySetter.Invoke(style, new object[] { new FormKey(mod.ModKey, id) });
        style.EditorID = editorId;
        return style;
    }
    static CombatStyle RaidArcherStyle()
    {
        var style = CopyStyle(0x942, "DW_RaidArcherStyle", "csHumanMissile");
        style.OffensiveMult = 1f;
        style.DefensiveMult = 0.2f;
        style.GroupOffensiveMult = 1f;
        style.EquipmentScoreMultMelee = 1f;
        style.EquipmentScoreMultRanged = 1.15f;
        style.AvoidThreatChance = 0f;
        // Close-range circle, fallback, and stalk stay on the vanilla style.
        // Zeroing them made the archer run in, then play a plain idle.
        mod.CombatStyles.Add(style);
        Console.WriteLine($"Raid archers {style.EditorID} offensive {style.OffensiveMult}");
        return style;
    }
    static CombatStyle RaidMeleeStyle()
    {
        var style = CopyStyle(0x95F, "DW_RaidMeleeStyle", "csHumanMeleeLvl1");
        style.OffensiveMult = 1f;
        style.DefensiveMult = 0.2f;
        style.GroupOffensiveMult = 1f;
        style.EquipmentScoreMultMelee = 2f;
        style.EquipmentScoreMultRanged = 0.15f;
        style.AvoidThreatChance = 0f;
        // StalkTime 0 on the close-range block is what froze them: they charged
        // in combat, reached the guards, and the style had no close action left.
        mod.CombatStyles.Add(style);
        Console.WriteLine($"Raid melee {style.EditorID} offensive {style.OffensiveMult}");
        return style;
    }
    static void ArmRaid(Npc npc, CombatStyle style, bool charge)
    {
        if (npc.Configuration == null)
        {
            throw new InvalidOperationException($"{npc.EditorID} has no configuration.");
        }
        npc.Configuration.TemplateFlags &= ~NpcConfiguration.TemplateFlag.AIData;
        // Short reach. A 5000 radius put the whole wave into combat on the road,
        // the march ended, and they had nothing to do but stand once they arrived.
        // The package closes the distance. Combat starts as they reach the walls.
        ushort attack = charge ? (ushort)1500 : (ushort)2400;
        npc.AIData = new AIData
        {
            Aggression = Aggression.VeryAggressive,
            Confidence = Confidence.Foolhardy,
            EnergyLevel = 50,
            Responsibility = Responsibility.AnyCrime,
            Assistance = Assistance.HelpsNobody,
            AggroRadiusBehavior = true,
            Warn = (ushort)(attack + 400),
            WarnOrAttack = attack,
            Attack = attack
        };
        npc.CombatStyle = new FormLinkNullable<ICombatStyleGetter>(style.FormKey);
        Console.WriteLine($"Raid AI {npc.EditorID} attack {attack}");
    }
    static void PlaceRaidRank(float depth, uint maleStart, uint femaleStart, bool melee, float ax, float ay, float dx, float dy, float px, float py, float farZ, FormList males, FormList females)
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
    static void PlaceRaidSpot(uint refId, Npc npc, float x, float y, float fallbackZ, FormList? list = null)
    {
        var cell = ExteriorCellAt(x, y) ?? throw new InvalidOperationException($"No cell for raid ref {refId:X} at {x:0},{y:0}.");
        PlaceRaid(refId, npc, cell, new P3Float(x, y, GroundZ(cell, x, y, fallbackZ) + 64f), list);
    }
    static void PlaceRaid(uint refId, Npc npc, ICellGetter cell, P3Float pos, FormList? list = null)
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
    static ICellGetter? ExteriorCellAt(float x, float y)
    {
        exteriorByGrid ??= BuildExteriorGrid();
        int cx = (int)Math.Floor(x / 4096.0);
        int cy = (int)Math.Floor(y / 4096.0);
        return exteriorByGrid.TryGetValue((cx, cy), out var cell) ? cell : null;
    }
    static Dictionary<(int X, int Y), ICellGetter> BuildExteriorGrid()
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
    static float GroundZ(ICellGetter cell, float x, float y, float fallback)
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
    static float[,] DecodeRaidHeights(ILandscapeVertexHeightMapGetter map)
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
    static float SampleRaidHeight(float[,] heights, float fx, float fy)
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
}
