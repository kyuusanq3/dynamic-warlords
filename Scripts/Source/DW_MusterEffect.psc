Scriptname DW_MusterEffect extends ActiveMagicEffect

DW_MainController Property Controller Auto

Event OnEffectStart(Actor akTarget, Actor akCaster)
	RegisterForSingleUpdate(1.0)
EndEvent

Event OnUpdate()
	if !Controller
		return
	endif
	Actor who = GetTargetActor()
	if who && !who.IsDead()
		Controller.PursueBoss(who)
	endif
	RegisterForSingleUpdate(2.0)
EndEvent
