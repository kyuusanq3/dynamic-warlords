Scriptname DW_MainController extends DW_Watch
{Quest events for the fort loop. The work itself is on the parent scripts.}

bool helloShown
bool watchNotified
bool pollNoted
int heartbeat
bool ticking
float tickStarted

Event OnInit()
	SettleBanner()
	AdoptBearers()
	GrantCallKit()
	EnforceOneWarlord()
	ScrubBeastRaces()
	if !helloShown
		Debug.Notification("Plant your banner.")
		Debug.Trace("[DW] OnInit: controller started.")
		helloShown = true
	endif
	StartPoll()
	Note("quest init. " + StatusText())
	Tick()
EndEvent

Function OnGameReload()
	SettleBanner()
	AdoptBearers()
	GrantCallKit()
	EnforceOneWarlord()
	ScrubBeastRaces()
	RunPendingFate()
	RecoverOccupation()
	GetCombatScale()
	NoteDifficulty()
	Debug.Trace("[DW] OnGameReload.")
	StartPoll()
	if !watchNotified
		watchNotified = true
		Note("alias awake. " + StatusText())
	endif
	Tick()
EndFunction

Function OnPlayerLocationChange(Location akOldLoc, Location akNewLoc)
	StartPoll()
	SettleBanner()
	Note("moved to " + LocName(akNewLoc) + ". " + StatusText())
	Tick()
	PromoteEscort()
EndFunction

Function StartPoll()
	UnregisterForUpdate()
	UnregisterForUpdateGameTime()
	RegisterForSingleUpdate(5.0)
EndFunction

Event OnUpdateGameTime()
	Tick()
	StartPoll()
EndEvent

Event OnUpdate()
	; Registered first: a tick that stalls must not end the poll.
	RegisterForSingleUpdate(5.0)
	float now = Utility.GetCurrentRealTime()
	if ticking && now >= tickStarted && now - tickStarted < 180.0
		return
	endif
	ticking = true
	tickStarted = now
	RunPendingFate()
	NoteDifficulty()
	if !pollNoted
		pollNoted = true
		Note("poll running. " + StatusText())
	endif
	heartbeat += 1
	if heartbeat >= 12
		heartbeat = 0
		Debug.Trace("[DW] heartbeat " + StatusText() + " raidSpawned=" + raidSpawned + " raidInHours=" + ((raidAtGameTime - Utility.GetCurrentGameTime()) * 24.0))
		if plantedBanner && !bannerCarried
			FormList marching = ActiveMuster()
			if !marching || marching.GetSize() < 1
				GatherHome()
			endif
		endif
	endif
	Tick()
	AdvanceMuster()
	ticking = false
EndEvent
