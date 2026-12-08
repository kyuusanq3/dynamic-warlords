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
