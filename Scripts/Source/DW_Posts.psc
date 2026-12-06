Scriptname DW_Posts extends Quest
{Twelve alias slots. A displayed objective marks every filled post.}

DW_MainController Property Controller Auto

bool Function Register(ObjectReference post)
	if !post
		return false
	endif
	if !IsRunning()
		if !Start()
			return false
		endif
	endif
	int i = 0
	while i < 12
		ReferenceAlias slot = GetAlias(i) as ReferenceAlias
		if slot && slot.GetReference() == post
			ShowIfWanted()
			return true
		endif
		i += 1
	endwhile
	i = 0
	while i < 12
		ReferenceAlias slot = GetAlias(i) as ReferenceAlias
		if slot && !slot.GetReference()
			slot.ForceRefTo(post)
			ShowIfWanted()
			return true
		endif
		i += 1
	endwhile
	return false
EndFunction

Function Unregister(ObjectReference post)
	if !IsRunning()
		return
	endif
	bool any = false
	int i = 0
	while i < 12
		ReferenceAlias slot = GetAlias(i) as ReferenceAlias
		if slot
			if post && slot.GetReference() == post
				slot.Clear()
			elseif slot.GetReference()
				any = true
			endif
		endif
		i += 1
	endwhile
	if !any
		SetObjectiveDisplayed(10, false, false)
	endif
EndFunction

Function RefreshMarkers(bool on)
	if !IsRunning()
		return
	endif
	if !on
		SetObjectiveDisplayed(10, false, false)
		return
	endif
	int i = 0
	while i < 12
		ReferenceAlias slot = GetAlias(i) as ReferenceAlias
		if slot && slot.GetReference()
			SetObjectiveDisplayed(10, true, false)
			return
		endif
		i += 1
	endwhile
	SetObjectiveDisplayed(10, false, false)
EndFunction

Function ShowIfWanted()
	if Controller && Controller.PostMarkers
		SetObjectiveDisplayed(10, true, false)
	endif
EndFunction
