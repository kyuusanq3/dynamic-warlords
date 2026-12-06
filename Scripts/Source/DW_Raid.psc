Scriptname DW_Raid extends Quest
{
    Kill-quest for the warlord marching on an allied fort.
    DW_MainController starts this when the raid rises. The Raider alias is
    the compass marker. Beating them completes it, then the fate menu opens.
}

DW_MainController Property Controller Auto
ReferenceAlias Property RaiderAlias Auto

bool Function Begin()
	if !Controller
		Debug.Notification("DW: raid quest has no controller.")
		Debug.Trace("[DW] raid Begin, controller missing.")
		return false
	endif
	Actor boss = Controller.GetRaidBoss()
	if !boss || boss.IsDead() || boss.IsDisabled()
		return false
	endif
	if !IsRunning()
		if !Start()
			Reset()
			if !Start()
				Debug.Notification("DW: raid quest did not start.")
				Debug.Trace("[DW] raid Start failed.")
				return false
			endif
		endif
	endif
	return Show()
EndFunction

bool Function Show()
	if !Controller || !RaiderAlias
		Debug.Notification("DW: raider marker missing.")
		Debug.Trace("[DW] raid Show, alias or controller missing.")
		return false
	endif
	Actor boss = Controller.GetRaidBoss()
	if !boss || boss.IsDead() || boss.IsDisabled()
		return false
	endif
	RaiderAlias.ForceRefTo(boss)
	SetObjectiveCompleted(10, false)
	SetObjectiveDisplayed(10, true, true)
	SetActive(true)
	Debug.Trace("[DW] raid objective displayed for " + Controller.GetRaidBossName())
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
	if RaiderAlias
		boss = RaiderAlias.GetActorReference()
	endif
	bool showed = IsObjectiveDisplayed(10)
	Reset()
	if !Start()
		return false
	endif
	if boss && RaiderAlias
		RaiderAlias.ForceRefTo(boss)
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
	if RaiderAlias
		RaiderAlias.Clear()
	endif
	Stop()
EndFunction

Function Abort()
	if !IsRunning()
		return
	endif
	ClearSummoned()
	SetObjectiveDisplayed(10, false, false)
	SetObjectiveCompleted(10, false)
	if RaiderAlias
		RaiderAlias.Clear()
	endif
	Stop()
EndFunction
