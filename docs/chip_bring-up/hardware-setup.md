## NEBULA Bring-Up - Hardware Setup
### Requirements
* Caravel development board PCBs
* USB cables
* 2.54mm male pin headers
* 1.27mm jumpers
* Solder
* Soldering Iron
* Breadboard
### Step 1 - Count PCBs
To make sure you don't lose any parts during the following steps and that you have received the correct number of chips and development boards, go through the package and count the total number of
* Development boards
* USB cables
* Pin headers (if separate)
* Jumpers (if separate)

Once you've done this, please write these totals down somewhere safe and send them to the relevent person.
### Step 2 - Placing the Pin Headers
The following steps should be repeated for as many boards as there are available.
1. The design of the board allows pin headers to be added without solder. Start by lining up one end of the pin header with row of holes.
2. Notice how the holes are staggered slightly. To get the pins in, swing the header slightly from side to side to get each successive pin lined up and inserted.
3. Once all pins are inserted at least partially for both headers, place the board onto a breadboard and carefully but firmly press down evenly. Do this until the headers are fully inserted and friction-fit.
### Step 3 - (optional) Soldering Clock Jumper
If your project requires an external clock, you are required to bridge two pins with a solder jumper. You can solder this 3x1 jumper by placing it, turning the board upside down, and then soldering the bottom of the connector normally. Look for the silkscreen marking with three dots and a rectangle. The rectangle indicates the position of the jumper in relation to the three pins in the enabled position. To disable, place the jumper in the other location.
### Next, See [Flashing Projects](flashing-projects.md)