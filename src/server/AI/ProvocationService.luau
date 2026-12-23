--!strict
-- Handles Taunt (E), bump provocation, GTA-style role-differentiated barks, 14s line deduplication, and Cop reactions.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GameConfig = require(Shared:WaitForChild("GameConfig"))
local Remotes = require(Shared:WaitForChild("Remotes"))
local Types = require(Shared:WaitForChild("Types"))

export type ProvocationDeps = {
	DummySpawner: { GetActiveDummies: () -> { Model } }?,
	NpcBrain: {
		TriggerAggro: (npc: Model, target: Instance) -> (),
		AlertNearby: (origin: Vector3, radius: number, threatType: string, instigator: Instance?, victim: Model?) -> (),
		GetNpcState: (model: Model) -> string,
	}?,
	OnStuntEvent: ((player: Player?, eventName: string, data: { [string]: any }?) -> ())?,
}

local FIRE_VICTIM_LINES: { string } = {
	"AAAAH! PUT ME OUT!",
	"I'M ON FIRE! HELP!",
	"STOP, DROP, AND ROLL!",
	"IT BURNS! WATER! SOMEBODY!",
	"HOT! HOT! GET IT OFF ME!",
	"MY CLOTHES ARE MELTING! HELP!",
	"WHO ORDERED EXTRA CRISPY?!",
	"I AM NOT A BARBECUE! HELP!",
	"FIRE! SOMEBODY FIND A HOSE!",
	"MY SHOES ARE TOAST! LITERALLY!",
	"TOO SPICY! TOO SPICY! PUT ME OUT!",
	"I'M A WALKING CAMPFIRE! AAAAAH!",
}

local SWAT_COMBAT_LINES: { string } = {
	"SWAT team on scene, lights out!",
	"Tactical breach! Surround the suspect!",
	"Moving in—watch the crossfire!",
	"Alpha squad engaged! Lock down the block!",
	"Target spotted! Closing the perimeter!",
	"Zero escape routes—stand down now!",
	"Heavy response deployed! Hands up!",
	"Copy dispatch, suspect is in our sights!",
	"Stack up! We're taking them in!",
	"Tactical unit online—end of the road!",
}

local JUGGERNAUT_COMBAT_LINES: { string } = {
	"Step aside, I am a walking tank!",
	"Bullets bounce right off this suit!",
	"Juggernaut deployed—nowhere to run!",
	"The heavy iron has arrived! Surrender!",
	"You cannot stop a freight train!",
	"Heavy armor online—time to flatten chaos!",
	"Boom! Did somebody order maximum backup?!",
	"Run all you want—you're just making me stomp!",
	"This steel suit weighs a ton—don't test it!",
	"Juggernaut inbound! Clear the sidewalk!",
}

local BARKS: { [string]: { [string]: { string } } } = {
	Hothead = {
		Provoke = {
			"Say that again to my blocky face!",
			"You lookin' for a free dental plan?!",
			"Oh, we're doing this on Main Street?!",
			"Bump me one more time, I dare ya!",
			"Did you just scuff my fresh sneakers?!",
			"Keep staring and you'll be seeing stars!",
			"You got a lot of nerve for a ragdoll!",
			"Step off before I fold you like laundry!",
			"Whoa, somebody woke up choosing chaos!",
			"That's it, buddy—no more Mr. Nice Block!",
			"You talk real loud for someone so throwable!",
		},
		FightStart = {
			"Alright, knuckles up!",
			"Nobody shoves me and walks!",
			"One-way ticket to Ragdoll City!",
			"Time to test your bounce physics!",
			"Hope you like eating pavement, pal!",
			"Ding ding! Round one starts now!",
			"I'm about to send you into orbit!",
			"Catch these hands—no refunds!",
			"You asked for a rumble, you got one!",
			"Watch how fast I turn you into a pretzel!",
			"Let's see how far you fly, tough guy!",
		},
		Pain = {
			"OW! THAT'S COMING OUT OF YOUR HIDE!",
			"Hey! My spine isn't an accordion!",
			"Watch the joints, genius!",
			"Oh, you just messed up big time!",
			"Lucky shot! Wait till I stand up!",
			"OW! That rattled my whole skull!",
			"Is that all you got?! Actually, ow!",
			"My elbows don't bend that way!",
			"You're paying my chiropractor bill!",
			"Oof! Okay, now I'm REALLY mad!",
			"Hey! Cheap shot! Do it again and see!",
		},
		Fire = FIRE_VICTIM_LINES,
		Witness = {
			"YO, WHAT IS WRONG WITH YOU?!",
			"HEY, PICK ON SOMEONE YOUR SIZE!",
			"YOU THINK YOU'RE TOUGH?! STEP UP!",
			"WHOA, BACK OFF THEM RIGHT NOW!",
			"OH NAH, YOU'RE DEALING WITH ME NOW!",
			"NOT ON MY BLOCK, PAL!",
			"HEY! LEAVE 'EM ALONE AND FIGHT ME!",
			"DID YOU JUST LAUNCH THAT GUY?!",
			"OH, YOU WANT A BRAWL? I'M RIGHT HERE!",
			"QUIT BULLYING THE NEIGHBORHOOD!",
			"THAT WAS UNCALLED FOR! SQUARING UP!",
		},
		Bystander = {
			"Ooh, swing harder!",
			"Somebody grab popcorn!",
			"Yeah, teach 'em a lesson!",
			"Ten out of ten ragdoll flip!",
			"Now THAT is street entertainment!",
			"Go for the uppercut! Do it!",
			"Who needs TV when you live on this street?!",
			"Ooh, that landing looked crunchy!",
			"Keep it going, I'm placing bets!",
			"Classic Tuesday afternoon chaos!",
			"Whoa, big air on that one!",
		},
	},
	Coward = {
		Provoke = {
			"Whoa, personal space! I'm fragile!",
			"Please don't throw me in the lab!",
			"I have a doctor's note against ragdolling!",
			"Hey, I just ironed this shirt! Easy!",
			"Please don't! I bruise like a banana!",
			"Can we talk this out like civilized blocks?!",
			"I'm literally just trying to buy groceries!",
			"Look, I'll cross the street! Just don't hit me!",
			"My therapist said to avoid people like you!",
			"Whoa! Bad vibes! Aborting conversation!",
			"I yield! I forfeit! Whatever stops you!",
		},
		Panic = {
			"NOPE! I'm outta here!",
			"Not the face! Not the knees!",
			"Why did I walk down this block?!",
			"FEET, DON'T FAIL ME NOW!",
			"I'M TOO YOUNG TO BE A TEST DUMMY!",
			"ABORT! ABORT! RUNNING AWAY!",
			"MOMMY! THIS STREET IS CURSED!",
			"NO THANK YOU! GOODBYE FOREVER!",
			"I NEVER EVEN LIKED OUTSIDE ANYWAY!",
			"EVERYBODY FOR THEMSELVES! AAAAAH!",
			"NEW PERSONAL RECORD FOR SPRINTING!",
		},
		Fire = FIRE_VICTIM_LINES,
		Pain = {
			"OW! MY HINGES! HELP ME!",
			"AAAAH! WHY DID YOU HIT ME?!",
			"I think my left arm just quit!",
			"STOP! I'M FRAGILE!",
			"MY KNEECAPS ARE IN ANOTHER ZIP CODE!",
			"OUCH! I'M CALLING MY LAWYER!",
			"WHY DOES GRAVITY HATE ME SO MUCH?!",
			"EVERYTHING HURTS AND I'M UPSIDE DOWN!",
			"PLEASE! I HAVE ZERO UPPER BODY STRENGTH!",
			"OW! THAT DEFINITELY LEFT A DENT!",
			"MEDIC! MOM! ANYBODY! HELP!",
		},
		Witness = {
			"HEY! WHY DID YOU DO THAT TO THEM?!",
			"SOMEBODY CALL THE POLICE!",
			"HE'S CRAZY, RUN!",
			"OH NO! GET AWAY FROM HERE!",
			"ARE YOU OUT OF YOUR MIND?! RUN!",
			"WE GOT A MANIAC ON THE LOOSE!",
			"NOPE, NOT STICKING AROUND FOR THAT!",
			"OFFICER! OVER HERE! HURRY!",
			"DID THAT PERSON JUST FLY TEN FEET?!",
			"I'M MOVING TO A QUIETER SERVER!",
			"RUN! BEFORE YOU'RE NEXT!",
		},
		Bystander = {
			"I saw nothing! Officially blind!",
			"Walking faster, looking straight ahead...",
			"Not my circus, not my ragdolls!",
			"Just gonna tiptoe right past this mess...",
			"Nope, nope, nope, taking the long way home!",
			"Why is rent so cheap here? Oh, right...",
			"If I don't make eye contact, I'm invisible!",
			"Today was supposed to be a peaceful stroll!",
			"I'm staying far, far behind this lamppost!",
			"Somebody tell me when it's safe to blink!",
			"Note to self: buy a helmet tomorrow!",
		},
	},
	Medic = {
		Provoke = {
			"Careful, I'm the only one here with tape!",
			"Keep it up and you're on my gurney!",
			"My insurance doesn't cover brawls.",
			"Do NOT mess with the person holding the ice packs!",
			"Easy there, my stethoscope isn't a toy!",
			"You're raising my blood pressure, pal!",
			"Back up—I'm off the clock in five minutes!",
			"I fix broken bones, I don't start fights!",
			"Touch the medkit and you're going to the back of the line!",
			"Sir, please step away from the ambulance lane!",
		},
		Medic = {
			"Hold still, snapping that shoulder back!",
			"Two Band-Aids—good as new!",
			"Stand up, champ, gravity won this round!",
			"Deep breath—this ice pack fixes everything!",
			"All patched up! Try staying vertical this time!",
			"Good news: nothing fell off permanently!",
			"Back on your feet! Watch out for flying cars!",
			"Quick tune-up and you're street-legal again!",
			"Shake it off, kid—your spine looks mostly straight!",
			"Cleared for takeoff! Just maybe walk instead!",
		},
		Fire = FIRE_VICTIM_LINES,
		Pain = {
			"Doctor down! Who heals the healer?!",
			"Self-diagnosis: ouch!",
			"HEY! I'm on duty here!",
			"My ribs! Somebody call an ambulance!",
			"Code red—I'm my own patient now!",
			"Ow! I need three ice packs and a nap!",
			"Hey! Hitting a medic is bad karma!",
			"Prescription for you: chill out! Ouch!",
			"Ugh! My medkit went flying!",
			"Yep, definitely pulled a polygon!",
		},
		Witness = {
			"HEY! STOP HURTING PEOPLE!",
			"SOMEBODY'S HURT! BACK OFF!",
			"STAND BACK, THEY NEED HELP!",
			"MAKE ROOM! MEDIC COMING THROUGH!",
			"HEY! YOU'RE MAKING MY SHIFT IMPOSSIBLE!",
			"KNOCK IT OFF BEFORE SOMEONE BREAKS A LEG!",
			"CLEAR THE AREA! PATIENT DOWN!",
			"WHOA, EASY! WE'RE OUT OF BANDAGES!",
			"STOP RIGHT THERE—THAT'S A WALKING HAZARD!",
			"I'M COMING! HANG IN THERE!",
		},
		Bystander = {
			"Great, more overtime for me...",
			"Try to land on something soft, people!",
			"Warming up the bandages just in case!",
			"I can already hear the paperwork piling up...",
			"Please don't break anything expensive!",
			"Somebody stretch before you throw a punch!",
			"I swear this street doubles my step count!",
			"Staying on standby with the mega-bandages!",
			"Reminder: sidewalks are harder than they look!",
			"Yep, I'm definitely skipping my lunch break...",
		},
	},
	Cop = {
		Provoke = {
			"Step back, citizen—official warning!",
			"Keep walking or enjoy the pavement!",
			"Disorderly conduct on MY beat?!",
			"Watch it, pal, I've got handcuffs and time!",
			"You're one shove away from a wanted star!",
			"Don't test my patience before my coffee!",
			"Back off! That's interfering with an officer!",
			"Easy, hotshot—the precinct isn't far!",
			"Keep those hands visible and moving along!",
			"Final warning before I call this in!",
		},
		Cop = {
			"HEY YOU! FREEZE!!",
			"DROP THAT RIGHT NOW!",
			"POLICE! DON'T MOVE!",
			"HANDS UP! YOU'RE UNDER ARREST!",
			"STOP RIGHT THERE, SUSPECT!",
			"DISPATCH, I'M IN FOOT PURSUIT!",
			"PULL OVER AND FACE THE WALL!",
			"YOU'RE NOT OUTRUNNING THIS BADGE!",
			"END OF THE LINE, TROUBLEMAKER!",
			"SURRENDER NOW! BACKUP IS EN ROUTE!",
			"FREEZE! DON'T MAKE ME CHASE YOU!",
		},
		Fire = FIRE_VICTIM_LINES,
		Pain = {
			"Officer airborne! Requesting backup!",
			"Assault on a shiny badge!",
			"That's a felony, pal!",
			"My knees! You're going to jail!",
			"Dispatch, I've been ragdolled! Send units!",
			"Ow! Add resisting arrest to the tab!",
			"My hat! Nobody knocks off my hat!",
			"Oof! That's an extra wanted star for sure!",
			"Officer down! Need backup on Main Street!",
			"Ow! Wait till the Captain hears about this!",
		},
		Witness = {
			"HOLD IT! POLICE ON SCENE!",
			"STEP AWAY FROM THAT CITIZEN!",
			"I SAW THAT! HANDS IN THE AIR!",
			"BREAKING THE PEACE ON MY WATCH?! FREEZE!",
			"HEY! DROP EVERYTHING AND STOP!",
			"DISPATCH, WE'VE GOT A DISTURBANCE!",
			"DON'T MOVE A MUSCLE, SUSPECT!",
			"STOP THAT RIGHT NOW—OFFICIAL ORDERS!",
			"FREEZE! YOU'RE CAUGHT RED-HANDED!",
			"POLICE! BREAK IT UP IMMEDIATELY!",
		},
		Bystander = {
			"Move along, nothing to see here!",
			"Keep those elbows to yourself!",
			"I've got my eye on you, citizen!",
			"Everything's under control—keep walking!",
			"Don't make me write a citation today!",
			"Quiet street... too quiet...",
			"Stay on the sidewalk and out of trouble!",
			"Just patrolling the block—behave yourselves!",
			"I better not see any flying ragdolls!",
			"Keeping Main Street safe, one patrol at a time!",
		},
	},
	Swat = {
		Provoke = {
			"Back off! This is a restricted zone!",
			"Clear the perimeter or get detained!",
			"SWAT doesn't give second warnings!",
			"Step away from the tactical gear!",
			"You really want to pick a fight with SWAT?!",
			"Stand down, civilian—final alert!",
			"Keep pushing and you're hitting the deck!",
			"Do not interfere with a tactical op!",
			"Easy, buddy—we're geared for worse than you!",
			"One more step and we go hot!",
		},
		Cop = SWAT_COMBAT_LINES,
		FightStart = SWAT_COMBAT_LINES,
		Pain = {
			"Taking heavy hits! Regroup on me!",
			"Armor held—barely! Stay sharp!",
			"SWAT operator knocked back! Cover me!",
			"Oof! That rattled my tactical visor!",
			"Hostile hits hard! Requesting reinforcements!",
			"Direct hit! Shaking it off!",
			"Whoa! Good thing I wore kevlar today!",
			"Man down on alpha—getting back up!",
			"Contact! Suspect has serious punch!",
			"My radio's buzzing—they're not going quietly!",
		},
		Witness = {
			"Visual on hostile! Moving to intercept!",
			"Code black! Engage the suspect!",
			"All units converge on my position!",
			"Hostile action confirmed—weapons free!",
			"Suspect sighted! Cut off their exit!",
			"SWAT responding—drop it immediately!",
			"Threat spotted! Locking down the street!",
			"Eyes on target! Flanking left!",
			"Breach team moving—freeze right there!",
			"High-threat suspect confirmed—moving in!",
		},
		Bystander = {
			"Perimeter secure. Eyes open, squad.",
			"Scanning rooftops and alleyways.",
			"All quiet on sector two... stay frosty.",
			"Civilians clear the street—SWAT rolling through!",
			"Check your gear, this block gets wild.",
			"Holding tactical position.",
			"Radio check—loud and clear.",
			"Stay sharp, trouble never sleeps here.",
		},
		Fire = {
			"Suit's overheating! Extinguish! Extinguish!",
			"Flame contact! SWAT operator on fire!",
			"Thermal warning! Roll it out!",
			"Hot! Hot! Even kevlar doesn't stop flames!",
			"Need foam over here! I'm lit up!",
			"Abort! Visor's fogging from the flames!",
		},
	},
	Juggernaut = {
		Provoke = {
			"Did a mosquito just bump my armor?!",
			"Careful, tiny—I might step on you by mistake!",
			"You're poking a steel fortress, pal!",
			"Move along before I bowl you down the avenue!",
			"Ha! That tickled my titanium plating!",
			"You're gonna need a bigger crowbar!",
			"Wrong giant to annoy today!",
			"Keep pushing and meet the Juggernaut express!",
			"My boots are bigger than your whole plan!",
			"Stand down—I don't budge for anybody!",
		},
		Cop = JUGGERNAUT_COMBAT_LINES,
		FightStart = JUGGERNAUT_COMBAT_LINES,
		Pain = {
			"CLANG! Hey, you scratched my paint!",
			"Whoa! Okay, that actually moved me!",
			"Armor taking heavy stress—still standing!",
			"Not bad, lightweight—my turn!",
			"Oof! That rang my helmet like a bell!",
			"You'll need twice that to tip this tank!",
			"Heavy impact! Hydraulics compensating!",
			"Hey! Do you know what this armor costs?!",
			"Still upright! Barely felt a dent!",
			"Big hit—now feel the steel!",
		},
		Witness = {
			"Heavy unit sees you! Freeze!",
			"Stop right there before I march over!",
			"Juggernaut locking onto target!",
			"Cause trouble on my street and meet the steel!",
			"I've got eyes on the troublemaker!",
			"Stomping in—party's over!",
			"Heavy response incoming—drop it!",
			"Nobody wrecks this block on my watch!",
			"Target acquired! Heavy footsteps ahead!",
			"Time to put the brakes on this chaos!",
		},
		Bystander = {
			"Heavy patrol rolling through. Make way.",
			"Steel boots, steady beat.",
			"Nothing gets past the Juggernaut.",
			"Keep it peaceful, little folks.",
			"Armored and unbothered.",
			"Ground shakes wherever I patrol.",
		},
		Fire = {
			"WHOA! I'M A BAKING POTATO IN THIS SUIT!",
			"ARMOR'S SIZZLING! NEED COOLANT!",
			"HOT STEEL! GET THIS FIRE OFF ME!",
			"EVEN A TANK DOESN'T LIKE BEING ROASTED!",
			"TEMPERATURE CRITICAL! PUT IT OUT!",
			"THIS SUIT JUST BECAME AN OVEN! HELP!",
		},
	},
	Gang = {
		Provoke = {
			"Wrong block, pal—move along!",
			"You just picked a fight with the whole crew!",
			"Wait till the boss hears about this!",
			"Check the colors, rookie—this is our turf!",
			"Keep walking before the squad shows up!",
			"You lost, tourist? Beat it!",
			"Nobody disrespects our corner and walks!",
			"Watch those shoulders on our avenue!",
			"Bold move stepping to the crew solo!",
			"That's a real quick way to get bounced!",
		},
		FightStart = {
			"Crew! Swarm 'em right now!",
			"Let's show this rookie who runs the block!",
			"You asked for the whole squad—here we come!",
			"Jump in, boys! Time to bounce 'em!",
			"Turf war starts right here, right now!",
			"Nobody walks off our street talking like that!",
			"Lights out—crew style!",
			"Back me up! We're taking this clown down!",
			"Show 'em how our side throws down!",
			"Big mistake messing with our banner!",
		},
		Pain = {
			"Agh! Hey, crew—get this guy!",
			"Ow! Wait till my squad catches you!",
			"Cheap shot! You're messing with the wrong gang!",
			"Oof! That's gonna cost you double!",
			"Hey! Watch the jacket, it's custom!",
			"Ugh! Backup! Over here right now!",
			"Lucky punch—I'm still in this!",
			"Ow! Nobody tags our crew for free!",
			"You got hands, I'll admit—still going down!",
			"Agh! Get 'em before they run!",
		},
		Witness = {
			"YO! THEY'RE MESSING WITH OUR CREW!",
			"HEY! HANDS OFF MY HOMIE!",
			"OH NAH! SOUND THE ALARM, SQUAD!",
			"THEY JUST JUMPED ONE OF OURS! GET 'EM!",
			"NOT ON OUR TURF! EVERYBODY IN!",
			"YO, BACK OFF BEFORE WE ROLL DEEP!",
			"WHOA! YOU JUST MADE A BIG MISTAKE!",
			"SQUAD UP! WE GOT AN INTRUDER!",
			"NOBODY TOUCHES OUR CREW ON THIS BLOCK!",
			"RUN IT BACK! YOU'RE DEALING WITH ALL OF US!",
		},
		Bystander = {
			"We run this corner—everybody knows it!",
			"Keeping watch on the block.",
			"Rivals better stay on their side of town!",
			"Crew's looking sharp today.",
			"Yeah, this street belongs to us.",
			"Keep it moving, outsider.",
			"Always ready if the rivals pull up.",
			"Best turf in the whole city right here.",
			"Eyes peeled—cops been sniffing around.",
			"Don't start nothing, won't be nothing.",
		},
		Fire = FIRE_VICTIM_LINES,
	},
}

local FALLBACK: { [string]: { string } } = {
	Provoke = { "Hey, watch it!", "You talking to me?", "Easy there, pal!" },
	FightStart = { "That's it—let's go!", "Alright, you asked for it!" },
	Pain = { "Ow! My physics!", "Agh! Stop that!", "My joints!" },
	Panic = { "Run for it!", "Get out of here!", "Save yourselves!" },
	Fire = FIRE_VICTIM_LINES,
	Witness = { "HEY! STOP THAT!", "SOMEBODY HELP THEM!", "WHAT IS GOING ON HERE?!" },
	CarDodge = {
		"Whoa! Watch the bumper!",
		"HEY! I'm walkin' here!",
		"Did you get your license from a cereal box?!",
		"EYES ON THE ROAD, SPEED RACER!",
		"Hey! That's MY ride! Bring it back!",
		"Whoa! Almost became a hood ornament!",
		"USE YOUR BLINKER, MANIAC!",
		"Hey! I just paid off that car!",
		"Brake pedal is on the LEFT, genius!",
		"WHOA! Sidewalks are NOT drive-throughs!",
	},
	Robbery = {
		"Hey! Hands off the register! Take the coupons instead!",
		"NOT AGAIN! I just counted that till!",
		"STOP! Security! Somebody call the cops!",
		"Take the cash, just don't wreck my counter!",
		"ROBBERY! POLICE! STORE'S GETTING HIT!",
		"Hey! Those bills are for the donut fund!",
		"My boss is gonna flip—drop the bag!",
		"WHOA! Easy! I don't get paid enough for this!",
		"ALARM'S TRIPPED! Cops will be here in seconds!",
		"Hey! You didn't even pay for the snacks!",
	},
	Parry = {
		"Whoa! Perfect block!",
		"Didn't even flinch!",
		"That's a brick wall right there!",
		"Denied!",
		"Countered like a pro!",
	},
	Tether = {
		"Whoa, I'm stuck in a laser show!",
		"Why am I floating?! Put me down!",
		"I'm caught in a tractor beam!",
		"Hey! Stop spinning me!",
		"I'm getting dizzy! Help!",
	},
	WhipThrow = {
		"AAAAH! INCOMING!",
		"I CAN SEE MY HOUSE FROM HERE!",
		"CLEAR THE LANDING ZONE!",
		"WEEEEEEE! NO WAIT, AAAAH!",
		"NOT THE PAVEMENT AGAIN!",
	},
	QuakeSlam = {
		"EARTHQUAKE! TAKE COVER!",
		"WHOA! THE WHOLE STREET IS SHAKING!",
		"WHAT WAS THAT IMPACT?!",
		"THE GROUND JUST EXPLODED!",
		"I THINK MY TEETH ARE RATTLING!",
	},
	DominoStrike = {
		"STRIKE! WE'RE GOING DOWN!",
		"WATCH OUT! HUMAN BOWLING BALL!",
		"TIMBERRRRR!",
		"ONE GOES DOWN, WE ALL GO DOWN!",
		"COLLATERAL DAMAGE! OUCH!",
	},
	StreetBrawl = {
		"Main Street throwing down today!",
		"It's a free-for-all! Get back!",
		"Call it in, we got a full street brawl!",
		"Keep swinging! Nobody back down!",
		"Now this is a real city rumble!",
	},
	Medic = { "Patching you right up!", "Hold still, I've got bandages!" },
	Cop = { "HEY YOU! FREEZE!!", "POLICE! DON'T MOVE!" },
	Bystander = {
		"Classic Main Street chaos!",
		"Somebody film this!",
		"Is it always this wild around here?!",
		"Free stunt show on the boulevard!",
		"Wait, did that guy just bounce twice?!",
		"I love this neighborhood—never a dull moment!",
		"Somebody give that ragdoll a gold medal!",
		"Only in Ragdoll City, folks!",
		"Okay, that was actually impressive!",
		"Hold on, let me get a front-row seat!",
		"Who needs roller coasters when you've got Main Street?!",
		"Well, that's definitely going viral!",
	},
	DynamicTTS = { "What a wild neighborhood!", "Never a quiet moment on Main Street!" },
}

local BUMP_CHECK_SEC, BUMP_MIN_SPEED, BUMP_CD, MAX_SEEN_LINES = 0.25, 7.5, 2.4, 320
local RECENT_LINE_WINDOW_SEC = 14.0
local PRIORITY_TTS: { [string]: boolean } = {
	FightStart = true, Provoke = true, Cop = true, Panic = true,
	Fire = true, Pain = true, Witness = true, Bystander = true,
	Medic = true, CarDodge = true, Robbery = true,
	Parry = true, Tether = true, WhipThrow = true, QuakeSlam = true,
	DominoStrike = true, StreetBrawl = true,
}

local ProvocationService = {}
local depsRef: ProvocationDeps = {}
local voiceRemote: RemoteEvent? = nil
local tauntCooldowns: { [Player]: number } = {}
local barkCooldowns: { [Model]: number } = {}
local lastBarkCategory: { [Model]: string } = {}
local bumpCooldowns: { [Model]: number } = {}
local copStrikes: { [Model]: number } = {}
local seenLines: { [string]: boolean } = {}
local recentLines: { [string]: number } = {}
local seenLineCount, lastTTSTime, bumpAcc = 0, -10, 0
local bumpConn: RBXScriptConnection? = nil

local function pruneDead(now: number)
	for m in barkCooldowns do if not m.Parent then barkCooldowns[m] = nil; lastBarkCategory[m] = nil end end
	for m in bumpCooldowns do if not m.Parent then bumpCooldowns[m] = nil end end
	for m in copStrikes do if not m.Parent then copStrikes[m] = nil end end
	for text, ts in recentLines do
		if now - ts > RECENT_LINE_WINDOW_SEC * 2 then recentLines[text] = nil end
	end
end

local function getVoiceRole(npc: Model, archetype: string): string
	if npc:GetAttribute("IsJuggernaut") == true then
		return "Juggernaut"
	elseif npc:GetAttribute("IsSwat") == true then
		return "Swat"
	elseif npc:GetAttribute("IsGangMember") == true then
		return "Gang"
	end
	return archetype
end

local function pickLine(voiceRole: string, archetype: string, category: string, now: number): string
	local candidates: { string } = {}
	local seenCandidate: { [string]: boolean } = {}
	local function addPool(pool: { string }?)
		if not pool then return end
		for _, line in pool do
			if not seenCandidate[line] then
				seenCandidate[line] = true
				table.insert(candidates, line)
			end
		end
	end

	addPool(BARKS[voiceRole] and BARKS[voiceRole][category])
	if #candidates == 0 and voiceRole ~= archetype then
		addPool(BARKS[archetype] and BARKS[archetype][category])
	end
	if #candidates == 0 then
		addPool(FALLBACK[category])
	end
	if #candidates == 0 then
		addPool(FALLBACK.Bystander)
	end

	local fresh: { string } = {}
	for _, line in candidates do
		local last = recentLines[line]
		if not last or (now - last) >= RECENT_LINE_WINDOW_SEC then
			table.insert(fresh, line)
		end
	end

	local chosen: string
	if #fresh > 0 then
		chosen = fresh[math.random(1, #fresh)]
	else
		-- Every line in pool was spoken within 14s: pick the oldest one so no phrase ever repeats back-to-back
		chosen = candidates[1]
		local oldestTs = recentLines[chosen] or 0
		for i = 2, #candidates do
			local ts = recentLines[candidates[i]] or 0
			if ts < oldestTs then
				oldestTs = ts
				chosen = candidates[i]
			end
		end
	end
	recentLines[chosen] = now
	return chosen
end

local function getDummies(): { Model }
	if depsRef.DummySpawner and type(depsRef.DummySpawner.GetActiveDummies) == "function" then
		return depsRef.DummySpawner.GetActiveDummies()
	end
	local folder = workspace:FindFirstChild("Dummies")
	if not folder then return {} end
	local out: { Model } = {}
	for _, c in folder:GetChildren() do
		if c:IsA("Model") and c:GetAttribute("IsDummy") == true then table.insert(out, c) end
	end
	return out
end

function ProvocationService.EmitBark(npc: Model, category: string, overrideText: string?)
	if not npc.Parent or not voiceRemote then return end
	local now = os.clock()
	local elapsed = now - (barkCooldowns[npc] or 0)
	local minCd = if category == "Fire" and lastBarkCategory[npc] ~= "Fire" then 0.35 else GameConfig.Voice.BarkCooldownPerDummySec
	if overrideText and (category=="Robbery" or category=="Medic" or category=="Cop") then minCd=0.25 end
	if elapsed < minCd then return end
	barkCooldowns[npc] = now
	lastBarkCategory[npc] = category

	local archetype = (npc:GetAttribute("Archetype") or "Coward") :: Types.NpcArchetype
	local voiceRole = getVoiceRole(npc, archetype)
	local text: string
	if overrideText and (npc:GetAttribute("CityRole") or not recentLines[overrideText] or now - recentLines[overrideText] >= RECENT_LINE_WINDOW_SEC) then
		text = overrideText
		recentLines[text] = now
	else
		text = pickLine(voiceRole, archetype, category, now)
	end

	local lineKey = voiceRole .. "|" .. text
	local useTTS = seenLines[lineKey] == true
	if not useTTS and (now - lastTTSTime >= GameConfig.Voice.DynamicTTSMinIntervalSec or PRIORITY_TTS[category]) then
		useTTS, lastTTSTime = true, now
		if seenLineCount < MAX_SEEN_LINES then seenLines[lineKey] = true; seenLineCount += 1 end
	end

	local pitchAttr = npc:GetAttribute("VoicePitchMult")
	local payload: Types.VoiceLinePayload = {
		DummyId = tostring(npc:GetAttribute("DummyId") or npc.Name),
		Archetype = archetype,
		Category = category :: Types.VoiceCategory,
		Text = text,
		UseTTS = useTTS,
		PitchScale = if typeof(pitchAttr) == "number" then pitchAttr else nil,
	}
	voiceRemote:FireAllClients(payload)
end

local function getRoot(model: Model): BasePart?
	local p = model.PrimaryPart or model:FindFirstChild("HumanoidRootPart") or model:FindFirstChild("UpperTorso") or model:FindFirstChild("Torso")
	return if p and p:IsA("BasePart") then p else nil
end

local function heckleNearby(origin: Vector3, exclude: Model)
	for _, d in getDummies() do
		if d == exclude or d:GetAttribute("IsRagdolled") == true then continue end
		local r = getRoot(d)
		if r and (r.Position - origin).Magnitude <= GameConfig.Provocation.BystanderNoticeRadius then
			ProvocationService.EmitBark(d, "Bystander", nil)
			return
		end
	end
end

local function reactToProvocation(player: Player, npc: Model, char: Model, source: string)
	require(script.Parent.Parent.Analytics.AnalyticsTracker).LogOnboardingStep(player, 2, "FirstNpcInteraction")
	if source == "Taunt" and player:GetAttribute("CityIntroStep")==1 and npc:GetAttribute("Zone")=="Street" then
		local damage = require(script.Parent.Parent.Ragdoll.LimbDamage)
		damage.ApplyLimbDamage(npc,"LeftLeg",4,Vector3.new(-9,16,-15),player)
		return
	end
	local arch = tostring(npc:GetAttribute("Archetype") or "Coward")
	local nRoot = getRoot(npc)
	local pos = if nRoot then nRoot.Position else Vector3.zero
	if arch == "Hothead" then
		ProvocationService.EmitBark(npc, "FightStart", nil)
		if depsRef.NpcBrain then
			depsRef.NpcBrain.TriggerAggro(npc, char)
			depsRef.NpcBrain.AlertNearby(pos, GameConfig.Provocation.CopWitnessRadius, "Fight", npc)
		end
		heckleNearby(pos, npc)
		if depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "StartBrawl", { Dummy = npc, Source = source }) end
	elseif arch == "Coward" then
		ProvocationService.EmitBark(npc, "Panic", nil)
		if depsRef.NpcBrain then depsRef.NpcBrain.AlertNearby(pos, 12, "Threat", char) end
		if depsRef.OnStuntEvent then depsRef.OnStuntEvent(player, "TauntProvoke", { Dummy = npc, Archetype = arch }) end
	elseif arch == "Cop" then
		if source == "Taunt" then
			local Bounties = require(script.Parent.Parent.Vehicles.Bounties)
			local bestTarget: Player?, bestChar: Model?, bestDist = nil, nil, 60
			for _, other in Players:GetPlayers() do
				if other ~= player and Bounties.isActive(other) and other.Character then
					local oRoot = getRoot(other.Character)
					local oHum = other.Character:FindFirstChildOfClass("Humanoid")
					if oRoot and oHum and oHum.Health > 0 then
						local d = (oRoot.Position - pos).Magnitude
						if d <= bestDist then bestTarget, bestChar, bestDist = other, other.Character, d end
					end
				end
			end
			if bestTarget and bestChar and Bounties.recordAssist(player, bestTarget, "Police") then
				npc:SetAttribute("ArmedResponseUntil", os.clock() + 18)
				if depsRef.NpcBrain then depsRef.NpcBrain.TriggerAggro(npc, bestChar) end
				ProvocationService.EmitBark(npc, "Cop", nil)
				Remotes.get(Remotes.Names.ToastEvent):FireClient(player, "Police alerted to " .. bestTarget.DisplayName .. "!", "Info")
				return
			end
		end
		local strikes = (copStrikes[npc] or 0) + 1
		copStrikes[npc] = strikes
		ProvocationService.EmitBark(npc, if strikes >= 2 then "Cop" else "Provoke", nil)
		if strikes >= 2 and depsRef.NpcBrain then depsRef.NpcBrain.TriggerAggro(npc, char) end
	else
		ProvocationService.EmitBark(npc, "Provoke", nil)
	end
end

function ProvocationService.HandlePlayerTaunt(player: Player, lookDir: Vector3?)
	local now = os.clock()
	if now - (tauntCooldowns[player] or 0) < GameConfig.Provocation.TauntCooldownSec then return end
	local char = player.Character
	local pRoot = if char then (char:FindFirstChild("HumanoidRootPart") :: BasePart?) else nil
	if not char or not pRoot then return end
	tauntCooldowns[player] = now

	local dir = if typeof(lookDir) == "Vector3" and lookDir.Magnitude > 0.01 and lookDir == lookDir then lookDir.Unit else pRoot.CFrame.LookVector
	local bestNpc: Model?, bestScore = nil, math.huge
	for _, d in getDummies() do
		local dRoot = getRoot(d)
		if d:GetAttribute("IsRagdolled") == true or not dRoot then continue end
		local toNpc = dRoot.Position - pRoot.Position
		local dist = toNpc.Magnitude
		if dist > GameConfig.Provocation.TauntRangeStuds then continue end
		local dot = if dist > 0.1 then dir:Dot(toNpc.Unit) else 1
		if dot < 0.15 and dist > 7 then continue end
		local score = dist - dot * 6
		if score < bestScore then bestScore, bestNpc = score, d end
	end
	if bestNpc then reactToProvocation(player, bestNpc, char, "Taunt") end
end

local function stepBumpChecks(now: number)
	pruneDead(now)
	local dummies = getDummies()
	if #dummies == 0 then return end
	for _, player in Players:GetPlayers() do
		local char = player.Character
		local pRoot = if char then (char:FindFirstChild("HumanoidRootPart") :: BasePart?) else nil
		if not char or not pRoot or pRoot.AssemblyLinearVelocity.Magnitude < BUMP_MIN_SPEED then continue end
		for _, d in dummies do
			local dRoot = getRoot(d)
			if d:GetAttribute("IsRagdolled") == true or now - (bumpCooldowns[d] or 0) < BUMP_CD or not dRoot then continue end
			if (dRoot.Position - pRoot.Position).Magnitude <= GameConfig.Provocation.BumpRadiusStuds then
				bumpCooldowns[d] = now
				reactToProvocation(player, d, char, "Bump")
				break
			end
		end
	end
end

function ProvocationService.Init(deps: ProvocationDeps?)
	depsRef = deps or {}
	voiceRemote = Remotes.get(Remotes.Names.NpcVoiceEvent)
	if bumpConn then return end
	Remotes.get(Remotes.Names.RequestTaunt).OnServerEvent:Connect(function(player: Player, lookDir: unknown)
		ProvocationService.HandlePlayerTaunt(player, if typeof(lookDir) == "Vector3" then lookDir else nil)
	end)
	bumpConn = RunService.Heartbeat:Connect(function(dt: number)
		bumpAcc += dt
		if bumpAcc < BUMP_CHECK_SEC then return end
		bumpAcc = 0
		stepBumpChecks(os.clock())
	end)
	Players.PlayerRemoving:Connect(function(p: Player) tauntCooldowns[p] = nil end)
end

return ProvocationService
