Scriptname DW_FateChoice extends TopicInfo Hidden

int Property Choice Auto
{1 servitude, 2 alliance, 3 slay. The same fragment serves the fort boss and the raid boss.}

Function Fragment_0(ObjectReference akSpeakerRef)
	Actor akSpeaker = akSpeakerRef as Actor
	Quest owning = GetOwningQuest()
	if !owning
		return
	endif
	DW_MainController controller = owning as DW_MainController
	if controller
		controller.ChooseFate(akSpeaker, Choice)
	else
		Debug.Trace("[DW] fate dialogue has no controller.")
	endif
EndFunction
