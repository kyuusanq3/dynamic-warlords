Scriptname DW_ContractEffect extends ActiveMagicEffect

DW_MainController Property Controller Auto
int Property Kind Auto

Event OnEffectStart(Actor akTarget, Actor akCaster)
	if akTarget != Game.GetPlayer() || !Controller
		return
	endif
	Controller.PlaceContract(Kind)
EndEvent
