# Working on Dynamic Warlords

These rules apply to every bug fix and every new feature.

## Take the simpler route

- Find the root cause before writing a fix. Say it in one or two sentences. If you cannot, keep reading code and logs.
- Prefer removing a moving part over adding one. A fix that deletes code beats a fix that adds a guard.
- Pick the design with the fewest states and the fewest things that can be half-done. Fresh objects are simpler than reused ones. One owner for a piece of state is simpler than several.
- Follow how vanilla Skyrim does the same job before inventing a pattern. Example: spawn a warband with `PlaceActorAtMe` and delete it afterwards, as dragon attacks and civil war skirmishes do.

## Fewer failure points

- Every extra step, wait, retry, or cross-tick task is another way to fail. Count them and keep the count low.
- Do not split one action across controller ticks unless it truly cannot finish in one.
- Do not keep persistent actors alive between events just to reuse them. Corpses, loaded cells, and HDT-SMP make reuse fragile.
- Show a notification or set a "started" flag only after the thing it announces has actually happened.
- Only call `StartCombat` on a foe in the same cell and in reach (about 1800 units). A distant target cancels the walk package and leaves the actor standing idle.

## No band-aids

A band-aid hides a symptom and leaves the cause in place. Treat these as signs you are writing one:

- A new helper whose only job is to clean up after another part of the code (`Stow...`, `Fill...Gaps`, `...Busy`, retry loops).
- A guard that skips work "for now" when some edge case shows up, with no change to what creates that edge case.
- A second fix stacked on code that was itself a fix.
- A fallback path that only exists because the main path is unreliable.

When you notice one, step back and change the design so the case cannot happen. If a band-aid is truly unavoidable (an engine limit, for example), say why in the code and tell the user.

## Before you finish

- Remove code your change made unused. Do not leave dead helpers behind.
- Keep script properties that old saves already store, even if nothing writes them any more. Note that they are legacy.
- Compile with `compile.ps1`, rebuild the plugin when records changed, and install with `install.ps1`.
- In the summary, say what root cause you fixed and what you removed, not only what you added.
