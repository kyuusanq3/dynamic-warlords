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

Event OnCombatStateChanged(Actor akTarget, int aeCombatState)
	if aeCombatState == 0 || !akTarget || !AlliedNow()
		return
	endif
	Controller.ReleaseIfFriend(self, akTarget)
EndEvent

Event OnHit(ObjectReference akAggressor, Form akSource, Projectile akProjectile, bool abPowerAttack, bool abSneakAttack, bool abBashAttack, bool abHitBlocked)
	Actor who = akAggressor as Actor
	if who && AlliedNow()
		Controller.ReleaseIfFriend(self, who)
	endif
EndEvent

bool Function AlliedNow()
	if !Controller
		return false
	endif
	Faction allies = Controller.AllyFaction()
	if !allies
		return false
	endif
	return GetFactionRank(allies) >= 0
EndFunction
