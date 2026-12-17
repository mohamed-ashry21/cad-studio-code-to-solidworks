# CAD Studio: Code to SolidWorks (AI-assisted)

> **🤖 Made with AI.** This tool was built together with Claude, an AI assistant by Anthropic. The AI wrote the code: the web studio, the design language and the SolidWorks VBA macro. I set the requirements, reviewed the results and tested the builds in SolidWorks 2025.

CAD Studio turns a design written in **Python or JavaScript** into native **SolidWorks** parts and assemblies. You describe parts, cuts, gears and joints in code, see the model update live in the browser, then build it in SolidWorks as ordinary sketch-and-extrude parts, an assembly and its mates.

![CAD Studio](media/studio_gimbal.png)

## How it works

![Pipeline](media/pipeline.png)

1. **Write the design** in JavaScript or Python, using a small set of CAD commands.
2. **CAD Studio** runs the code in the browser and draws the model in 3D, cuts included, with a slider for every joint and checks that stop a build when something doesn't fit.
3. The design is compiled into a **command list** (`design.txt`), one command per line.
4. The **CadStudio.bas** macro reads that list in SolidWorks and builds every part, then the assembly and its coincident, concentric and gear mates.

The result is regular SolidWorks files with a normal feature tree, so you can keep editing them in SolidWorks.

## Features

- **Two languages:** JavaScript, or Python running in the page through Pyodide
- **Fully parametric:** variables, loops and functions, so changing one number regenerates the whole design
- **Features:** blocks, cylinders and tubes, extruded outlines, involute spur gears, and cuts of each
- **Motion:** revolute and fixed joints, gear couplings, live joint sliders
- **Design checks:** `check()` rules that block the build when the design is invalid
- **Viewer:** show, ghost or hide each part, plus part, feature and size counts
- **SolidWorks output:** parts, assembly and mates saved to `Documents\<project>`

Full syntax: [docs/command-reference.md](docs/command-reference.md)

## Quick example

```js
project("Bracket")
const W = 40, T = 6, H = 60, L = 80

const bracket = part("bracket", "#4a6fa5")
  .box([0, L], [0, T], [-W / 2, W / 2])          // foot
  .box([0, T], [0, H], [-W / 2, W / 2])          // upright

const arm = part("arm", "#d9a441")
  .box([T / 2 - 60, T / 2], [H - 5, H + 5], [W / 2 + 1, W / 2 + 1 + T])
  .revolve(bracket, "hinge", "z", [T / 2, H], { min: -45, max: 120 })
```

## Examples

### Two-axis gimbal with a reticle seeker head

The main example: 25 parts, 6 joints and 3 gear pairs. It has pan and tilt axes with 2:1 gear reductions, and a seeker head with a lens, a spinning reticle driven by a NEMA 8 stepper, and its electronics. Every size is a parameter.

![Gimbal example](examples/gimbal/gimbal_motion.gif)

Details and files: [examples/gimbal](examples/gimbal)

### Hinged bracket

A 2-part L-bracket with a swinging arm: a short starting point for new designs.

![Bracket example](examples/bracket/studio.png)

## Repository structure

```
studio/index.html        # CAD Studio, a single self-contained web page
macro/CadStudio.bas      # SolidWorks VBA macro that builds any design
docs/                    # command reference
examples/gimbal/         # gimbal design (JS, Python, command list) and images
examples/bracket/        # bracket design (JS, Python)
media/                   # screenshots and the pipeline diagram
```

## Getting started

1. Open `studio/index.html` in a browser. It needs internet access to load three.js.
2. Load an example or write your own design. The model redraws as you type.
3. In SolidWorks, go to **Tools → Macro → New**, paste in `macro/CadStudio.bas` and save it.
4. In CAD Studio, press **Send to SolidWorks**. This copies a macro with your design built in. Paste it into the SolidWorks macro editor and run `main`.

Requires SolidWorks 2020 or later. Tested on SolidWorks 2025.
