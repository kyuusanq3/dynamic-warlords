Scriptname DW_PlayerAlias extends ReferenceAlias
{
    Player alias for Dynamic Warlords.
    Forwards reload + location-change events to DW_MainController, which lives
    on the owning quest. Quest scripts do not receive OnPlayerLoadGame /
    OnLocationChange themselves.
}

Event OnInit()
	; Quest OnInit does not run again on a save that already started this quest.
	; Binding the alias script is what wakes the loop up on that save.
	ObjectReference filled = GetReference()
	if filled
		Debug.Notification("DW: player alias filled.")
		Debug.Trace("[DW] Player alias OnInit, reference filled.")
	else
		Debug.Notification("DW: player alias EMPTY.")
		Debug.Trace("[DW] Player alias OnInit, reference is none.")
	endif
	DW_MainController controller = GetOwningQuest() as DW_MainController
	if controller
		controller.OnGameReload()
	else
		Debug.Notification("DW: alias has no controller.")
		Debug.Trace("[DW] Player alias OnInit, owning quest cast failed.")
	endif
EndEvent

Event OnPlayerLoadGame()
	DW_MainController controller = GetOwningQuest() as DW_MainController
	if controller
		controller.OnGameReload()
	endif
EndEvent

Event OnLocationChange(Location akOldLoc, Location akNewLoc)
	DW_MainController controller = GetOwningQuest() as DW_MainController
	if controller
		controller.OnPlayerLocationChange(akOldLoc, akNewLoc)
	endif
EndEvent

Event OnCombatStateChanged(Actor akTarget, int aeCombatState)
	DW_MainController controller = GetOwningQuest() as DW_MainController
	if !controller
		return
	endif
	controller.RefreshFriendFactions()
	if aeCombatState == 0
		controller.SheathIdleGuards()
		return
	endif
	if !akTarget
		return
	endif
	controller.MarkPlayerEnemy(akTarget)
EndEvent
