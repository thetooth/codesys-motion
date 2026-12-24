# CODESYS single-axis motion control

Vibe coded CODESYS softmotion wrapper.

This is a fairly common thing in complex machines where you don't want to deal with the MC FBs directly. It provides a top level `AxisData` DUT that allows a clear view into the actual and desired state of the axis that is easily serializable for use in HMIs or SCADA systems. In addition the `AxisCtrl` FB provides a stripped down set of commonly used motion controls with a internal state machine that ensures ordered start up of the axis.

## Usage

Enable SoftMotion on the controller and configure an axis of type `AXIS_REF_SM3`. The library uses `SM3_Basic` 4.20.0.0 from the SoftMotion package. [Enable SoftMotion](https://content.helpme-codesys.com/en/CODESYS%20SoftMotion/_sm_cmd_enable_softmotion.html)

### Add AxisControl with an agent

1. Open the target project in CODESYS Development System 3.5. With the CODESYS Development System MCP Server add-on installed, choose **Tools → Enable MCP Server**, then **Tools → Configure MCP Client**. Use the bridge path shown there to connect your agent's MCP client. [Enable MCP Server](https://content.helpme-codesys.com/en/CODESYS%20Development%20System%20MCP%20Server/_idemcp_cmd_enable_mcp_server.html) · [Configure MCP Client](https://content.helpme-codesys.com/en/CODESYS%20Development%20System%20MCP%20Server/_idemcp_cmd_configure_mcp_client.html)
2. Give the agent access to this repository and point it to the [AxisControl MCP skill](skills/codesys-axiscontrol/SKILL.md) with a prompt like this.

   > Read `skills/codesys-axiscontrol/SKILL.md` in this repository. Use the CODESYS MCP server to add AxisControl as editable source to the `Application` application in my open project. Check that it compiles offline. Leave axis wiring and deployment for later.

The agent creates `AxisControl/Types` and adds the editable function block and its methods. To also wire up an instance, name the configured axis and its motion task and tell the agent which program owns the commands.

### CODESYS 4

1. Open your project's workspace and locate the application folder ending in `.iecapp`.
2. From [AxisControl.fbslib](AxisControl.fbslib), copy `AxisCtrl.fb.st`, the entire `AxisCtrl.fb.st^` folder, and the `Types` folder into that application folder. Keep the method folder beside the function block file and keep its trailing caret. The objects appear in the workspace as editable application sources. [CODESYS workspace file types](https://content.helpme-codesys.com/en/CODESYS%204/_c4_workspaces_and_file_types.html)
3. In the application's `Libraries.json`, make sure `SM3_Basic` is available with unqualified access. The [source library's Libraries.json](AxisControl.fbslib/Libraries.json) shows the reference. If the resolver reports missing placeholders, merge the applicable entries from its `placeholderOverrides` into the application's file and resolve again. Keep your application's existing library references and device-specific resolutions.

### CODESYS 3.5

1. In the device tree, select the application that owns the axis.
2. Under **Tools → Options → PLCopenXML**, enable **Import folder structure**. [CODESYS PLCopen XML options](https://content.helpme-codesys.com/en/CODESYS%20Development%20System/_cds_dlg_options_plcopenxml.html)
3. Choose **Project → Import PLCopenXML** and open [AxisControl.xml](dist/AxisControl.xml). Select all objects and import them. The import creates an `AxisControl` folder under the application, with the data types in `Types` and the methods under `AxisCtrl`. [CODESYS PLCopen XML import](https://content.helpme-codesys.com/en/CODESYS%20Development%20System/_cds_cmd_import_plcopenxml.html)
4. If you add `SM3_Basic` manually, open its **Properties** in the Library Manager and clear **Allow only qualified access to all identifiers**. The imported source uses SoftMotion identifiers such as `MC_Power` directly. [CODESYS library properties](https://content.helpme-codesys.com/en/CODESYS%20Development%20System/_cds_cmd_library_properties.html)

### Using the application objects

Create one `AxisData` and one `AxisCtrl` for each axis. Keep both non-retained and call the FB once per scan from the axis's motion task, including while stopped or faulted. Call `Bind(Axis := ..., Data := ...)` before issuing commands. The first call binds the pair. Calling `Bind` again with the same pair returns `TRUE` and preserves the controller state. A different axis or DUT returns `FALSE` and leaves the original binding in use. Before binding, command methods and the cyclic call return immediately. Route commands through a single owner in that task and give the FB exclusive control of the axis's motion and power blocks.

### Example

```iecst
// Declaration
VAR
    axisCtrlX       : AxisCtrl;
    startEdge       : R_TRIG;
    moveEdge        : R_TRIG;
    resetEdge       : R_TRIG;
    axisDataX       : AxisData := (
        MotionDynamics := (
            Acceleration := 100.0, Deceleration := 100.0, Jerk := 1000.0,
            StopDeceleration := 100.0, StopJerk := 1000.0
        )
    );
END_VAR
```

```iecst
IF NOT axisCtrlX.Bind(Axis := AxisX, Data := axisDataX) THEN
    axisCtrlX(); // Keep servicing the original pair if the binding is rejected.
    RETURN;
END_IF;

// Sample the pushbuttons every scan, including while stop or disable has priority.
startEdge(CLK := startPressed);
moveEdge(CLK := movePressed);
resetEdge(CLK := resetPressed);

IF disablePressed THEN
    axisCtrlX.Disable();
ELSIF stopPressed THEN
    axisCtrlX.Stop();
ELSIF resetEdge.Q THEN
    axisCtrlX.ResetFault();
ELSIF startEdge.Q THEN
    axisCtrlX.Start(Speed := 25.0);
ELSIF moveEdge.Q THEN
    axisCtrlX.MoveAbsolute(Position := 50.0, Speed := 25.0);
ELSE
    axisCtrlX.Jog(Forward := jogForward,
                Reverse := jogReverse, Speed := 5.0);
END_IF;

axisCtrlX();
// Read axisDataX.Actual after the call.
```

`AxisX` is the configured drive. Declare the application's command inputs and use axis-specific speed, acceleration, deceleration and jerk values. Gate the jog inputs with the application's jog permission and release logic.

Each press of Start, Move or Reset generates one request. A press made while Stop or Disable has priority is discarded. **The library itself DOES NOT provide interlocks.**

### Single-axis machine demo

Here's a more involved demo to give a better idea of how the API works.

Assume a finite SoftMotion axis named `AxisX` with a configured homing routine that references the axis at 0.0. For this demo, the four Boolean inputs can be set manually. `runPressed` and `stopPressed` are pushbuttons, `photoeyeBlocked` is true when the beam is blocked, and `safetyAsserted` is true when the E-stop or safety relay trips. That last input is status feedback from the independent safety system.

Press Run to start cycling. The axis homes if needed and moves to 0.0. Each cycle rapids to 200.0, feeds toward 250.0 *or* until the photoeye is tripped, rapids back to 200.0, then returns to 0.0. The cycle repeats automatically each time the axis returns to 0.0. Press Stop to finish the current cycle and remain idle at 0.0.

A safety assertion or axis fault cancels the cycle and clears the non-retained homed flag. Once the safety system permits operation and the wrapper reports a latched fault, a fresh Stop press requests fault acknowledgement.

Create this DUT and call `MachineDemo` once per scan in the axis motion task.

```iecst
{attribute 'qualified_only'}
{attribute 'strict'}
TYPE FeederStep :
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
PROGRAM MachineDemo
VAR CONSTANT
    rapidSpeed      : LREAL := 250.0; // Axis units/s
    feedSpeed       : LREAL := 10.0;
END_VAR
VAR
    runPressed      : BOOL;
    stopPressed     : BOOL;
    photoeyeBlocked : BOOL;
    safetyAsserted  : BOOL := TRUE;

    runWasReleased  : BOOL;
    stopEdge        : R_TRIG;
    step            : FeederStep := FeederStep.Idle;
    stopCycle       : BOOL;
    homed           : BOOL;
    moveDone        : BOOL;
    feeder       : AxisCtrl;
    feederData       : AxisData := (
        MotionDynamics := (
            Acceleration := 1000.0, Deceleration := 1000.0, Jerk := 1000.0,
            StopDeceleration := 100.0, StopJerk := 1000.0
        )
    );
END_VAR
```

```iecst
// Associate the axis data with the controller (only needs to be called once)
IF NOT feeder.Bind(Axis := AxisX, Data := feederData) THEN
    feeder();
    RETURN;
END_IF;

// Read the feedback published on the previous scan.
stopEdge(CLK := stopPressed);
moveDone := feeder.IsDone();

IF safetyAsserted THEN
    feeder.Disable();
    homed := FALSE;
    step := FeederStep.Idle;
ELSIF feederData.Actual.Fault <> AxisFault.None THEN
    homed := FALSE;
    step := FeederStep.Idle;
    IF stopEdge.Q AND feederData.Actual.State = AxisState.Faulted THEN
        feeder.ResetFault();
    ELSE
        feeder.Stop();
    END_IF;
ELSIF stopEdge.Q THEN
    stopCycle := TRUE;
ELSE
    CASE step OF
        FeederStep.Idle:
            stopCycle := FALSE;
            feeder.Enable();
            IF runPressed AND runWasReleased THEN
                step := FeederStep.Prepare;
            END_IF;

        FeederStep.Prepare:
            IF feederData.Actual.Ready THEN
                IF homed THEN
                    feeder.MoveAbsolute(Position := 0.0, Speed := rapidSpeed);
                    step := FeederStep.Start;
                ELSE
                    feeder.Home(ReferencePosition := 0.0);
                    step := FeederStep.Homing;
                END_IF;
            END_IF;

        FeederStep.Homing:
            IF moveDone THEN
                homed := TRUE;
                feeder.MoveAbsolute(Position := 0.0, Speed := rapidSpeed);
                step := FeederStep.Start;
            END_IF;

        FeederStep.Start:
            IF moveDone THEN
                feeder.MoveAbsolute(Position := 200.0, Speed := rapidSpeed);
                step := FeederStep.RapidIn;
            END_IF;

        FeederStep.RapidIn:
            IF moveDone THEN
                feeder.MoveAbsolute(Position := 250.0, Speed := feedSpeed);
                step := FeederStep.Feed;
            END_IF;

        FeederStep.Feed:
            IF photoeyeBlocked OR moveDone THEN
                feeder.MoveAbsolute(Position := 200.0, Speed := rapidSpeed);
                step := FeederStep.RapidOut;
            END_IF;

        FeederStep.RapidOut:
            IF moveDone THEN
                feeder.MoveAbsolute(Position := 0.0, Speed := rapidSpeed);
                step := FeederStep.RepeatCycle;
            END_IF;

        FeederStep.RepeatCycle:
            IF moveDone THEN
                IF stopCycle THEN
                    feeder.Stop();
                    step := FeederStep.Idle;
                ELSE
                    step := FeederStep.Start;
                END_IF;
            END_IF;

    END_CASE;
END_IF;

// Sample Run even while inhibited so a held button cannot restart the cycle.
runWasReleased := NOT runPressed;
feeder();
```

## Commands and feedback

| Method | Behavior |
| --- | --- |
| `Enable`, `Disable` | Request powered idle or disable the drive. Disabling during motion waits for the controlled stop before dropping the power request. |
| `Start`, `Stop` | Run at signed velocity or request a controlled stop with power retained. Motion requests also request power. |
| `Jog` | Call every scan with a positive speed and held direction inputs. Releasing both inputs or asserting both ends an active jog. |
| `Home`, `MoveAbsolute`, `MoveRelative` | Call once per move, using a rising edge for a held pushbutton. Each call creates a fresh command ID. Homing uses the drive's configured routine. Absolute moves use the shortest path on modulo axes, and relative moves use a signed distance. |
| `IsDone()` | Returns `TRUE` while `Actual.Result = AxisResult.Done` and `Actual.LastCommandId = Desired.CommandId`. Returns `FALSE` before binding. |
| `ResetFault` | Acknowledge a latched fault from `Faulted`. The method requests powered idle. The controller calls `MC_Reset` when the axis reports `ErrorStop` and clears wrapper faults once the axis is stationary or disabled and the power block is healthy. |

You can write `Desired` directly using the same contract. Set `Mode` and its parameters before the cyclic call. For each finite move, supply a new nonzero `CommandId`. Read `Actual.LastCommandId`, `LastMode`, and `Result` to track the last accepted move. Leave the ID unchanged after completion and the move executes only once. To acknowledge a fault directly, set `Mode := AxisMode.Idle` and change `ResetId` on the same scan while `Actual.State` is `Faulted`. Reset requests are consumed when sampled.

Changing the active motion mode, changing continuous speed or submitting a new finite command during motion goes through `MC_Stop`. The controller releases `MC_Stop.Execute` after `Done` and waits for standstill before accepting the latest demand. The controller captures `MotionDynamics` when it accepts a move, including `AxisDynamics.StopDeceleration` and `AxisDynamics.StopJerk`. [CODESYS MC_Stop behavior](https://content.helpme-codesys.com/en/libs/SM3_Basic/Current/SM3_Basic/POUs/Movement/MC_Stop.html)

`Actual` reports the wrapper state separately from PLCopen axis feedback. Check `StatusValid`, `PositionValid`, `VelocityValid` and `DriveErrorValid` before using the corresponding values. `Fault` and `ErrorId` preserve the first failure, with separate stop and reset error codes. Power is withdrawn if the controlled stop errors or power readiness is lost during motion. After acknowledgement, keep the demand in `Idle` until `Actual.Ready` is true, then issue a fresh motion request. The stop and disable commands are for process control. Machine safety functions must be handled by the machine's safety system. [CODESYS MC_Reset behavior](https://content.helpme-codesys.com/en/libs/SM3_Basic/Current/SM3_Basic/POUs/AdministrativeConfiguration/MC_Reset.html)

### Queued positioning

Issue the first move and its successors together, before the cyclic call. For example, replace the move branch in the first example with the following, and declare `accepted : BOOL;`.

```iecst
ELSIF moveEdge.Q AND axisDataX.Actual.Ready THEN
    axisCtrlX.MoveAbsolute(Position := 100.0, Speed := 50.0);
    accepted := axisCtrlX.QueueAbsolute(Position := 150.0, Speed := 10.0);
    IF accepted THEN
        accepted := axisCtrlX.QueueRelative(Distance := 25.0, Speed := 5.0, Blend := AxisBlend.Stop);
    END_IF;
    IF NOT accepted THEN
        axisCtrlX.Stop(); // Cancel the partial sequence before dispatch.
    END_IF;
```

Starting at zero, the axis aims to cross 100 at 10 units/s, stops at 150, then moves another 25 units. To finish at 150, omit the relative move. The optional `Blend` applies at the **start** of the appended move. Both methods default to `AxisBlend.Next`.

| AxisBlend | Requested speed at the junction |
| --- | --- |
| `Next` | Appended move's speed |
| `Previous` | Preceding move's speed |
| `Low` | Lower of the two |
| `High` | Higher of the two |
| `Stop` | Zero, then continue automatically |

Queue early. SoftMotion has one successor available for planning. A late append, a short segment or a reversal can limit the achievable junction speed. The sequence shares the dynamics captured at the first move. [SoftMotion blending behavior](https://content.helpme-codesys.com/en/CODESYS%20SoftMotion/_sm_buffermode_blending.html)

- Append once per segment to a pending or executing position command. The methods return `FALSE` if unbound, full, stopping, faulted, awaiting rearm, missing a position command, replacing an executing command, or given a nonpositive speed or unknown blend. Rejection leaves earlier accepted moves in place.
- `Actual.QueueCount` includes the successor submitted to SoftMotion and excludes the current move. `QueueFull` means all eight waiting positions are occupied. Check method returns for same-scan submissions.
- Use `IsDone()` to check completion of the whole sequence. It compares the original request ID with the desired ID so a previous `Done` cannot satisfy a new request awaiting acceptance. Each segment gets its own ID. `Actual.ActiveCommandId` is zero outside finite execution. `LastCompletedId` retains the most recent successful ID. `Result` stays `Running` until the final move finishes or the sequence is interrupted or fails.
- `Stop()`, disable, replacement commands and faults discard all successors. Reset never resumes them. Wait for `Actual.Ready` before starting a new sequence. An intentional `AxisBlend.Stop` is a programmed waypoint within the sequence.

## Regenerate the CODESYS 3 XML

The [CODESYS 4 workspace](codesys-motion.fbsws) contains the source used to generate the XML. To regenerate it after editing that source, start CODESYS 3 with the Scripting add-on and pass `--noUI` and `--runscript` pointing to the full path of [tools/export_axis_control.py](tools/export_axis_control.py). The script writes `dist/AxisControl.xml`. [CODESYS scripting command line](https://content.helpme-codesys.com/en/CODESYS%20Scripting/_cds_starting_script_via_command_line.html)

To generate distinct object names, pass `--scriptargs:'--prefix Acme'`. Import `dist/Acme_AxisControl.xml` to create an `Acme_AxisControl` folder and use names such as `Acme_AxisCtrl` and `Acme_AxisData` in your application.
