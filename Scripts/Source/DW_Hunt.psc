Scriptname DW_Hunt extends Quest
{
    Kill-quest for the warlord currently holding the fort.
    DW_MainController starts this when the player reaches the fort. The
    Warlord alias is the compass marker. Stopping the quest on death lets the
    next occupation start it again.
}

DW_MainController Property Controller Auto
ReferenceAlias Property WarlordAlias Auto

bool Function Begin()
	if !Controller
		Debug.Notification("DW: hunt has no controller.")
		Debug.Trace("[DW] hunt Begin, controller missing.")
		return false
	endif
	Actor boss = Controller.GetLiveBoss()
	if !boss || boss.IsDead()
		return false
	endif
	if !IsRunning()
		if !Start()
			Reset()
			if !Start()
				Debug.Notification("DW: hunt quest did not start.")
				Debug.Trace("[DW] hunt Start failed.")
				return false
			endif
		endif
	endif
	return Show()
EndFunction

bool Function Show()
	if !Controller || !WarlordAlias
		Debug.Notification("DW: warlord marker missing.")
		Debug.Trace("[DW] hunt Show, alias or controller missing.")
		return false
	endif
	Actor boss = Controller.GetLiveBoss()
	if !boss || boss.IsDead()
		return false
	endif
	string name = Controller.GetBossName()
	WarlordAlias.ForceRefTo(boss)
	SetObjectiveCompleted(10, false)
	SetObjectiveDisplayed(10, true, true)
	SetActive(true)
	Debug.Notification("Defeat " + name + ".")
	Debug.Trace("[DW] objective displayed for " + name)
	return true
EndFunction

bool Function MarkSummoned(Actor who)
	if !who
		return false
	endif
	if !IsRunning()
		if !Start()
			Reset()
			if !Start()
				return false
			endif
		endif
	endif
	if !GetAlias(1) && !RestartForMuster()
		return false
	endif
	int empty = -1
	int i = 1
	while i <= 8
		ReferenceAlias slot = GetAlias(i) as ReferenceAlias
		if slot
			Actor filled = slot.GetActorReference()
			if filled == who
				return false
			endif
			if !filled && empty < 0
				empty = i
			endif
		endif
		i += 1
	endwhile
	if empty < 0
		return false
	endif
	ReferenceAlias dest = GetAlias(empty) as ReferenceAlias
	if !dest
		return false
	endif
	dest.ForceRefTo(who)
	SetObjectiveCompleted(20, false)
	if Controller && Controller.SwornMarkers
		SetObjectiveDisplayed(20, true, false)
	endif
	return true
EndFunction

Function RefreshSwornMarkers(bool on)
	if !IsRunning()
		return
	endif
	if on
		int i = 1
		while i <= 8
			ReferenceAlias slot = GetAlias(i) as ReferenceAlias
			if slot && slot.GetActorReference()
				SetObjectiveCompleted(20, false)
				SetObjectiveDisplayed(20, true, false)
				return
			endif
			i += 1
		endwhile
	else
		SetObjectiveDisplayed(20, false, false)
	endif
EndFunction

Function ClearSummoned()
	int i = 1
	while i <= 8
		ReferenceAlias slot = GetAlias(i) as ReferenceAlias
		if slot
			slot.Clear()
		endif
		i += 1
	endwhile
	if IsRunning()
		SetObjectiveDisplayed(20, false, false)
		SetObjectiveCompleted(20, false)
	endif
EndFunction

bool Function RestartForMuster()
	Actor boss = None
	if WarlordAlias
		boss = WarlordAlias.GetActorReference()
	endif
	bool showed = IsObjectiveDisplayed(10)
	Reset()
	if !Start()
		return false
	endif
	if boss && WarlordAlias
		WarlordAlias.ForceRefTo(boss)
	endif
	if showed
		SetObjectiveCompleted(10, false)
		SetObjectiveDisplayed(10, true, false)
	endif
	return GetAlias(1) != None
EndFunction

Function RetargetSummon(Actor from, Actor to)
	if !from || !to
		return
	endif
	int i = 1
	while i <= 8
		ReferenceAlias slot = GetAlias(i) as ReferenceAlias
		if slot && slot.GetActorReference() == from
			slot.ForceRefTo(to)
		endif
		i += 1
	endwhile
EndFunction

Function Finish()
	if !IsRunning()
		return
	endif
	ClearSummoned()
	SetObjectiveCompleted(10, true)
	SetObjectiveDisplayed(10, false, true)
	if WarlordAlias
		WarlordAlias.Clear()
	endif
	Stop()
EndFunction
