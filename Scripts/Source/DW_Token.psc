Scriptname DW_Token extends ObjectReference

Event OnEquipped(Actor akActor)
	if !akActor || akActor == Game.GetPlayer()
		return
	endif
	FormList bearers = Bearers()
	if bearers && bearers.Find(akActor) < 0
		bearers.AddForm(akActor)
	endif
EndEvent

Event OnUnequipped(Actor akActor)
	if !akActor
		return
	endif
	FormList bearers = Bearers()
	if bearers
		bearers.RemoveAddedForm(akActor)
	endif
EndEvent

FormList Function Bearers()
	return Game.GetFormFromFile(0x000008B3, "DynamicWarlords.esp") as FormList
EndFunction
