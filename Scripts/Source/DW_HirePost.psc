Scriptname DW_HirePost extends ObjectReference
{A placed contract. Activate it to hire, dismiss, or pack the post up.}

int Property Kind Auto
int Property Cap Auto
int Property HireCost Auto
ActorBase Property GuardBase Auto
Potion Property Contract Auto
DW_MainController Property Controller Auto
Keyword Property LinkKeyword Auto

Actor[] guards
bool packed = false
bool watching = false

Event OnInit()
	guards = new Actor[5]
EndEvent

Event OnCellAttach()
	watching = true
	RegisterForSingleUpdate(30.0)
EndEvent

Event OnCellDetach()
	watching = false
EndEvent

Event OnUpdate()
	if packed || !watching
		return
	endif
	if !guards
		guards = new Actor[5]
	endif
	Prune()
	Leash()
	RegisterForSingleUpdate(30.0)
EndEvent

Event OnActivate(ObjectReference akActionRef)
	if packed || akActionRef != Game.GetPlayer()
		return
	endif
	if !Controller
		return
	endif
	Message menu = Controller.HirePostMenu()
	if !menu
		return
	endif
	if !guards
		guards = new Actor[5]
	endif
	Prune()
	int count = LivingCount()
	int choice = menu.Show(count as float, Cap as float, HireCost as float)
	if choice == 0
		HireOne()
	elseif choice == 1
		DismissAll()
	elseif choice == 2
		PackUp()
	endif
EndEvent

Function HireOne()
	int count = LivingCount()
	if count >= Cap
		Debug.Notification("This post is fully hired.")
		return
	endif
	Actor player = Game.GetPlayer()
	MiscObject gold = None
	if Controller
		gold = Controller.GoldItem()
	endif
	if !player || !gold || !GuardBase
		return
	endif
	if player.GetItemCount(gold) < HireCost
		Debug.Notification("You need " + HireCost + " gold.")
		return
	endif
	player.RemoveItem(gold, HireCost, false, None)
	Actor guard = PlaceAtMe(GuardBase, 1, true, false) as Actor
	if !guard
		player.AddItem(gold, HireCost, true)
		return
	endif
	if LinkKeyword
		PO3_SKSEFunctions.SetLinkedRef(guard, self, LinkKeyword)
	else
		PO3_SKSEFunctions.SetLinkedRef(guard, self)
	endif
	guard.EvaluatePackage()
	int slot = FreeSlot()
	if slot < 0
		guard.Disable()
		guard.Delete()
		player.AddItem(gold, HireCost, true)
		Debug.Notification("This post cannot take another guard.")
		return
	endif
	guards[slot] = guard
	Debug.Notification("A guard takes the post.")
EndFunction

Function DismissAll()
	if !guards
		return
	endif
	int i = 0
	while i < guards.Length
		Actor who = guards[i]
		if who
			who.Disable()
			who.Delete()
		endif
		guards[i] = None
		i += 1
	endwhile
EndFunction

Function PackUp()
	packed = true
	watching = false
	DismissAll()
	Actor player = Game.GetPlayer()
	if player && Contract
		player.AddItem(Contract, 1, false)
	endif
	if Controller
		Controller.UnregisterPost(self)
	endif
	Disable()
	Delete()
EndFunction

Function Prune()
	int i = 0
	while i < guards.Length
		Actor who = guards[i]
		if who && (who.IsDead() || who.IsDisabled())
			guards[i] = None
		endif
		i += 1
	endwhile
EndFunction

Function Leash()
	int i = 0
	while i < guards.Length
		Actor who = guards[i]
		if who && !who.IsDead() && !who.IsDisabled() && !who.IsInCombat()
			if who.GetDistance(self) > 1500.0
				who.MoveTo(self)
			endif
		endif
		i += 1
	endwhile
EndFunction

int Function LivingCount()
	if !guards
		return 0
	endif
	int count = 0
	int i = 0
	while i < guards.Length
		Actor who = guards[i]
		if who && !who.IsDead() && !who.IsDisabled()
			count += 1
		endif
		i += 1
	endwhile
	return count
EndFunction

int Function FreeSlot()
	int i = 0
	while i < guards.Length
		if !guards[i]
			return i
		endif
		i += 1
	endwhile
	return -1
EndFunction
