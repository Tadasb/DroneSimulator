# Drone Simulation

A MATLAB App Designer project for practising flight simulation, battery modelling, and alarm handling. The app supplies the controls, graphics, and timers. Students implement the exercises in three MATLAB functions.

## Run the simulator

1. Clone or download the repository and set MATLAB's **Current Folder** to the project root.
2. Run `app1` in the MATLAB Command Window. To open the layout in App Designer, run `appdesigner('app1.mlapp')` and select **Run**.

Tested with MATLAB R2026b on Windows. Keep the folders beginning with `+` alongside `app1.mlapp`. MATLAB uses them as packages.

## Fly the drone

| Control | What it does |
| --- | --- |
| **Speed** | Sets the horizontal travel rate from 0 to 100. At 0, the drone stays idle on the grid. |
| **Arrow keys** | Hold a key to move in that direction. Release it to stop. The grid scrolls as you fly. |
| **Climb control** | Move left to descend, center it to hold height, or move right to climb. The altitude gauge shows height from 0 to 30 m. |
| **Recharge +10%** | Adds 10 percentage points to the battery, up to 100%. |

The battery starts at 100% and drains one percentage point per second in the starter version. Below 99%, both test alarms activate. The banner shows the highest-priority alarm and `+1` for the other. The **Alarm Logs** tab shows when each alarm was raised and how long it has been active. Recharge to 99% or higher to clear the alarms and keep their final durations in the session history.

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
