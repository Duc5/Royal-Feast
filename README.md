Royal Feast

Group Members

* Duc Tran
* Sheli Patel
* Arina Musina
* Yashasree Pannuri
* Vikram Kumar

Description

Royal Feast is a puzzle adventure where players take on the role of a chef travelling through different environments to collect ingredients for a royal feast. The chef’s only tool is a spatula, which is used in different ways throughout the game to solve puzzles and progress through each level.

The First 5-10 Minutes

During the first few minutes, players get familiar with the spatula and the main puzzle mechanics.

In Level 1, Tomato Garden, players learn to hit stone slabs to flip them one cell at a time. The slabs can then be used to block a stream and create a bridge to reach the tomatoes.

Level 2, Moon Cave, introduces a slightly more challenging mechanic. Hitting one sun stone can also flip several connected stones, with moonlight showing players which ones are linked. The aim is to work out the correct combination to turn all the stones into moons and restore the bridge.

Most players should reach Level 3, River Crossing, within the first 10 minutes. Here, players use slabs to activate pressure plates and sink the weeds, allowing them to cross the river and navigate a maze to collect the wheat.

Later Levels

The later levels build on these mechanics, introducing new challenges as players progress.

In Level 4, Dark Forest, players roll crystal stones to direct moonlight into a moonwell. At the end of the level, they must also decide whether to kill or spare the Gilded Stag.

Level 5, Emberfall Forge, introduces another puzzle where the same slab must be used to plug a lava spring and activate the forge lever.

Puzzles have specific intended solutions, so randomly hitting objects will not necessarily help players progress. Their actions also have consequences. Careless hits can crack stones, scar the forest or scorch the forge. These marks remain throughout the game and are reflected in the ending.

Control Scheme

Action	Keyboard / Mouse	Controller  
Move	WASD	Left stick / D-pad  
Aim	Mouse	Right stick  
Spatula hit	Left click	X / RT  
Interact and talk	E	RB  
Reset current puzzle	R	Y  
Undo last move	Z	LB  
Reduced flashing in Level 4	F	N/A  
Skip cutscene card	Space	A  
Pause	Escape	Start

The bar at the bottom of the screen displays the controls available in the current level. Movement and interact controls can also be changed in Settings.

Known Issues

There are a few things players should be aware of:

* R, Z and F cannot currently be rebound in Settings. Only movement and interact controls can be changed.
* In Level 3, two strands of weed on the second pressure plate remain walkable, even when the plate is not pressed.
* The game only has one save slot, so starting a New Game will overwrite the previous run.
* Scars, cracks and scorch marks are permanent and cannot be cleared using R or Z. This is intentional, although players may expect resetting to undo them.

Anything Else Noteworthy

Every puzzle is deterministic, meaning there is no randomness and each has one intended solution.

Player actions have lasting consequences. Careless hits can crack stones in Levels 2 and 5, scar the forest in Level 4 and scorch the forge in Level 5. These marks appear in the ending slideshow, and players who are careful can complete the game without leaving any behind.

The decision to kill or spare the Gilded Stag in Level 4 also affects how the Moon Spirit treats the player in Level 5 and changes the ending.

The game includes several accessibility settings, available from both the title and pause menus. These are saved between sessions and include key rebinding, full controller support, adjustable text size, a colour-blind filter, reduced flashing, screen shake, volume controls and the option to toggle the guide arrow.

To help players understand what to do, each level introduces its main puzzle mechanic when they first arrive. The pause menu also displays the current objective and controls. A gold arrow points towards the next gate or ingredient, but never reveals the puzzle solutions.

Automated tests are used to check that every level can be completed using its intended solution. These are stored in the tests folder and can be run from the project folder using:

godot --headless --path . --script tests/test_volcano.gd

To check that the Level 4 puzzle has exactly one solution, run:

python3 tools/moonpath_solver.py --check

Puzzle Solutions

Level 1: Tomato Garden

Label the lower-left slab A and the upper slab B.

1. Push B left.
2. Push A right three times.
3. Push A up.
4. Push B right twice.
5. Push B up.

The slabs will block the stream and form a bridge to the tomatoes.

Level 2: The Moon Cave

Count the stones from left to right and hit stones 1, 3 and 4 once each. All five should turn into moons, restoring the bridge to the Dewcrown mushroom.

Level 3: The River Crossing

River section:

Push the southern slab up twice, then push the remaining slabs north in this order: left, right, right, up, left.

Maze section:

Label the west slab A, the middle slab C and the north slab B.

1. A: Up twice, then left three times.
2. C: Left three times, then up twice.
3. B: Up once, then right four times.
4. A: Right eight times.

The weed should sink, opening the way to the Goldencrest wheat.

Level 4: The Dark Forest

Lantern path:

Hit the path stone down once to make the light wither the briar.

Glade:

To complete the puzzle without leaving any scars, follow this sequence:

1. Low stone west twice.
2. Ledge stone east once.
3. Corner stone west twice.
4. Tall stone north once.
5. Low stone west once.
6. Tall stone north twice.
7. Lantern stone north once.

The light will reach the moonwell and reveal the Gilded Stag. Players can then choose to swing the spatula and collect the Gilded venison or lower it and spare the stag.

Level 5: Emberfall Forge

1. Push the slab north into the lava gate to plug the spring.
2. Cross the cooled lava and hit moon stones A and C once each.
3. Return to the slab and push it south three times onto the lever to open the forge door.

Inside the forge, hit the high stone left twice, the far stone right twice and the near stone down once. This will light the furnace and allow players to collect the Cinderheart pepper.

Clone and Open

Clone using this repository's URL:

git clone https://github.com/Duc5/Royal-Feast.git Royal-Feast  
cd Royal-Feast

Then open the folder in Godot 4.7 and press F5.

Project Structure

scenes/: main scene, player, levels, effects and UI  
scripts/: player, puzzles, interactions, world state, sound and UI logic  
data/: dialogue and quest text  
assets/: art, sound, music and source-asset licences  
tests/: automated tests for every level  
tools/: the Level 4 solver and the scripts that made our custom art and music  
docs/: Level 4 design notes

The entry scene is scenes/main.tscn. Levels are editable scenes under scenes/regions/ and use 16x16 TileMapLayers.

Credits

Artwork, pixel font, music and most sounds: Ninja Adventure by Pixel-boy & AAA (CC0).  
Ending slideshow backgrounds: Pyroclast by Firepious (firepious.com), free to use.
Made by the team: the custom sprites (slabs, lever, lava spring, gate, cracks), the volcano music, the hit sound and the solve chime.  
Made in Godot 4.7.
