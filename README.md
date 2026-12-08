# MN Studio for MATLAB

MN Studio designs lossy L and C matching networks. A matching network is a chain of inductors and capacitors placed between a source and a load so that the source delivers as much power as it can into the load. This folder holds a MATLAB version of the web application `MN_Studio.html`. It does the same work, gives the same numbers, and looks nearly the same.

## Requirements

> **MN Studio needs MATLAB R2025a or a newer release.**
>
> **MN Studio also needs the Parallel Computing Toolbox.**

The Parallel Computing Toolbox is a MathWorks add-on product. MN Studio uses it to run its calculations on a background pool. A background pool is a set of worker threads that MATLAB keeps beside its main thread. Each worker runs one calculation at a time. The main thread draws the window and answers the mouse and keyboard. Because the calculations run on the workers, the window stays responsive while they run.

The launcher `MNStudio.m` checks both requirements before it opens the window. If MATLAB is older than R2025a, it stops with a message that names the release in use. If the Parallel Computing Toolbox is missing or not licensed, it stops with a message that explains how to add it. To add the toolbox, open the Add-On Explorer from the Home tab of MATLAB, or ask the license administrator.

No other toolbox is needed. The application is plain MATLAB code. It does not use compiled C code (MEX files) or embedded web pages.

## Starting the application

1. Start MATLAB R2025a or newer.
2. Change the current folder to the folder that holds `MNStudio.m`.
3. Type `MNStudio` in the Command Window and press Enter.

The window opens and solves the default problem at once, as the web page does. The application keeps the inputs between sessions in the MATLAB preferences, in a group named `MNStudio`.

## What the application does

The window has four workflows, which are the four tabs along the top. They are the same four workflows as in the web page.

**Single load** designs networks for one load impedance. The load impedance Z<sub>L</sub> is the complex impedance R + jX that the network must match. The workflow searches ladder networks for each requested number of elements N and each topology. A ladder network is a network whose elements alternate between series and shunt positions. A topology is the choice of element types. Low-pass uses series inductors and shunt capacitors, high-pass uses the reverse, and unconstrained allows either. For each case the workflow reports the transducer efficiency η<sub>tot</sub>, which is the fraction of the available source power that reaches the load. The pages show the impedance path on a Smith chart, which is the standard RF chart that places every impedance on a disk by its reflection coefficient. They also show efficiency maps, the closed-form limit for any ladder (a limit given by a formula rather than found by a search), a shortest-path solution on a grid found with Dijkstra's algorithm, and the circuit with its parts list and its SPICE netlist (a text description of the circuit for circuit simulators).

**Load set** designs one network for many load impedances at once, such as the states of a tunable antenna. The states come from files or from a range of R and X values. Each design method scores a network in a different way. The methods are the nominal state, the worst state, a percentile of the states, the average, and the yield above a target efficiency.

**Tolerance** runs a Monte Carlo analysis of one designed network. A Monte Carlo analysis draws many random sets of component values within their tolerances and computes the efficiency for each set. The pages show the spread of the results, the efficiency against tolerance, and which element matters most.

**Limits** maps the best efficiency that any ladder can reach, for every load on the Smith chart. Each pixel of the map is one load impedance. Its value comes from the optimal termination Z<sub>opt</sub>, which is the input impedance that gives the best efficiency for that load. Z<sub>opt</sub> has a closed form, which means a formula gives it. The map is therefore exact and not the result of a search.

The **Smith chart grid** slider in the top bar sets the number of grid points per axis. It applies to the Limits map, the efficiency maps, and the shortest-path (Dijkstra) solution, as in the web page.

## Speed

Speed and a responsive window were the main goals of this version. This section explains what made the program slow in MATLAB and what was done about it.

### What made MATLAB slow

The web page runs JavaScript, which a just-in-time compiler turns into fast machine code. The same arithmetic written in MATLAB, one number at a time, runs through the MATLAB interpreter. The interpreter adds a fixed cost to every operation on a single number, and that cost is much larger than the arithmetic itself. For example, computing the optimal termination Z<sub>opt</sub> (the input impedance that gives the best efficiency for a load) for one load took 1.4 ms in MATLAB and 0.1 ms in JavaScript. The Limits map at 181 × 181 points needs 32,761 such loads, so the first MATLAB version needed about 12 s for it even on the background pool.

The interpreter cost is small when one operation acts on a whole array of numbers. This is called vectorized code. The main changes below rewrite the slow parts as vectorized code or spread them across the workers.

### What was changed

1. **Limits map.** The function `mns.zoptMany` computes Z<sub>opt</sub> for many loads at once. The formulas for Z<sub>opt</sub> change form at a few fixed values of the load angle X/R. These values are called breakpoints, and they depend only on the source and the component losses. The function sorts the loads into groups whose load angle lies between the same two breakpoints, so that every load in a group follows the same sequence of steps. Each step then runs once for the whole group as array arithmetic. The steps, the candidates they produce, and the order in which the candidates are compared are those of the single-load function `mns.zopt`. The map at 181 × 181 points now takes about 3.3 s of computation instead of about 12 s. The load set uses the same function for the efficiency limit at each state.
2. **Single load.** The network search uses the Nelder-Mead method. The Nelder-Mead method is a search that moves a small set of trial points (a simplex) downhill on the objective, without derivatives. The search for each pair of N and topology starts from random points. All starting points come from one random number stream, as in the web page. The number of random draws that each search takes does not depend on any result. The function `mns.designPlan` therefore works out in advance where in the stream each search begins. The searches then run side by side on the workers, and the window shows the networks in the original order. The results are identical to running the searches one after another.
3. **Start-up.** The window is drawn before any calculation starts, so the workers do not take the processor away from the first drawing. The left panel of each workflow is built the first time that workflow is opened. The code that draws plots is loaded in small steps after the first solve, so the first visit to each page is fast and the window never waits on it.
4. **Drawing.** While results arrive, the page is redrawn at most every 0.25 s instead of once per result. When several networks arrive together, the list of networks is drawn once. The tooltip and the legends estimate their size from their text instead of asking the graphics system, which would wait for the screen to update at every mouse move.

### Measured times

All times were measured with MATLAB R2025b on a desktop computer with an Intel Core i5-8600 processor (6 cores), over a remote desktop connection. The background pool had 6 workers. A first launch is the first time the window opens in a MATLAB session. A warm run is a later run in the same session.

| Task | Time |
|---|---|
| Window open, first launch in a MATLAB session | 11 s to 16 s |
| Window open, later launches in the same session | about 5 s |
| Single load, default problem (N = 2 to 4, all topologies), first solve after launch | about 6 s (the web page also reports about 6 s for its first solve) |
| Single load, same problem, warm | 2 s to 3 s |
| Load set, 225 states, four methods | about 4 s |
| Tolerance, 5000 draws | about 1.2 s |
| Limits map 181 × 181, computation | about 3.3 s (first MATLAB version about 12 s) |
| Limits map 181 × 181, from the click to the finished page | 6 s to 7 s, with a coarse 41 × 41 map shown within about 1 s |
| Change of tab or page with no calculation running | median 0.04 s to 0.12 s, slowest 0.6 s |

Most of the first-launch time is spent by MATLAB itself, which starts its web-based graphics system the first time a window of this kind opens in a session. The Limits map remains slower than in the web page, which takes under 1 s. Most of the remaining cost is the arithmetic of the golden-section searches inside the computation of Z<sub>opt</sub> (the optimal termination). A golden-section search finds the maximum of a function of one variable by shrinking an interval around it by a fixed ratio at each step. The vectorized code already does these searches for all loads at once and with the same number of steps as the web page. A further large gain would need compiled code, which this version does not use.

## Quality assurance

The command below runs every test and prints the results. It also writes them to `tests/qa/results.xml` in the JUnit format, which is a standard XML format that test and build tools can read.

```matlab
runQA            % every suite, about 5 minutes, opens the window
runQA('engine')  % the suites without a window, about 1 minute
runQA('gui')     % only the interface suite, about 4 minutes
```

The interface suite starts the application with its default inputs. When it ends, it puts back any inputs that the user had saved.

### What the tests check

**EngineParityTest** compares the calculation functions with the JavaScript functions of the web page. The reference values in `tests/ref/reference.json` were produced by running the JavaScript of the production web page. The test covers the network gains and impedance paths, number formatting, the random number generator, the Nelder-Mead search, the closed-form efficiency, the upper bound, the optimal termination, the ladder searches, and the Dijkstra solution.

**WorkflowParityTest** compares whole workflows with the web page. It covers the efficiency maps, the Limits map, file reading, load sets, load set designs, the Monte Carlo analysis, the netlists, one complete Single load problem, and the contour lines.

**ZoptManyTest** compares the vectorized function `mns.zoptMany`, which computes the optimal termination Z<sub>opt</sub> for many loads at once, with the single-load function `mns.zopt`. It does so load by load over Limits grids, over random loads across six decades of resistance and reactance, and over loads placed exactly on the breakpoints (the load angles at which the formulas for Z<sub>opt</sub> change form). The comparison uses six combinations of source impedance and component quality factor. The quality factor Q of an inductor or capacitor is the ratio of its reactance to its loss resistance, so a lower Q means a lossier part.

**GuiTest** drives the application the way a user does, with the App Testing Framework of MATLAB. The App Testing Framework types into fields, presses buttons and tabs, and chooses from lists in the real window. A callback is the function that MATLAB runs when the user acts on a control. With the App Testing Framework every callback runs as it would for a user. The test runs each workflow from start to finish and checks each result against the calculation functions, which the two parity suites above check against the web page. It also checks the messages for wrong inputs, the Cancel button, the grid slider, the exports, the number of graphics objects and timers after repeated work, and the time that each tab and page takes to appear.

### Latest results

All 36 tests passed. The interface suite also reported the following.

* The networks shown in the window were identical to those of the calculation functions in every solve.
* The Limits map in the window was identical to the map computed directly.
* The Monte Carlo results in the window were identical, draw for draw, to the calculation functions.
* After three cycles of solving and changing pages, the number of graphics objects (1670) and the number of timers (7) had not changed.
* After Cancel, no further results arrived, and the next solve finished in about 5 s.

### Known differences from the web page

1. **The 5th percentile design of a load set can differ in the web page.** With the default range of load states, the web page in the Microsoft Edge browser reports the network "Shunt C 21 pF, Series C 5 pF" for the 5th percentile method. MATLAB reports "Series C 1.39 pF, Shunt C 2.78 pF". The two networks reach the same efficiency at every load state. The difference comes from the browser. The mathematical functions of Edge, such as the logarithm, round some results differently in the last binary digit, and that tiny difference sends the search to the other of the two equivalent networks. The JavaScript of the same web page, run in Node.js (a JavaScript engine outside the browser), gives exactly the MATLAB result.
2. **A few pixels of the Limits network-type map can differ.** The network-type view of the Limits map names the structure of the optimal network, such as inductors only or a constant-angle ride. For a small number of loads, two structures reach the same efficiency to within about one part in 10<sup>14</sup>. Rounding then decides which structure is named. Against the single-load function `mns.zopt` this happens for at most 0.24 % of the test loads, all at the rim of the chart and at a very low quality factor Q (the ratio of reactance to loss resistance of a part). The efficiency values agree in every case. Against the reference map of the web page, every pixel agrees.
3. **The first window of a MATLAB session takes longer to open.** See the table of measured times above.

## Folder contents

| Path | Contents |
|---|---|
| `MNStudio.m` | The launcher. It checks the requirements and opens the window. |
| `runQA.m` | Runs the tests. |
| `+mns/` | The calculation functions, which are ports of the JavaScript engine of the web page. |
| `+mns/+ui/` | The window, the four workflows, and their pages. |
| `+mns/+ui/+work/` | The calculations that run on the background pool. |
| `tests/` | The test suites and the reference values from the web page. |
| `tests/qa/` | Screenshots of the web page (`web`) and of MATLAB (`matlab`) for visual comparison. |
| `tools/` | Scripts used during development for timing and screenshots. They are not needed to run the application. |
