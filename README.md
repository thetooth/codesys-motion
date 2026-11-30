# CODESYS single-axis motion control

Vibe coded CODESYS softmotion wrapper.

This is a fairly common thing in complex machines where you don't want to deal with the MC FBs directly. It provides a top level `ST_AxisControl` DUT that allows a clear view into the actual and desired state of the axis that is easily serializable for use in HMIs or SCADA systems. In addition the `FB_AxisControl` FB provides a stripped down set of commonly used motion controls with a internal state machine that ensures ordered start up of the axis.

## Usage

Select the application in the device tree, then import [AxisControl.export](AxisControl.export) with **Project → Import** in CODESYS 3.5. Select the DUTs and function block. Enable SoftMotion on the controller so the `SM3_Basic` library and its dependencies are available. The wrapper accepts a configured SoftMotion axis of type `AXIS_REF_SM3`. [CODESYS import instructions](https://content.helpme-codesys.com/en/CODESYS%20Development%20System/_cds_project_export_import.html) · [Enable SoftMotion](https://content.helpme-codesys.com/en/CODESYS%20SoftMotion/_sm_cmd_enable_softmotion.html)

Create one `ST_AxisControl` and one `FB_AxisControl` for each axis. Keep both non-retained and call the FB once per scan from the axis's motion task, including while stopped or faulted. Bind each instance to the same axis and DUT throughout operation. Route commands through a single owner in that task and give the FB exclusive control of the axis's motion and power blocks.

### Example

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

Each press of Start, Move or Reset generates one request. A press made while Stop or Disable has priority is discarded. **The library itself DOES NOT provide interlocks.**

### Single-axis machine demo

Here's a more involved demo to give a better idea of how the API works.

Assume a finite SoftMotion axis named `AxisX` with a configured homing routine that references the axis at 0.0. For this demo, the four Boolean inputs can be set manually. `xRun` and `xStop` are pushbuttons, `xPhotoeye` is true when the beam is blocked, and `xSafetyAsserted` is true when the E-stop or safety relay trips. That last input is status feedback from the independent safety system.

Press Run to start cycling. The axis homes if needed and moves to 0.0. Each cycle rapids to 200.0, feeds toward to 250.0 *or* until the photoeye is tripped, rapids back to 200.0, then returns to 0.0. The cycle repeats automatically each time the axis returns to 0.0. Press Stop to finish the current cycle and remain idle at 0.0.

A safety assertion or axis fault cancels the cycle and clears the non-retained homed flag. Once the safety system permits operation and the wrapper reports a latched fault, a fresh Stop press requests fault acknowledgement.

Create this DUT and call `PRG_MachineDemo` once per scan in the axis motion task.

```iecst
{attribute 'qualified_only'}
{attribute 'strict'}
TYPE E_MachineStep :
(
    Idle,
    Prepare,
    Homing,
    Start,
    RapidIn,
    Feed,
    RapidOut,
    RepeatCycle
);
END_TYPE
```

```iecst
PROGRAM PRG_MachineDemo
VAR CONSTANT
    cRapidSpeed : LREAL := 250.0; // Axis units/s
    cFeedSpeed  : LREAL := 10.0;
END_VAR
VAR
    xRun            : BOOL;
    xStop           : BOOL;
    xPhotoeye       : BOOL;
    xSafetyAsserted : BOOL := TRUE;

    xRunWasReleased : BOOL;
    rtStop          : R_TRIG;
    eStep           : E_MachineStep := E_MachineStep.Idle;
	xStopCycle		: BOOL;
    xHomed          : BOOL;
    xMoveDone       : BOOL;
    fbAxisX         : FB_AxisControl;
    stAxisX         : ST_AxisControl := (
        MotionDynamics := (Acceleration := 1000.0, Deceleration := 1000.0, Jerk := 1000.0),
        StopDeceleration := 100.0,
        StopJerk := 1000.0
    );
END_VAR
```

```iecst
// Implementation. Read the feedback published on the previous scan.
rtStop(CLK := xStop);
xMoveDone := stAxisX.Actual.Result = E_AxisResult.Done AND
             stAxisX.Actual.LastCommandId = stAxisX.Desired.CommandId;

IF xSafetyAsserted THEN
    fbAxisX.Disable(Demand := stAxisX.Desired);
    xHomed := FALSE;
    eStep := E_MachineStep.Idle;
ELSIF stAxisX.Actual.Fault <> E_AxisFault.None THEN
    xHomed := FALSE;
    eStep := E_MachineStep.Idle;
    IF rtStop.Q AND stAxisX.Actual.State = E_AxisState.Faulted THEN
        fbAxisX.ResetFault(Demand := stAxisX.Desired);
    ELSE
        fbAxisX.Stop(Demand := stAxisX.Desired);
    END_IF;
ELSIF rtStop.Q THEN
    xStopCycle := TRUE;
ELSE
    CASE eStep OF
        E_MachineStep.Idle:
			xStopCycle := FALSE;
            fbAxisX.Enable(Demand := stAxisX.Desired);
            IF xRun AND xRunWasReleased THEN
                eStep := E_MachineStep.Prepare;
            END_IF;

        E_MachineStep.Prepare:
            IF stAxisX.Actual.Ready THEN
                IF xHomed THEN
                    fbAxisX.MoveAbsolute(Demand := stAxisX.Desired, Position := 0.0, Speed := cRapidSpeed);
                    eStep := E_MachineStep.Start;
                ELSE
                    fbAxisX.Home(Demand := stAxisX.Desired, ReferencePosition := 0.0);
                    eStep := E_MachineStep.Homing;
                END_IF;
            END_IF;

        E_MachineStep.Homing:
            IF xMoveDone THEN
                xHomed := TRUE;
                fbAxisX.MoveAbsolute(Demand := stAxisX.Desired, Position := 0.0, Speed := cRapidSpeed);
                eStep := E_MachineStep.Start;
            END_IF;

        E_MachineStep.Start:
            IF xMoveDone THEN
                fbAxisX.MoveAbsolute(Demand := stAxisX.Desired, Position := 200.0, Speed := cRapidSpeed);
                eStep := E_MachineStep.RapidIn;
            END_IF;

        E_MachineStep.RapidIn:
            IF xMoveDone THEN
                fbAxisX.MoveAbsolute(Demand := stAxisX.Desired, Position := 250.0, Speed := cFeedSpeed);
                eStep := E_MachineStep.Feed;
            END_IF;

        E_MachineStep.Feed:
            IF xPhotoeye OR xMoveDone THEN
                fbAxisX.MoveAbsolute(Demand := stAxisX.Desired, Position := 200.0, Speed := cRapidSpeed);
                eStep := E_MachineStep.RapidOut;
            END_IF;

        E_MachineStep.RapidOut:
            IF xMoveDone THEN
                fbAxisX.MoveAbsolute(Demand := stAxisX.Desired, Position := 0.0, Speed := cRapidSpeed);
                eStep := E_MachineStep.RepeatCycle;
            END_IF;

        E_MachineStep.RepeatCycle:
            IF xMoveDone THEN
                IF xStopCycle THEN
					fbAxisX.Stop(Demand := stAxisX.Desired);
                	eStep := E_MachineStep.Idle;
				ELSE
					eStep := E_MachineStep.Start;
				END_IF;
            END_IF;
			
    END_CASE;
END_IF;

// Sample Run even while inhibited so a held button cannot restart the cycle.
xRunWasReleased := NOT xRun;
fbAxisX(Axis := AxisX, Control := stAxisX);
```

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
