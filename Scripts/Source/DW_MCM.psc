Scriptname DW_MCM extends SKI_ConfigBase
{
    SkyUI menu for Dynamic Warlords.
    The toggle is stored on DW_MainController so it saves with the quest.
}

DW_MainController Property Controller Auto

int femalesOnlyId = -1

Event OnConfigInit()
	ModName = "Dynamic Warlords"
	Pages = new string[1]
	Pages[0] = "Garrison"
EndEvent

Event OnPageReset(string page)
	femalesOnlyId = -1
	if page == ""
		return
	endif
	bool females = true
	if Controller
		females = Controller.FemalesOnly
	endif
	SetCursorFillMode(TOP_TO_BOTTOM)
	AddHeaderOption("Garrison")
	femalesOnlyId = AddToggleOption("Female warlord", females)
EndEvent

Event OnOptionSelect(int option)
	if option == femalesOnlyId && Controller
		Controller.SetFemalesOnly(!Controller.FemalesOnly)
		SetToggleOptionValue(option, Controller.FemalesOnly)
	endif
EndEvent

Event OnOptionHighlight(int option)
	if option == femalesOnlyId
		SetInfoText("On: the boss is a woman of a non-beast race. Her fighters are always a mix of gender and race. Off: the boss is mixed too. Applies to the next warlord.")
	endif
EndEvent
