# Drone Tank Hunter Game

A MATLAB App Designer tactical drone bombing game built on flight physics, multi-battery modelling, and alarm handling. Fly out from the base, bomb enemy tanks from up to `500 m` altitude, and return safely to base without running out of battery.

## Run the game

1. Clone or download the repository and set MATLAB's **Current Folder** to the project root.
2. Run `app1` in the MATLAB Command Window. To open the layout in App Designer, run `appdesigner('app1.mlapp')` and select **Run**.

Tested with MATLAB R2026b on Windows. Keep the folders beginning with `+` alongside `app1.mlapp`. MATLAB uses them as packages.

## Fly & fight

| Control | What it does |
| --- | --- |
| **W / S** | Accelerate forward up to `200 km/h` (`55.6 m/s`) or slow down and fly in reverse (`-90 km/h`) without turning around. Releasing **W/S** brakes rapidly (`45 m/s²`). Requires height `> 0 m`. |
| **A / D** | Turn left (`A`) or turn right (`D`) at `120 °/s`. |
| **Up / Down arrows** | Hold **Up** to climb (`+60 m/s`), hold **Down** to descend (`-60 m/s`), release to hold height (`0` to `500 m`). |
| **Space** | Drops a bomb straight down (when airborne `> 1 m`). You start with `100` bombs, and landing safely at **BASE** refills your bombs back to `100`. |
| **b b b** *(Easter egg)* | Triple-click **b** quickly while airborne to drop an **atom bomb** that destroys every enemy tank on the map. The drone survives **only** at `500 m` altitude! |
| **Power** | Switches the drone **Off** or **On**. When docked, landed, and **Off**, the batteries recharge automatically. |
| **Back to Home** | Flies the drone back to the docking station, lands, and turns **Power** **Off** to start charging. |
| **Restart Game** | Resets the `25` tanks, `100` bombs, score, crash state, and `100%` battery pack. |

- **All-Right HUD & Mini-Map:** The battlefield map fills the entire left side of the screen (nothing below it), while the right column holds the live **Mini-Map** (showing **BASE**, drone location/heading, and camera footprint), mission timer, **Speed** indicator (`km/h`), **Altitude** indicator, coordinates, return ETA, numeric **Total battery**, and the 3 individual battery bars.
- **Moving Visible Tanks & Altitude Zoom:** Flying low makes enemy tanks look large on the map; climbing toward `500 m` zooms out so tanks shrink in apparent size while widening your view. Alive tanks drive lengthwise along their longer axis as soon as they enter your camera view.
- **Time Score, Leaderboard & Crashing (Game Over):** Destroy enemy tanks and land safely at **BASE** (`<= 3 m/s`) to bank your score (`1000 × tanks + time bonus`, where faster runs earn a higher bonus) and refill bombs to `100`. Clearing all `25` tanks and landing safely automatically saves your run to the **Leaderboard** tab (`leaderboard.mat`), or you can save any safely docked partial run with **Save Docked Run**. The leaderboard records **Time Spent**, **Battery Charged (`%`)**, and **Bombs Used** alongside score. Hitting `0 m` elevation while flying (outside base or too fast), running out of battery mid-air, or failing to climb to `500 m` during an atom blast crashes the drone (`DroneCrashed` error alarm, **GAME OVER**, score `0`).
- **Fullscreen Mode:** The window is resizable and supports fullscreen, keeping the battlefield map as the largest part of the screen.

The battery starts at 100% across a 3-cell `6000 Wh` pack (`1000 Wh`, `2000 Wh`, `3000 Wh`). An error alarm activates at `<= 40%` (`BatteryLow`), and critical alarms activate at `<= 10%` (`BatteryCritical`) or when total battery drops below the level required to fly back home (`ReturnBatteryCritical`). The banner shows the highest-priority alarm and `+N` for additional active alarms. The **Alarm Logs** tab shows when each alarm was raised and how long it has been active. Return to the docking station to recharge above the thresholds and keep cleared alarm durations in the session history.

## Student exercises

Look for `STUDENT EXERCISE` in these files. You can edit and test these functions directly in MATLAB.

| Exercise | File | How to check it |
| --- | --- | --- |
| Prevent horizontal movement while landed. | [`updateDroneMotion.m`](updateDroneMotion.m) | Set Speed to 100 and hold an arrow key at ground level. The drone should stay in place. Climb and repeat to check that movement resumes. |
| Make climbs and descents ease in and out by limiting how quickly vertical speed can change. | [`updateDroneAltitude.m`](updateDroneAltitude.m) | Move from **Hold** to **Climb** and back. The drone should speed up and slow down gradually. Compare the response using two different time steps. |
| Make battery drain depend on the drone's flight state. | [`updateBatteryLevel.m`](updateBatteryLevel.m) | Compare battery use over the same amount of time while landed, hovering, and climbing. The app already passes altitude and measured horizontal and vertical speeds and accelerations to the function. |

## Project layout

- [`app1.mlapp`](app1.mlapp) contains the App Designer layout and connects the flight and battery timers.
- [`+controls/`](+controls) connects keyboard input and flight measurements to the student functions.
- [`+design/`](+design) contains the theme, drone drawing, and scrolling grid.
- [`+AlarmAttributes/`](+AlarmAttributes) holds alarm definitions. [`alarmRules.m`](alarmRules.m) supplies trigger conditions and priority order, and [`updateAlarmState.m`](updateAlarmState.m) tracks when alarms start and clear.

To add an alarm, use an existing definition in `+AlarmAttributes` as a template, give the new alarm a unique ID, and register it with a trigger condition in `alarmRules.m`.

---

## Beginner's Guide: How the Program Works

If you are new to MATLAB or App Designer, this section explains how every piece of the simulator fits together—from the moment you launch `app1` to every tick of the flight and battery loops.

### 1. The Big Picture (How a MATLAB App Works)

Unlike a basic script that runs from top to bottom and stops, a MATLAB app is **event-driven**:

1. **Setup once:** When you launch the app, it builds the window, creates the buttons/sliders/gauges, draws the drone and docking station, and starts two repeating clocks (**timers**).
2. **Wait and react:** After startup finishes, the app sits ready and responds automatically whenever:
   - One of the **two timers** ticks (`0.05 s` for flight/bomb physics, `1 s` for battery and alarms).
   - **You interact** with the UI (toggle **Power**, move with **WASD**, adjust speed/climb with arrow keys, press **Space** to bomb, click **Back to Home** or **Restart Game**, or resize to fullscreen).

#### What are the `+` folders?
In MATLAB, a folder whose name starts with `+` (like `+controls`, `+design`, and `+AlarmAttributes`) is a **package** (namespace). Instead of calling `bindDroneControls(app)` directly, MATLAB calls `controls.bindDroneControls(app)`. This keeps UI layout code, control wiring, and alarm definitions neatly separated.

---

### 2. Startup Flow (`startupFcn` in `app1.mlapp`)

When you type `app1` in the MATLAB Command Window, MATLAB runs the app's constructor, which calls `createComponents(app)` and then `startupFcn(app)` in this exact order:

1. **Build the visual skeleton (`createComponents`):** Creates the window (`UIFigure`), tabs (**Control** and **Alarm Logs**), flight map (`FlightAxes`), sliders (**Speed** and **Climb control**), **Altitude** gauge, **Total battery level** gauge, and alarm tables.
2. **Apply theme and fullscreen settings (`design.applyDroneTheme(app)`):** Enables window resizing/fullscreen (`Resize = 'on'`, `AutoResizeChildren = 'off'`), deletes the starter title text, recharge button, speed slider, starter altitude gauge, and climb control slider, hides the linear total-battery bar (so total battery shows as a number only), styles fonts/colors, and returns the banner color styles (`Normal` and `Alarm`).
3. **Draw the initial battery and alarm banner (`refreshDisplay(app)`):** Displays `100%` battery and `"No active alarms"`.
4. **Create the 1-second battery/alarm timer (`CountDownTimer`):** Configures a MATLAB `timer` (`ExecutionMode = 'fixedRate'`, `Period = 1`, `StartDelay = 1`) that calls `updateCountdown(app)` once every second.
5. **Attach flight controls, map, and right-column HUD (`controls.bindDroneControls(app)`):**
   - Spawns `25` enemy tanks via `createTankMap` and draws the **BASE**, tanks, drone, and bombing reticle at `[60, 30]` (`0.0 m, 0.0 m, 0.0 m`).
   - Builds the right-column **Mini-Map**, **Destroyed / Score**, **Bombs (`100 / 100`)**, **Mission**, **Location**, **Return to base**, **Speed (`km/h`)** & **Altitude** bars, numeric **Total battery**, 3 individual battery bars (`1000 Wh`, `2000 Wh`, `3000 Wh`), **Back to Home**, **Restart Game**, and **Power** (`Off`/`On`) switch, leaving nothing below the map.
   - Binds `SizeChangedFcn` (`updateLayout()`) so the map fills the entire left side of the screen at any window size or fullscreen.
   - Starts with **Power** set to `Off` (controls disabled until powered on).
   - Connects keyboard listeners (`WindowKeyPressFcn` and `WindowKeyReleaseFcn`) for **WASD**, **Up/Down**, and **Space**.
   - Creates the `0.05 s` flight timer (`flightTimer`) and returns a handle (`ReadFlightState`) so `CountDownTimer` can read the drone's latest telemetry.
6. **Start both timers:** Calls `start(countdownTimer)` and `start(flightTimer)`. The simulator is now live!

---

### 3. The Two Program Loops & Event Callbacks

```text
  STARTUP (startupFcn)
     │
     ├──► [Loop 1: flightTimer every 0.05 s (20 Hz)] ──► advanceFlight()
     │       ├─ W/S forward/reverse throttle & A/D turning + Up/Down climb
     │       ├─ updateDroneMotion()   ──► heading, speed (up to 200 km/h) & (X, Y)
     │       ├─ updateDroneAltitude() ──► fast Z climb/descent (±60 m/s, 0..500 m)
     │       ├─ Detect ground-hit crash, 0% mid-air, or <500 m atom blast -> GAME OVER
     │       ├─ Falling bombs (`g = 15 m/s^2`) ──► 12 m hit check or atom wipeout
     │       ├─ Move alive enemy tanks lengthwise while visible inside camera
     │       ├─ Check safe return at BASE (bank score) & charging (IsCharging)
     │       └─ Redraw zoom-scaled map, mini-map, Speed (km/h)/Altitude bars & HUD
     │
     └──► [Loop 2: CountDownTimer every 1.0 s (1 Hz)] ──► updateCountdown()
             ├─ Read live telemetry via ReadFlightState()
             ├─ updateBatteryLevel() ──► charge or drain 3-cell pack
             └─ refreshDisplay()     ──► update numeric total %, alarmRules() & logs

  USER EVENTS (run immediately whenever you interact)
     ├─ Window resized / fullscreen ──► updateLayout() (map fills left, HUD on right)
     ├─ Power switch changed        ──► syncPowerState() (turns controls on/off)
     ├─ W/S, A/D, Up/Down           ──► accelerate/reverse, turn, or climb/descend
     ├─ Space / bbb pressed         ──► drop normal bomb or atom bomb (airborne > 1 m)
     ├─ "Back to Home" clicked      ──► toggleReturnHome() (starts/cancels autopilot)
     └─ "Restart Game" clicked      ──► restartGame() (resets map, bombs, battery)
```

#### Why are there two separate loops?
- **Fast loop (`0.05 s` / 20 times per second):** Smooth motion, responsive keyboard steering, and gradual acceleration/deceleration need rapid updates so the drone glides smoothly across the screen.
- **Slow loop (`1 s` / once per second):** Battery percentage and alarm duration timers (`hh:mm:ss`) only need to tick once per second.

---

### 4. How Key Features Work

- **World Coordinates & Location in Meters:**
  - Inside the simulator, the docking station sits at `[60, 30]` on the plot grid, where `1 grid unit = 1 meter`.
  - Displayed coordinates subtract `[60, 30]` so the docking station is `(X = 0.0 m, Y = 0.0 m, Z = 0.0 m)`.
  - Directions use `[right, up]`: positive `X` is right, negative `X` is left, positive `Y` is up, negative `Y` is down, and `Z` is altitude (`0` to `500 m`).
  - The drone cannot move horizontally while `Z == 0` (on the ground).
- **Smooth Climbs & Descents (`updateDroneAltitude.m`):**
  - The climb target maps to `-60 m/s` (Descend), `0 m/s` (Hold), or `+60 m/s` (Climb).
  - Vertical speed can change by at most `40 m/s² * secondsPerStep` per tick, so takeoff and landing ease in and out rapidly.
- **Altitude-Based Tank Size & Bombing (`createDroneView.m`, `createTankMap.m`):**
  - `25` enemy tanks (`10 m × 6 m` hulls) spawn across `75–560 m` around base.
  - The camera half-width expands with height (`55 + 0.75 * Z` m), so tanks appear large close to the ground and shrink proportionally as you climb up to `500 m`.
  - Pressing **Space** drops a bomb (`100` total) from your current position; bombs fall under gravity (`15 m/s²`) and destroy any tanks within a `12 m` blast radius upon impact.
  - Land safely at **BASE** to bank your destroyed-tank count into your **Score** (max `25`); running out of battery mid-air crashes the drone (`Score: 0`).
- **Docking Station & Charging:**
  - The docking zone is a `5 m` radius around `(0, 0) m` (marked with the **BASE** pad and `H` circle).
  - Charging starts automatically whenever **all three** are true: the drone is within `5 m` of base, landed (`Z <= 0.01 m`), and **Power** is **Off**. The pad turns bright green while charging.
- **Multi-Battery Pack & Power Rules (`updateBatteryLevel.m`):**
  - The drone carries three batteries of different capacities: **Bat 1 (`1000 Wh`)**, **Bat 2 (`2000 Wh`)**, and **Bat 3 (`3000 Wh`)** (`6000 Wh` total).
  - **Charging:** All three batteries charge simultaneously at `50 Wh/s` each (`5.0%/s` for Bat 1, `2.5%/s` for Bat 2, `1.67%/s` for Bat 3), so smaller cells reach `100%` sooner while larger ones keep charging.
  - **Discharging (Power On):** Total power draw (in `Wh/s`) is split equally among all non-empty batteries:
    - **Landed idle (Power On):** `0.6 Wh/s`
    - **Hovering (airborne, zero motion):** `1.8 Wh/s` (minimal airborne rate)
    - **Flying / climbing / descending:** adds extra draw for horizontal speed (`0.15 × speed`), high-speed aerodynamic drag (`0.008 × speed²`), horizontal acceleration (`0.005 × accel`), climbing (`0.25 × climbSpeed`), descending (`0.08 × descentSpeed`), and upward vertical acceleration (`0.08 × vertAccel`).
  - **Zero-battery safety cutoff:** When total battery hits `0%`, **Speed** and **Climb control** are forced to `0` and disabled, **Back to Home** is disabled, arrow keys are ignored, and if airborne the drone descends to `0 m`.
- **Return-to-Base ETA, Required Battery & "Back to Home" Autopilot:**
  - `calculateReturnTime.m` estimates the seconds and battery `%` needed to climb to a `5 m` minimum safe transit altitude (if lower), fly horizontally to base (at `max(50%, Speed)`), and descend smoothly to `0 m`.
  - Clicking **Back to Home** turns power on if needed and steps through three automatic phases: **climb** (to `>= 5 m`) → **transit** (fly toward `(0, 0) m`, slowing down on the final step so it never overshoots) → **land** (descend to `0 m`, reset sliders, and switch **Power** **Off** so charging begins). Pressing any arrow key or clicking **Cancel Return** returns control to you immediately.
- **Alarms (`alarmRules.m` & `updateAlarmState.m`):**
  - **Critical Error (`DroneCrashed`, `HIGH` priority):** activates on hitting `0 m` while flying (outside base or too fast) or running out of battery mid-air (**GAME OVER**, score `0`).
  - **Error (`BatteryLow`, `MEDIUM` priority):** activates when total battery drops to `<= 40%`.
  - **Critical Error (`BatteryCritical`, `HIGH` priority):** activates when total battery drops to `<= 10%`.
  - **Critical Error (`ReturnBatteryCritical`, `HIGH` priority):** activates when total battery drops below the percentage required to fly back home.
  - `alarmRules.m` sorts alarms by priority (`HIGH` → `MEDIUM` → `LOW`) so the most urgent alarm always appears in the top banner (with `+N` if more than one alarm is active).
  - `updateAlarmState.m` records when each alarm started (`Raised at`), updates its live `Duration`, and moves it to **Cleared alarms** once the condition clears.

---

### 5. Guide to Every Important File

| File / Folder | Role | What It Does |
| --- | --- | --- |
| [`app1.mlapp`](app1.mlapp) | Main App (App Designer) | Builds the core window and runs `startupFcn` and `updateCountdown` (1 s battery/alarm loop). |
| [`+controls/bindDroneControls.m`](+controls/bindDroneControls.m) | Flight Controller & Game Loop | Handles **W/S** (fwd/rev), **A/D** (turn), **Up/Down** (climb), **Space** (bomb + base refill to `100`), **bbb** (atom bomb), mission timer, battery-charged & bombs-used tracking, time score, **Leaderboard** tab, right-column HUD (`km/h` speed, altitude, mini-map, numeric total battery), moving tanks, ground-hit crash/Game Over, **Back to Home**, **Restart Game**, and **Power**; runs `advanceFlight` (`0.05 s`). |
| [`leaderboardStore.m`](leaderboardStore.m) | Leaderboard Persistence | Syncs top 50 runs with Firebase Realtime Database (`firebaseConfig.m`) and caches offline in `leaderboard.mat`. |
| [`firebaseConfig.m`](firebaseConfig.m) | Firebase Settings | Holds the Firebase Realtime Database URL and timeout for MATLAB online sync. |
| [`web/`](web) | Live Leaderboard Website | Standalone web dashboard ([`public/index.html`](web/public/index.html), [`public/app.js`](web/public/app.js), [`public/styles.css`](web/public/styles.css), [`public/config.js`](web/public/config.js), [`database.rules.json`](web/database.rules.json)) with Administrator refresh, auto-refresh, delete, reset, and CSV export. |
| [`+design/applyDroneTheme.m`](+design/applyDroneTheme.m) | Window Theme & Fullscreen | Enables resizing/fullscreen (`AutoResizeChildren = 'off'`), removes unused starter widgets (including climb slider), hides the linear total-battery bar, and sets colors/fonts. |
| [`+design/createDroneView.m`](+design/createDroneView.m) | 2D Battlefield & Zoom | Draws the **BASE** docking pad, lengthwise-aligned moving tanks, drone, bombing reticle on top, falling bombs, and explosions; scales visible world size by altitude. |
| [`createTankMap.m`](createTankMap.m) | Tank Spawner | Generates `25` non-overlapping enemy tanks around the home base with individual speeds and turn behaviors. |
| [`updateDroneMotion.m`](updateDroneMotion.m) | Horizontal Physics | Turns heading via **A/D** (`120 °/s`) and integrates signed forward/reverse speed via **W/S** (`200 km/h` max forward, `-90 km/h` reverse, `45 m/s²` braking) without flipping heading on reverse. |
| [`updateDroneAltitude.m`](updateDroneAltitude.m) | Vertical Physics | Maps climb command to `-60..+60 m/s`, limits acceleration to `40 m/s²` for smooth easing, and clamps height to `0..500 m`. |
| [`updateBatteryLevel.m`](updateBatteryLevel.m) | Battery Model | Computes simultaneous multi-battery charging (`50 Wh/s` per cell) and flight-state discharging across the `6000 Wh` pack, returning the capacity-weighted total `%`. |
| [`calculateReturnTime.m`](calculateReturnTime.m) | Return ETA & Energy | Computes straight-line distance (`m`), estimated time (`s`), and required battery `%` to climb, cruise home, and land. |
| [`alarmRules.m`](alarmRules.m) | Alarm Conditions | Evaluates battery error (`<= 40%`) and critical error (`<= 10%` or below return requirement) thresholds and sorts alarms by priority. |
| [`updateAlarmState.m`](updateAlarmState.m) | Alarm Logger | Tracks raise timestamps, active durations, banner headline (`+N`), and cleared alarm history. |
| [`Alarm.m`](Alarm.m) & [`Priority.m`](Priority.m) | Alarm Blueprint & Levels | `Alarm` defines the required properties every alarm class must have; `Priority` defines `LOW`, `MEDIUM`, and `HIGH`. |
| [`+AlarmAttributes/`](+AlarmAttributes) | Alarm Definitions | Holds individual alarm classes (`BatteryLow.m`, `BatteryCritical.m`, `ReturnBatteryCritical.m`) with unique IDs, priorities, and messages. |

---

### 6. Online Leaderboard Setup (Firebase + Web Dashboard)

1. **Create a Firebase Realtime Database** in the Firebase Console and copy its database URL (e.g. `https://your-project-default-rtdb.europe-west1.firebasedatabase.app`).
2. **Apply Security Rules:** Paste the contents of [`web/database.rules.json`](web/database.rules.json) into **Realtime Database → Rules** so players can submit validated scores and only authenticated administrators can delete or reset entries.
3. **Connect MATLAB:** Paste your database URL into [`firebaseConfig.m`](firebaseConfig.m) (`DatabaseUrl`). Use the **Refresh** button on the **Leaderboard** tab anytime to pull scores from other players (falls back to `leaderboard.mat` when offline).
4. **Connect & Open the Website:** Paste the same URL into [`web/public/config.js`](web/public/config.js) (or set it in the browser via **Admin Login → Configure DB URL**), and open [`web/public/index.html`](web/public/index.html) (or run `firebase init` in `web/` with `public` as the Hosting directory and deploy to Firebase Hosting).
   - **Administrator Features:** Click **Admin Login** (uses Firebase Email/Password authentication restricted to `tadasb@gmail.com`, enforced in both the web UI and [`web/database.rules.json`](web/database.rules.json)) to unlock **Refresh Now**, **Auto-Refresh (10s)**, per-row **Delete**, **Reset Leaderboard**, **Configure DB URL**, and **Export CSV**.
