Scriptname DW_MCM extends SKI_ConfigBase
{
    SkyUI menu for Dynamic Warlords.
    Difficulty and the female-warlord toggle are stored on DW_MainController
    so they save with the quest. Sworn Warlords lists living oath-bearers in
    the left column and the selected warlord in the right column.
}

DW_MainController Property Controller Auto

int femalesOnlyId = -1
int strengthId = -1
int randomNameId = -1
int nameId = -1
int appearanceId = -1
int noneId = -1
int swornMarkersId = -1
int postMarkersId = -1
int swornEssentialId = -1
int[] listIds
Actor[] listActors
int listCount = 0
Actor editing
Actor pendingLooks
bool looksBusy = false
bool configOpen = false

Event OnConfigInit()
	ModName = "Dynamic Warlords"
	BuildPages()
	listIds = new int[16]
	listActors = new Actor[16]
EndEvent

Event OnConfigOpen()
	; SkyUI calls OnConfigInit once and then saves Pages with the quest.
	; A game that first opened the Garrison-only menu keeps that one name
	; until this rebuilds the list, which happens before the names are drawn.
	configOpen = true
	BuildPages()
EndEvent

Event OnConfigClose()
	configOpen = false
EndEvent

Function BuildPages()
	Pages = new string[2]
	Pages[0] = "Garrison"
	Pages[1] = "Sworn Warlords"
EndFunction

Event OnPageReset(string page)
	femalesOnlyId = -1
	strengthId = -1
	randomNameId = -1
	nameId = -1
	appearanceId = -1
	noneId = -1
	swornMarkersId = -1
	postMarkersId = -1
	swornEssentialId = -1
	listCount = 0
	if page == ""
		return
	endif
	if !listIds || listIds.Length < 16
		listIds = new int[16]
		listActors = new Actor[16]
	endif
	SetCursorFillMode(TOP_TO_BOTTOM)
	if page == "Garrison"
		DrawGarrison()
	elseif page == "Sworn Warlords" || page == "Sworn"
		DrawSworn()
	endif
EndEvent

Function DrawGarrison()
	bool females = true
	float strength = 100.0
	if Controller
		females = Controller.FemalesOnly
		strength = Controller.GetCombatScale() * 100.0
	endif
	AddHeaderOption("Garrison")
	femalesOnlyId = AddToggleOption("Female warlord", females)
	bool posts = false
	if Controller
		posts = Controller.PostMarkers
	endif
	postMarkersId = AddToggleOption("Hiring post markers", posts)
	AddHeaderOption("Combat")
	strengthId = AddSliderOption("Difficulty", strength, "{0}%")
EndFunction

Function DrawSworn()
	int n = 0
	if Controller
		n = Controller.ListSworn()
	endif
	int shown = n
	if shown > 16
		shown = 16
	endif
	int i = 0
	while i < shown
		listActors[i] = Controller.ListedSworn(i)
		i += 1
	endwhile
	listCount = shown
	if editing && (!Controller || editing.IsDead() || !Controller.IsSwornActor(editing) || !InList(editing))
		editing = None
	endif
	if !editing && shown > 0
		editing = listActors[0]
	endif

	; TOP_TO_BOTTOM steps by 2, so position 0 fills the left column
	; and position 1 fills the right.
	SetCursorPosition(0)
	bool markers = false
	bool essential = false
	if Controller
		markers = Controller.SwornMarkers
		essential = Controller.SwornEssential
	endif
	AddHeaderOption("Settings")
	swornMarkersId = AddToggleOption("Quest markers", markers)
	swornEssentialId = AddToggleOption("Essential (can't die)", essential)
	AddHeaderOption("Warlords (" + n + ")")
	if shown < 1
		noneId = AddTextOption("None", "Spare one")
	else
		string mark = "View"
		i = 0
		while i < shown
			mark = "View"
			if listActors[i] == editing
				mark = "Selected"
			endif
			listIds[i] = AddTextOption(SwornLabel(listActors[i]), mark)
			i += 1
		endwhile
	endif

	SetCursorPosition(1)
	DrawSwornDetail()
EndFunction

Function DrawSwornDetail()
	if !editing
		AddHeaderOption("Details")
		AddTextOption("No warlord", "Spare one")
		return
	endif
	AddHeaderOption(SwornLabel(editing))
	AddTextOption("Race", RaceLabel(editing))
	AddTextOption("Sex", SexLabel(editing))
	randomNameId = AddTextOption("Random name", "Roll")
	string current = ""
	if editing
		current = editing.GetDisplayName()
	endif
	nameId = AddInputOption("Set name", current)
	string roll = "Randomize"
	if looksBusy
		roll = "Close menu"
	endif
	appearanceId = AddTextOption("Appearance", roll)
EndFunction

bool Function InList(Actor who)
	int i = 0
	while i < listCount
		if listActors[i] == who
			return true
		endif
		i += 1
	endwhile
	return false
EndFunction

string Function SwornLabel(Actor who)
	if !who
		return "Unnamed warlord"
	endif
	string name = who.GetDisplayName()
	if name == ""
		return "Unnamed warlord"
	endif
	return name
EndFunction

string Function RaceLabel(Actor who)
	if !who
		return ""
	endif
	Race body = who.GetRace()
	if !body
		return ""
	endif
	string name = body.GetName()
	if name == ""
		return "Unknown"
	endif
	return name
EndFunction

string Function SexLabel(Actor who)
	if !who
		return ""
	endif
	ActorBase base = who.GetActorBase()
	if base && base.GetSex() == 1
		return "Female"
	endif
	return "Male"
EndFunction

Event OnOptionSelect(int option)
	if option == femalesOnlyId && Controller
		Controller.SetFemalesOnly(!Controller.FemalesOnly)
		SetToggleOptionValue(option, Controller.FemalesOnly)
		return
	endif
	if option == swornMarkersId && Controller
		Controller.SetSwornMarkers(!Controller.SwornMarkers)
		SetToggleOptionValue(option, Controller.SwornMarkers)
		return
	endif
	if option == postMarkersId && Controller
		Controller.SetPostMarkers(!Controller.PostMarkers)
		SetToggleOptionValue(option, Controller.PostMarkers)
		return
	endif
	if option == swornEssentialId && Controller
		Controller.SetSwornEssential(!Controller.SwornEssential)
		SetToggleOptionValue(option, Controller.SwornEssential)
		return
	endif
	if option == randomNameId && Controller && editing
		if Controller.RandomizeSwornName(editing)
			ForcePageReset()
		endif
		return
	endif
	if option == appearanceId && Controller && editing && !looksBusy
		; The journal does not run this script while it is open, so the new
		; face is applied on the update that fires after the menu closes.
		pendingLooks = editing
		looksBusy = true
		SetTextOptionValue(appearanceId, "Close menu")
		Debug.Notification("Close the menu. The new face is applied when it closes.")
		RegisterForSingleUpdate(0.1)
		return
	endif
	int i = 0
	while i < listCount
		if option == listIds[i]
			editing = listActors[i]
			ForcePageReset()
			return
		endif
		i += 1
	endwhile
EndEvent

Event OnUpdate()
	if !looksBusy
		return
	endif
	Actor who = pendingLooks
	pendingLooks = None
	Actor next = None
	if Controller && who
		next = Controller.RandomizeSwornAppearance(who)
	endif
	if next
		if !editing || editing == who
			editing = next
		endif
	elseif editing == who
		editing = None
	endif
	looksBusy = false
	if configOpen
		ForcePageReset()
	endif
EndEvent

Event OnOptionHighlight(int option)
	if option == femalesOnlyId
		SetInfoText("On: the boss is a woman of a non-beast race. Her fighters are always a mix of gender and race. Off: the boss is mixed too. Applies to the next warlord.")
	elseif option == swornMarkersId
		SetInfoText("On: sworn warlords you summon during the hunt show a compass marker. Off (default): no marker on sworn warlords.")
	elseif option == postMarkersId
		SetInfoText("On: hiring posts you have placed show a compass marker. Off (default): no marker on hiring posts.")
	elseif option == swornEssentialId
		SetInfoText("On: sworn warlords are essential and will not die. Off (default): sworn warlords can be killed. Applies to all current sworn warlords.")
	elseif option == strengthId
		SetInfoText("Health and damage of spawned fighters and the enemy warlord, as a percent of normal. Skyrim's difficulty still applies on top: it changes the damage you deal and take, and their health also rises and falls with that setting. 100% on Adept is the normal garrison.")
	elseif option == randomNameId
		SetInfoText("Rolls a new name that no living warlord is using.")
	elseif option == nameId
		SetInfoText("Type a name. It is kept when no other living warlord already has it.")
	elseif option == appearanceId
		SetInfoText("Click this, then close the journal. The new face and hair are applied when the menu closes. High Poly Head, The Eyes of Beauty, KS Hairdos, and Apachii are used when those mods are installed.")
	elseif option == noneId
		SetInfoText("Plant your banner, then spare a beaten warlord. She swears and stands with the others.")
	elseif ListOption(option)
		SetInfoText("Show this warlord on the right. Click another name to switch.")
	endif
EndEvent

bool Function ListOption(int option)
	int i = 0
	while i < listCount
		if option == listIds[i]
			return true
		endif
		i += 1
	endwhile
	return false
EndFunction

Event OnOptionSliderOpen(int option)
	if option != strengthId
		return
	endif
	float start = 100.0
	if Controller
		start = Controller.GetCombatScale() * 100.0
	endif
	SetSliderDialogStartValue(start)
	SetSliderDialogDefaultValue(100.0)
	SetSliderDialogRange(25.0, 300.0)
	SetSliderDialogInterval(5.0)
EndEvent

Event OnOptionSliderAccept(int option, float value)
	if option != strengthId || !Controller
		return
	endif
	Controller.SetCombatScale(value / 100.0)
	SetSliderOptionValue(option, Controller.GetCombatScale() * 100.0, "{0}%")
EndEvent

Event OnOptionInputOpen(int option)
	if option != nameId
		return
	endif
	string current = ""
	if editing
		current = editing.GetDisplayName()
	endif
	SetInputDialogStartText(current)
EndEvent

Event OnOptionInputAccept(int option, string text)
	if option != nameId || !Controller || !editing
		return
	endif
	if Controller.RenameSworn(editing, text)
		ForcePageReset()
	endif
EndEvent
