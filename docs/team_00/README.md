# NEBULA VI - Project Documentation

## Team 00 - SAMPLE PROJECT
* **Miguel Isrrael**

## Project Overview
This project is used to test the NEBULA architecture as well as all basic functions of the chip. This is done through a ring counter that writes to all GPIOs.

## GDSII Render
<p align="left">
  <img src="../../renders/team_00.png" alt="User Project Wrapper Macro Floorplan" width="600"/>
</p>

## Pin Layout
Note that on the final chip, there are 38 GPIO pins of which you have access to 34.
The first number represents the GPIO on the physical chip, while the second number (in brackets) represents the number in your Verilog code. For each pin, mention if it is an input, output, or both and describe the pin function.

* **Pin 00 [00]** - Output - ring counter output
* **Pin 01 [--]** - NOT ALLOWED
* **Pin 02 [--]** - NOT ALLOWED
* **Pin 03 [--]** - NOT ALLOWED
* **Pin 04 [--]** - NOT ALLOWED
* **Pin 05 [01]** - Output - ring counter output
* **Pin 06 [02]** - Output - ring counter output 
* **Pin 07 [03]** - Output - ring counter output 
* **Pin 08 [04]** - Output - ring counter output 
* **Pin 09 [05]** - Output - ring counter output 
* **Pin 10 [06]** - Output - ring counter output
* **Pin 11 [07]** - Output - ring counter output
* **Pin 12 [08]** - Output - ring counter output
* **Pin 13 [09]** - Output - ring counter output 
* **Pin 14 [10]** - Output - ring counter output 
* **Pin 15 [11]** - Output - ring counter output 
* **Pin 16 [12]** - Output - ring counter output 
* **Pin 17 [13]** - Output - ring counter output 
* **Pin 18 [14]** - Output - ring counter output 
* **Pin 19 [15]** - Output - ring counter output 
* **Pin 20 [16]** - Output - ring counter output 
* **Pin 21 [17]** - Output - ring counter output 
* **Pin 22 [18]** - Output - ring counter output 
* **Pin 23 [19]** - Output - ring counter output 
* **Pin 24 [20]** - Output - ring counter output 
* **Pin 25 [21]** - Output - ring counter output 
* **Pin 26 [22]** - Output - ring counter output 
* **Pin 27 [23]** - Output - ring counter output 
* **Pin 28 [24]** - Output - ring counter output 
* **Pin 29 [25]** - Output - ring counter output
* **Pin 30 [26]** - Output - ring counter output
* **Pin 31 [27]** - Output - ring counter output
* **Pin 32 [28]** - Output - ring counter output
* **Pin 33 [29]** - Output - ring counter output
* **Pin 34 [30]** - Output - ring counter output
* **Pin 35 [31]** - Output - ring counter output
* **Pin 36 [32]** - Output - ring counter output
* **Pin 37 [33]** - Output - ring counter output

## External Hardware
Breadboard with an LED for each GPIO.

## Functionality Description and Testing
The C file contains several variables used to configure the ring counter. The PLL frequency as well as the prescaler value to the ring counter can be modified there.

## RTL Diagrams
None yet.