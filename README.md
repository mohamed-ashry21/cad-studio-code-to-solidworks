# Gimbal CAD Studio (AI-assisted)

> **🤖 Made with AI.** This project was built together with Claude, an AI assistant by Anthropic. It started from my own SolidWorks gimbal assembly. The AI wrote the parametric design code, the web studio and the SolidWorks VBA macro. I set the requirements, reviewed the design and tested the builds in SolidWorks 2025.

A parametric two-axis (pan/tilt) gimbal carrying a reticle seeker head, written as code. A browser-based CAD studio shows the design in 3D as you edit it, and a VBA macro rebuilds it in SolidWorks as real parts, an assembly and mates.

![Gimbal pan and tilt](media/gimbal_motion.gif)

## The design

| | |
|---|---|
| Size | 201 × 192 × 192 mm, 25 parts, 6 joints, 3 gear pairs |
| Pan and tilt drives | Module 2, 20-tooth pinion → 40-tooth gear (2:1) on each axis, 6004 bearings |
| Seeker head | Ø25.4 mm objective lens, 6-spoke rising-sun reticle at its 40 mm focal plane, spun by a NEMA 8 stepper through 60:60 gears on a 61805 bearing |
| Electronics | BPW34 photodiode and TIA op-amp on a detector board, a main board with a Raspberry Pi Pico 2 and a TMC2209 stepper driver |
| Design checks | Built-in checks block a build when parts would collide, for example gears hitting the lens |

Every size is a variable, so changing one number (gear teeth, module, housing size, focal length, bearing) regenerates the whole gimbal.

## CAD Studio

![CAD Studio](media/studio.png)

- **Editor:** write the design in JavaScript or Python with a small set of CAD commands (`part`, `box`, `cyl`, `poly`, `gear`, `revolve`, `gearPair`, `check`).
- **Live 3D view:** cuts, joint sliders for pan, tilt and reticle, and a part list to show, ghost or hide parts.
- **Send to SolidWorks:** turns the design into a command list (`design.txt`). The macro reads it and builds each part with sketches and extrudes, then the assembly with coincident, concentric and gear mates.

It is general-purpose: the gimbal is the main example, and a simple L-bracket with a hinged arm is included as a second one.

## Repository structure

```
studio/index.html          # CAD Studio, a single self-contained web page
macro/CadStudio.bas        # SolidWorks VBA macro that builds any CAD Studio design
designs/gimbal.js          # gimbal design (JavaScript)
designs/gimbal.py          # same design in Python
designs/gimbal_design.txt  # the 215 commands the macro reads
designs/bracket.js / .py   # small second example
media/                     # screenshots and the motion GIF
```

## How to use it

1. Open `studio/index.html` in a browser (it needs internet for three.js).
2. Pick an example or write your own design.
3. In SolidWorks, create a new macro, paste in `macro/CadStudio.bas` and save it.
4. Press **Send to SolidWorks** in the studio to copy a macro with your design built in, paste it into the SolidWorks macro editor and run `main`. It saves the parts and the assembly to `Documents\<project>`.

The full command reference is in the studio's **Reference** tab.
