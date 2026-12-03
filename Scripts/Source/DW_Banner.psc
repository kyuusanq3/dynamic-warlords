Scriptname DW_Banner extends ActiveMagicEffect

DW_MainController Property Controller Auto

Event OnEffectStart(Actor akTarget, Actor akCaster)
	if akTarget != Game.GetPlayer() || !Controller
		return
	endif
	Controller.ToggleBanner()
EndEvent
