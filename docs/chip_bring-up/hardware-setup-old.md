## NEBULA Bring-Up - Hardware Setup
### Requirements
* Caravel M.2 daughter boards
* Caravel development board PCBs
* USB cables
* 2.54mm male pin headers
* 2.54mm jumpers
* Solder
* Soldering Iron
* Breadboard
### Step 1 - Count PCBs
To make sure you don't lose any parts during the following steps and that you have received the correct number of chips and development boards, go through the package and count the total number of
* M.2 daughter boards
* Development boards
* USB cables

Once you've done this, please write these totals down somewhere safe and send them to the relevent person.
### Step 2 - Soldering On the Pin Headers
The following steps should be repeated for as many boards as there are available.
1. On a breadboard, line up the pin headers with the long end down using a development board. Then, press the headers into the breadboard to hold them in place with the development board on top and face-up.
2. Once the board and pins are in place on the breadboard, begin soldering the pin headers one at a time to the PCB. Take care not to bridge any pins and to use the approprate technique and temperature.
3. Making sure not to touch any hot pins, remove the PCB from the breadboard and back into its bag.
### Step 3 - Bridging UART Pins
GPIO 5 by default is configured by a user-controlled output. However, there is a buffer connected to this net on the PCB related to UART TX that is enabled by default. This will cause the pin to always be pulled high regardless of C configuration. Because this may be intended for some teams and not for others, we'll need to add a jumper to allow configuration.
1. On the PCB, there is a 2x1 header labeled UART $\overline{EN}$. Solder a 2-pin 2.54mm pin header on the top of the PCB.
2. Place the 2.54mm jumper over the pin header to disable UART by default.
### Step 4 - Inserting the Daughter Cards
Again, these steps must be repeated for all boards.
1. Remove the development board and daughter card PCBs from their packaging. The daughter card will require its package to be cut open.
2. Using a philips screwdriver, remove the M.2 mounting screw from the development board.
3. Insert the daughter card face-up at a 45 degree angle to the M.2 socket and insert it.
4. Push and hold the daughter card flat against the metal standoff and screw the screw back in to hold it in place.
5. Place the completed board back into its bag.
### Next, See [Flashing Projects](flashing-projects.md)