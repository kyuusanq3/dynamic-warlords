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
	if WarlordAlias
		WarlordAlias.Clear()
	endif
	Stop()
EndFunction
