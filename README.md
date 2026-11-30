# CODESYS single-axis motion control

Select the application in the device tree, then import [AxisControl.export](AxisControl.export) with **Project → Import** in CODESYS 3.5. Select the DUTs and function block. Enable SoftMotion on the controller so the `SM3_Basic` library and its dependencies are available. The wrapper accepts a configured SoftMotion axis of type `AXIS_REF_SM3`. [CODESYS import instructions](https://content.helpme-codesys.com/en/CODESYS%20Development%20System/_cds_project_export_import.html) · [Enable SoftMotion](https://content.helpme-codesys.com/en/CODESYS%20SoftMotion/_sm_cmd_enable_softmotion.html)

Create one `ST_AxisControl` and one `FB_AxisControl` for each axis. Keep both non-retained and call the FB once per scan from the axis's motion task, including while stopped or faulted. Bind each instance to the same axis and DUT throughout operation. Route commands through a single owner in that task and give the FB exclusive control of the axis's motion and power blocks.

## Example

```iecst
// Declaration
VAR
    fbAxisX : FB_AxisControl;
    rtStart : R_TRIG;
    rtMove  : R_TRIG;
    rtReset : R_TRIG;
    stAxisX : ST_AxisControl := (
        MotionDynamics := (Acceleration := 100.0, Deceleration := 100.0, Jerk := 1000.0),
        StopDeceleration := 100.0,
        StopJerk := 1000.0
    );
END_VAR
```

```iecst
// Sample the pushbuttons every scan, including while stop or disable has priority.
rtStart(CLK := xStartPressed);
rtMove(CLK := xMovePressed);
rtReset(CLK := xResetPressed);

IF xDisable THEN
    fbAxisX.Disable(Demand := stAxisX.Desired);
ELSIF xStop THEN
    fbAxisX.Stop(Demand := stAxisX.Desired);
ELSIF rtReset.Q THEN
    fbAxisX.ResetFault(Demand := stAxisX.Desired);
ELSIF rtStart.Q THEN
    fbAxisX.Start(Demand := stAxisX.Desired, Speed := 25.0);
ELSIF rtMove.Q THEN
    fbAxisX.MoveAbsolute(Demand := stAxisX.Desired, Position := 50.0, Speed := 25.0);
ELSE
    fbAxisX.Jog(Demand := stAxisX.Desired, Forward := xJogForward,
                Reverse := xJogReverse, Speed := 5.0);
END_IF;

fbAxisX(Axis := AxisX, Control := stAxisX);
// Read stAxisX.Actual after the call.
```

`AxisX` is the configured drive. Declare the application's command inputs and use axis-specific speed, acceleration, deceleration and jerk values. Gate the jog inputs with the application's jog permission and release logic.

Each press of Start, Move or Reset generates one request. A press made while Stop or Disable has priority is discarded. Add the CODESYS Standard library if `R_TRIG` is unavailable. [CODESYS R_TRIG](https://content.helpme-codesys.com/en/libs/Standard/Current/Trigger/R_TRIG.html)

## Commands and feedback

| Method | Behavior |
| --- | --- |
| `Enable`, `Disable` | Request powered idle or disable the drive. Disabling during motion waits for the controlled stop before dropping the power request. |
| `Start`, `Stop` | Run at signed velocity or request a controlled stop with power retained. Motion requests also request power. |
| `Jog` | Call every scan with a positive speed and held direction inputs. Releasing both inputs or asserting both ends an active jog. |
| `Home`, `MoveAbsolute`, `MoveRelative` | Call once per move, using a rising edge for a held pushbutton. Each call creates a fresh command ID. Homing uses the drive's configured routine. Absolute moves use the shortest path on modulo axes, and relative moves use a signed distance. |
| `ResetFault` | Acknowledge a latched fault from `Faulted`. The method requests powered idle. The controller calls `MC_Reset` when the axis reports `ErrorStop` and clears wrapper faults once the axis is stationary or disabled and the power block is healthy. |

You can write `Desired` directly using the same contract. Set `Mode` and its parameters before the cyclic call. For each finite move, supply a new nonzero `CommandId`. Read `Actual.LastCommandId`, `LastMode`, and `Result` to track the last accepted move. Leave the ID unchanged after completion and the move executes only once. To acknowledge a fault directly, set `Mode := E_AxisMode.Idle` and change `ResetId` on the same scan while `Actual.State` is `Faulted`. Reset requests are consumed when sampled.

Changing the active motion mode, changing continuous speed or submitting a new finite command during motion goes through `MC_Stop`. The controller releases `MC_Stop.Execute` after `Done` and waits for standstill before accepting the latest demand. There is no command queue. Motion and stop dynamics are captured when a move is accepted. [CODESYS MC_Stop behavior](https://content.helpme-codesys.com/en/libs/SM3_Basic/Current/SM3_Basic/POUs/Movement/MC_Stop.html)

`Actual` reports the wrapper state separately from PLCopen axis feedback. Check `StatusValid`, `PositionValid`, `VelocityValid` and `DriveErrorValid` before using the corresponding values. `Fault` and `ErrorId` preserve the first failure, with separate stop and reset error codes. Power is withdrawn if the controlled stop errors or power readiness is lost during motion. After acknowledgement, keep the demand in `Idle` until `Actual.Ready` is true, then issue a fresh motion request. The stop and disable commands are for process control. Machine safety functions must be handled by the machine's safety system. [CODESYS MC_Reset behavior](https://content.helpme-codesys.com/en/libs/SM3_Basic/Current/SM3_Basic/POUs/AdministrativeConfiguration/MC_Reset.html)

The editable declarations and implementations are in [src](src). To regenerate the native export, start CODESYS with `--noUI` and `--runscript` pointing to the full path of `tools/export_axis_control.py`. [CODESYS scripting command line](https://content.helpme-codesys.com/en/CODESYS%20Scripting/_cds_starting_script_via_command_line.html)
