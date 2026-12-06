Scriptname DW_GuardActor extends Actor
{Stops a hired guard from turning on a follower, a sworn warlord, or the ally.}

DW_MainController Property Controller Auto

Event OnInit()
	IgnoreFriendlyHits(true)
EndEvent

Event OnCombatStateChanged(Actor akTarget, int aeCombatState)
	if aeCombatState == 0 || !akTarget || !Controller
		return
	endif
	if Controller.IsFriendlyToFort(akTarget)
		BreakOff(akTarget)
	endif
EndEvent

Event OnHit(ObjectReference akAggressor, Form akSource, Projectile akProjectile, bool abPowerAttack, bool abSneakAttack, bool abBashAttack, bool abHitBlocked)
	Actor who = akAggressor as Actor
	if who && Controller && Controller.IsFriendlyToFort(who)
		BreakOff(who)
	endif
EndEvent

Function BreakOff(Actor other)
	if !other
		return
	endif
	Actor foe = GetCombatTarget()
	bool aiming = foe == other || other.GetCombatTarget() == self
	if GetRelationshipRank(other) < 3
		SetRelationshipRank(other, 3)
	endif
	if other.GetRelationshipRank(self) < 3
		other.SetRelationshipRank(self, 3)
	endif
	; A stray hit while they are fighting a raider must not drop that fight.
	if !aiming
		return
	endif
	if foe == other
		StopCombat()
		StopCombatAlarm()
	endif
	if other.GetCombatTarget() == self
		other.StopCombat()
		other.StopCombatAlarm()
	endif
	EvaluatePackage()
	Debug.Trace("[DW] guard stood down from " + other.GetDisplayName())
EndFunction
