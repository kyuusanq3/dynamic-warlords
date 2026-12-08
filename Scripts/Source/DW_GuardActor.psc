Scriptname DW_GuardActor extends Actor
{Stands down from anyone the player is not hostile to. Hired guards and sworn warlords both use this.}

DW_MainController Property Controller Auto

Event OnInit()
	IgnoreFriendlyHits(true)
EndEvent

Event OnCombatStateChanged(Actor akTarget, int aeCombatState)
	if aeCombatState == 0 || !akTarget || !Controller
		return
	endif
	Controller.ReleaseIfFriend(self, akTarget)
EndEvent

Event OnHit(ObjectReference akAggressor, Form akSource, Projectile akProjectile, bool abPowerAttack, bool abSneakAttack, bool abBashAttack, bool abHitBlocked)
	Actor who = akAggressor as Actor
	if who && Controller
		Controller.ReleaseIfFriend(self, who)
	endif
EndEvent
