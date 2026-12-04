Scriptname DW_FateSlay extends TopicInfo Hidden

Function Fragment_0(ObjectReference akSpeakerRef)
	Actor akSpeaker = akSpeakerRef as Actor
	Quest owning = GetOwningQuest()
	if !owning
		return
	endif
	DW_MainController controller = owning as DW_MainController
	if controller
		controller.ChooseSlay(akSpeaker)
	else
		Debug.Trace("[DW] slay dialogue has no controller.")
	endif
EndFunction
