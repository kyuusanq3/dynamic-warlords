Scriptname DW_BossActor extends Actor
{
    On the warlord bases. Bleedout and activation are forwarded to the controller,
    which decides servitude, alliance, or execution.
}

DW_MainController Property Controller Auto

Event OnEnterBleedout()
	if Controller
		Controller.OnBossDown(self)
	endif
EndEvent

Event OnActivate(ObjectReference akActionRef)
	if akActionRef == Game.GetPlayer() && Controller
		Controller.OnBossActivate(self)
	endif
EndEvent
