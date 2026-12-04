# Water Dreams

A third-person game set on a frutiger aero blue platform in the sky, made with [Godot 4](https://godotengine.org).

## Run it (iPhone, in Xogot)
1. Pull in Xogot's Git panel.
2. Open `godot/project.godot` and press play.

## Controls (touch)
| Action | How |
| --- | --- |
| Move | Put your thumb down anywhere on the left part of the screen and push the joystick |
| Run | Pull your thumb out past the joystick's rim (the joystick stays put and the knob turns green); slide back inside to walk |
| Camera | Drag anywhere else on the screen |
| Jump | Jump button: tap for a small hop, hold for a bigger one (Jump and Interact make the same soft click; the jump itself is silent, and so is the joystick) |
| Item | The button left of Jump: Light (lantern), Swing (racket) or hold Beam (gravity gun, aimed at the ring in the middle) |
| Hotbar | Tap a slot to pick it, tap again to put it away |
| Inventory orb | Tap the glass button top right. Drag to spin; tap an item to send it to the hotbar |
| Interact | The Interact button (bottom right, left of Jump; its label says what it will do): talk to the buddy, drive the truck, take / pick up / deliver packages. Once every house has its package (or the truck is empty), Interact at the truck drives you home. Tapping things in the world does nothing |
| Chat | Walk up to Buddy or a customer on their porch and tap Chat (left of Interact). Type anything and they answer in their own words; the answers are made on the phone by a small AI model (a one-time 398 MB download that starts by itself the first time you play). The game pauses while the chat window is open |
| Put a package down | Put down button, then tap when the marker is in the green |
| Pause / Wardrobe | The two small buttons under your star count |

(A keyboard and mouse still work too: W A S D, Shift, Space, F, R, Tab, E = Interact, I, Esc, 1-6.)

Fall off the platform and you wake up back on it.

## What's in it
- A vaporwave / slushwave soundtrack for the field and house (ElevenLabs), looping seamlessly; it fades in and out at the edge of the area.
- A glossy Frutiger Aero glass house round the platform: rounded white walls, a band of glass between pillowy columns, aqua trim, an arched door (behind where you arrive), a glass dome with white ribs, a porch and two glowing lamps.
- Y2K / Frutiger Aero furniture inside: a curved desk with a see-through iMac-style computer (its screen shows a live, animated Aero desktop), keyboard, mouse, clear speakers and a pod chair; a round glass dinner table with four pod chairs and a bowl of aqua orbs; a glass globe lamp hanging from the dome (it really lights the room); and a glass side table with a see-through CD player by the sofa.
- You play as the same glossy buddy, in gray: his round hands sway side to side and he hops as he walks. The camera is anchored to him, in third person.
- A glossy blue buddy (in the style of the old messenger icon) standing by the water at the end of the bridge, with floating round hands; every part bobs. Look at him and click to talk: a soft white 3D speech bubble pops up and he types out "Welcome to your world!" with a tiny bubble sound per letter; click to go on, and to close it.
- A bubbly Frutiger Aero delivery truck is parked left of the bridge outside the house. Click it to drive to the town: a 4 second loading screen with the little truck driving across, and a bubbly start-up sound. The town is flat green plains ringed by mountains, with one glossy road and six avant-garde glass-domed houses (a tower, a bubble cluster, a wave-roofed house, a giant dome, a flying saucer and a stack), each with its own front porch. Click the truck at the end of the road to drive home.
- Every house in the town has a customer sitting on the porch bench: the same glossy buddy, each in a different colour (pink, purple, yellow, red, teal, lime). They bob gently and turn to watch you when you walk by. No dialogue yet.
- The town has its own lively, instrumental Frutiger Aero "shopping mall" soundtrack (about 3 minutes, looping). The hub's soundtrack stops when you drive to town and fades back when you come home.
- Deliveries: at the truck in town, take a package. Each has a random weight (up to 100 lbs) and colour; heavier ones slow you down, drain stamina faster when you run, and you can't jump while carrying. Run out of stamina and it tumbles to the ground (a damage point; it survives three tumbles and bursts on the fourth); pick it up again. Press Tab to set it down on purpose with a timing skill check (heavier = smaller green zone). Bring it to a customer on their porch and they pay you stars for speed and condition. Each visit the truck has as many packages as houses plus four; you're told when everyone's served, or when you've run out.
- Running is free and endless when your hands are empty. The green stamina bar (bottom left) only drains while you carry a package (faster when you run, and faster with heavier boxes); run it dry and the package tumbles.
- Water sounds: wading makes light sloshing steps (deeper water and running make them heavier and lower), hopping in makes a small splash, and dropping in from high up makes a big heavy one. Climbing out of deep water pours off you.
- Stars are the money: little green glossy glass stars, shown top left. The first time you talk to the buddy he says "Here, this will give you a head start." and 50 stars fly from him to you (saved, so only once). Talk to him again and he opens his shop: glossy glass cards for body colours (blue, green, orange, 15 stars each). What you buy goes in your wardrobe (I) and changes your buddy's colour.
- A winding path of bubbly, glossy grey cobblestones with moss growing between them, from the end of the bridge, across the meadows and up into the mountains (graded so it's never too steep to walk). At the top: a plateau with a hot spring ringed by boulders, wisps of steam rising off the water and a thin cloud hovering over it. You can wade in.
- A moat round the house with simulated water (ported from the Roblox water engine): rolling waves, ripples that spread and bounce off the banks, a wake when you wade, splashes when you jump in, foam and depth colour. You can wade in (it slows you down) and walk out up the gentle banks.
- A glossy arched bridge with glass side panels, aqua rails and glowing lamps, from the house's door across the moat.
- A plain green field outside, with wide flat meadows, patches of rolling hills and a ring of big hills at the edge.
- A 30 x 30 platform with wavy channels carved into one smooth mesh (you walk on a flat invisible floor over it).
- A retro-desktop start menu and 5-second loading screen with a spinning Earth.
- A glass inventory orb in 3D (glass shaders, clownfish model) over a bokeh-blurred world, plus a glass hotbar.
- Frutiger Aero interface sounds (a glass click used for every button, and a dreamy startup chime when the menu opens), made with ElevenLabs.
- Footstep sounds (6 glassy clips from ElevenLabs, varied pitch; heavier when you land, quieter when crouched, quicker when sprinting).
- A painted sky: your artwork wrapped round the whole sky without stretching, with the rest of the sky filled in the same style (the sun in it casts the shadows).
- A water-look sofa on the platform's far edge (its look is a shader, with no image files).
- Items and abilities: a fresh start (none yet).

The Roblox version is in git history (last commit that has it: `0b0da25`; restore it with `git checkout 0b0da25 -- src default.project.json`).
