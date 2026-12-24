FUNCTION_BLOCK AxisCtrl
VAR CONSTANT
    capacity : UINT := 8;
END_VAR
VAR
    boundAxis           : REFERENCE TO AXIS_REF_SM3;
    boundData           : REFERENCE TO AxisData;
    bindingSet          : BOOL;

    powerControl        : MC_Power;
    readStatus          : MC_ReadStatus;
    readPosition        : MC_ReadActualPosition;
    readVelocity        : MC_ReadActualVelocity;
    readAxisError       : MC_ReadAxisError;
    homeAxis            : MC_Home;
    absoluteMotion      : ARRAY[0..2] OF MC_MoveAbsolute;
    relativeMotion      : ARRAY[0..2] OF MC_MoveRelative;
    moves               : ARRAY[0..capacity-1] OF AxisDemand;
    buffers             : ARRAY[0..capacity-1] OF MC_BUFFER_MODE;
    head, count         : UINT;
    queueRootId         : UDINT;
    queueRootMode       : AxisMode;
    issuedId            : UDINT;
    rootMode            : AxisMode;
    slot                : UINT;
    activeBuffer        : MC_BUFFER_MODE;
    lastCompletedId     : UDINT;
    velocityMotion      : MC_MoveVelocity;
    stopMotion          : MC_Stop;
    resetAxis           : MC_Reset;

    state               : AxisState;
    fault               : AxisFault;
    lastMode            : AxisMode;
    result              : AxisResult;
    errorId             : SMC_ERROR;
    stopErrorId         : SMC_ERROR;
    resetErrorId        : SMC_ERROR;
    activeDemand        : AxisDemand;
    activeDynamics      : AxisDynamics;
    runVelocity         : LREAL;
    runDirection        : MC_DIRECTION;
    lastFiniteCommandId : UDINT;
    lastResetId         : UDINT;
    stopReleased        : BOOL;
    forcePowerOff       : BOOL;
    requireIdle         : BOOL;
    rearmMotion         : BOOL;
END_VAR
VAR_TEMP
    demand              : AxisDemand;
    powerRequested      : BOOL;
    resetRequested      : BOOL;
    finiteMove          : BOOL;
    continuousMove      : BOOL;
    motionRequested     : BOOL;
    executeHome         : BOOL;
    positioning         : BOOL;
    index, offset       : UINT;
    segment             : AxisDemand;
    buffer              : MC_BUFFER_MODE;
    segmentDone         : BOOL;
    successorDone       : BOOL;
    executeAbsolute     : BOOL;
    executeRelative     : BOOL;
    executeVelocity     : BOOL;
    executeStop         : BOOL;
    executeReset        : BOOL;
    moveDone            : BOOL;
    moveAborted         : BOOL;
    moveError           : BOOL;
    moveErrorId         : SMC_ERROR;
END_VAR

IF NOT IsBound() THEN
    RETURN;
END_IF;

demand := boundData.Desired;
IF demand.CommandId <> queueRootId OR demand.Mode <> queueRootMode THEN
    count := 0;
END_IF;
executeReset := FALSE;
moveDone := FALSE;
moveAborted := FALSE;
moveError := FALSE;
resetRequested := demand.ResetId <> lastResetId;
lastResetId := demand.ResetId;

powerRequested := NOT forcePowerOff AND
    (demand.Mode <> AxisMode.Disabled OR
     state = AxisState.Executing OR state = AxisState.Stopping);
powerControl(Axis := boundAxis, Enable := TRUE, bRegulatorOn := powerRequested, bDriveStart := powerRequested);
readStatus(Axis := boundAxis, Enable := TRUE);
readPosition(Axis := boundAxis, Enable := TRUE);
readVelocity(Axis := boundAxis, Enable := TRUE);
readAxisError(Axis := boundAxis, Enable := TRUE);

finiteMove := demand.Mode = AxisMode.Home OR demand.Mode = AxisMode.Absolute OR
    demand.Mode = AxisMode.Relative;
continuousMove := demand.Mode = AxisMode.Velocity OR
    demand.Mode = AxisMode.JogForward OR demand.Mode = AxisMode.JogReverse;
motionRequested := continuousMove OR
    (finiteMove AND demand.CommandId <> 0 AND demand.CommandId <> lastFiniteCommandId);

// Read the physical axis before arming any motion block.
IF state <> AxisState.Faulted AND state <> AxisState.Resetting THEN
    IF readStatus.Valid AND readStatus.ErrorStop THEN
        Trip(Source := AxisFault.AxisErrorStop, Code := SMC_ERROR.SMC_NO_ERROR);
    ELSIF readStatus.Valid AND readStatus.Stopping AND state <> AxisState.Stopping THEN
        count := 0;
        IF state = AxisState.Executing THEN
            Trip(Source := AxisFault.UnexpectedAbort, Code := SMC_ERROR.SMC_NO_ERROR);
        END_IF;
    ELSIF NOT powerControl.Status AND
        (state = AxisState.Executing OR
         (state = AxisState.Stopping AND NOT stopReleased)) THEN
        forcePowerOff := TRUE;
        Trip(Source := AxisFault.PowerLost, Code := SMC_ERROR.SMC_NO_ERROR);
    ELSIF powerControl.Error THEN
        Trip(Source := AxisFault.Power, Code := powerControl.ErrorID);
    ELSIF readStatus.Error OR (NOT readStatus.Valid AND state = AxisState.Executing) THEN
        Trip(Source := AxisFault.ReadStatus, Code := readStatus.ErrorID);
    END_IF;
END_IF;

CASE state OF
    AxisState.Disabled, AxisState.Disabling, AxisState.Enabling, AxisState.Ready:
        IF NOT powerRequested THEN
            IF readStatus.Valid AND readStatus.Disabled AND NOT powerControl.bRegulatorRealState THEN
                state := AxisState.Disabled;
            ELSE
                state := AxisState.Disabling;
            END_IF;
        ELSIF powerControl.Status AND readStatus.Valid AND readStatus.StandStill THEN
            state := AxisState.Ready;
            IF demand.Mode = AxisMode.Idle THEN
                requireIdle := FALSE;
            END_IF;
            IF motionRequested AND NOT requireIdle AND NOT rearmMotion THEN
                IF NOT (boundData.MotionDynamics.StopDeceleration > 0.0 AND
                        boundData.MotionDynamics.StopJerk > 0.0)
                    OR (demand.Mode <> AxisMode.Home AND
                        NOT (boundData.MotionDynamics.Acceleration > 0.0 AND
                             boundData.MotionDynamics.Deceleration > 0.0 AND
                             boundData.MotionDynamics.Jerk > 0.0 AND
                             (demand.Velocity > 0.0 OR
                              (demand.Mode = AxisMode.Velocity AND demand.Velocity < 0.0)))) THEN
                    Trip(Source := AxisFault.InvalidRequest, Code := SMC_ERROR.SMC_NO_ERROR);
                ELSE
                    activeDemand := demand;
                    rootMode := demand.Mode;
                    activeBuffer := MC_BUFFER_MODE.Aborting;
                    IF finiteMove AND count = 0 THEN
                        issuedId := demand.CommandId;
                    END_IF;
                    activeDynamics := boundData.MotionDynamics;
                    runVelocity := ABS(demand.Velocity);
                    runDirection := MC_DIRECTION.positive;
                    IF demand.Mode = AxisMode.JogReverse OR demand.Velocity < 0.0 THEN
                        runDirection := MC_DIRECTION.negative;
                    END_IF;
                    lastMode := demand.Mode;
                    IF finiteMove THEN
                        lastFiniteCommandId := demand.CommandId;
                    ELSE
                        activeDemand.CommandId := 0;
                    END_IF;
                    result := AxisResult.Running;
                    state := AxisState.Executing;
                END_IF;
            END_IF;
        ELSE
            state := AxisState.Enabling;
        END_IF;

    AxisState.Executing:
        IF demand.Mode <> rootMode OR
            (finiteMove AND demand.CommandId <> lastFiniteCommandId) OR
            (continuousMove AND demand.Velocity <> activeDemand.Velocity) THEN
            count := 0;
            result := AxisResult.Interrupted;
            stopReleased := FALSE;
            state := AxisState.Stopping;
        END_IF;

    AxisState.Stopping:
        IF stopReleased AND readStatus.Valid AND readStatus.StandStill THEN
            IF fault <> AxisFault.None THEN
                state := AxisState.Faulted;
            ELSE
                // Select the next request on the following scan, after the stop is released.
                state := AxisState.Ready;
            END_IF;
        END_IF;

    AxisState.Faulted:
        IF resetRequested AND demand.Mode = AxisMode.Idle AND readStatus.Valid THEN
            resetErrorId := SMC_ERROR.SMC_NO_ERROR;
            IF readStatus.ErrorStop THEN
                state := AxisState.Resetting;
                executeReset := TRUE;
            ELSIF (readStatus.StandStill OR readStatus.Disabled) AND NOT powerControl.Error THEN
                ClearFault();
            END_IF;
        END_IF;

    AxisState.Resetting:
        IF resetAxis.Error THEN
            resetErrorId := resetAxis.ErrorID;
            state := AxisState.Faulted;
        ELSIF resetAxis.Done AND readStatus.Valid AND NOT readStatus.ErrorStop THEN
            ClearFault();
        ELSE
            executeReset := TRUE;
        END_IF;
END_CASE;

// All motion blocks are called every scan, including after interruption.
rearmMotion := FALSE;
executeHome := state = AxisState.Executing AND activeDemand.Mode = AxisMode.Home;
positioning := state = AxisState.Executing AND
    (activeDemand.Mode = AxisMode.Absolute OR activeDemand.Mode = AxisMode.Relative);
executeVelocity := state = AxisState.Executing AND NOT (executeHome OR positioning);
executeStop := state = AxisState.Stopping AND NOT stopReleased;

homeAxis(Axis := boundAxis, Execute := executeHome, Position := activeDemand.Position);

// Call in trajectory order. Keep the FIFO head until promotion, so the
// successor retains its instance, Execute level and parameters across scans.
// The third pair receives a low scan before reuse even on consecutive handoffs.
successorDone := FALSE;
FOR offset := 0 TO 2 DO
    index := (slot + offset) MOD 3;
    segment := activeDemand;
    buffer := activeBuffer;
    IF offset = 1 AND count > 0 THEN
        segment := moves[head];
        buffer := buffers[head];
    END_IF;
    executeAbsolute := FALSE;
    executeRelative := FALSE;
    IF positioning AND NOT moveError AND NOT moveAborted AND
        (offset = 0 OR (offset = 1 AND count > 0)) THEN
        executeAbsolute := segment.Mode = AxisMode.Absolute;
        executeRelative := segment.Mode = AxisMode.Relative;
    END_IF;
    absoluteMotion[index](Axis := boundAxis, Execute := executeAbsolute, Position := segment.Position,
        Velocity := segment.Velocity, Acceleration := activeDynamics.Acceleration,
        Deceleration := activeDynamics.Deceleration, Jerk := activeDynamics.Jerk,
        Direction := MC_DIRECTION.shortest, BufferMode := buffer);
    relativeMotion[index](Axis := boundAxis, Execute := executeRelative, Distance := segment.Distance,
        Velocity := segment.Velocity, Acceleration := activeDynamics.Acceleration,
        Deceleration := activeDynamics.Deceleration, Jerk := activeDynamics.Jerk,
        BufferMode := buffer);
    IF executeAbsolute OR executeRelative THEN
        IF executeAbsolute THEN
            segmentDone := absoluteMotion[index].Done;
            moveAborted := absoluteMotion[index].CommandAborted;
            moveError := absoluteMotion[index].Error;
            moveErrorId := absoluteMotion[index].ErrorID;
        ELSE
            segmentDone := relativeMotion[index].Done;
            moveAborted := relativeMotion[index].CommandAborted;
            moveError := relativeMotion[index].Error;
            moveErrorId := relativeMotion[index].ErrorID;
        END_IF;
        IF offset = 0 THEN
            moveDone := segmentDone;
        ELSE
            successorDone := segmentDone;
        END_IF;
    END_IF;
END_FOR;
velocityMotion(Axis := boundAxis, Execute := executeVelocity, Velocity := runVelocity,
    Acceleration := activeDynamics.Acceleration, Deceleration := activeDynamics.Deceleration,
    Jerk := activeDynamics.Jerk, Direction := runDirection, BufferMode := MC_BUFFER_MODE.Aborting);
stopMotion(Axis := boundAxis, Execute := executeStop, Deceleration := activeDynamics.StopDeceleration,
    Jerk := activeDynamics.StopJerk);
resetAxis(Axis := boundAxis, Execute := executeReset);

// Positioning results were collected in trajectory order. CommandAborted from a planned stop is expected.
IF executeHome THEN
    moveDone := homeAxis.Done;
    moveAborted := homeAxis.CommandAborted;
    moveError := homeAxis.Error;
    moveErrorId := homeAxis.ErrorID;
ELSIF executeVelocity THEN
    moveAborted := velocityMotion.CommandAborted;
    moveError := velocityMotion.Error;
    moveErrorId := velocityMotion.ErrorID;
END_IF;

IF moveError THEN
    Trip(Source := AxisFault.Motion, Code := moveErrorId);
ELSIF moveAborted THEN
    Trip(Source := AxisFault.UnexpectedAbort, Code := SMC_ERROR.SMC_NO_ERROR);
ELSIF moveDone THEN
    // At most two blocks can finish together (for example, a zero distance).
    FOR offset := 0 TO 1 DO
        lastCompletedId := activeDemand.CommandId;
        IF count = 0 THEN
            result := AxisResult.Done;
            rearmMotion := TRUE;
            state := AxisState.Ready;
            EXIT;
        END_IF;
        activeDemand := moves[head];
        activeBuffer := buffers[head];
        lastMode := activeDemand.Mode;
        slot := (slot + 1) MOD 3;
        head := (head + 1) MOD capacity;
        count := count - 1;
        IF offset = 1 THEN
            // No block was submitted beyond the completed pair.
            activeBuffer := MC_BUFFER_MODE.Aborting;
        ELSIF NOT successorDone THEN
            EXIT;
        END_IF;
    END_FOR;
END_IF;

IF executeStop THEN
    IF stopMotion.Error THEN
        stopErrorId := stopMotion.ErrorID;
        forcePowerOff := TRUE;
        Trip(Source := AxisFault.Stop, Code := stopMotion.ErrorID);
    ELSIF stopMotion.Done THEN
        stopReleased := TRUE;
    END_IF;
END_IF;

boundData.Actual.State := state;
boundData.Actual.ActiveMode := activeDemand.Mode;
IF state <> AxisState.Executing AND state <> AxisState.Stopping THEN
    boundData.Actual.ActiveMode := AxisMode.Idle;
END_IF;
boundData.Actual.Ready := state = AxisState.Ready AND powerRequested AND
    demand.Mode <> AxisMode.Disabled AND powerControl.Status AND
    readStatus.Valid AND readStatus.StandStill AND NOT requireIdle AND NOT rearmMotion;
boundData.Actual.RearmRequired := requireIdle;
boundData.Actual.PowerReady := powerControl.Status;
boundData.Actual.RegulatorOn := powerControl.bRegulatorRealState;
boundData.Actual.StatusValid := readStatus.Valid;
boundData.Actual.Disabled := readStatus.Valid AND readStatus.Disabled;
boundData.Actual.Standstill := readStatus.Valid AND readStatus.StandStill;
boundData.Actual.ErrorStop := readStatus.Valid AND readStatus.ErrorStop;
boundData.Actual.Stopping := readStatus.Valid AND readStatus.Stopping;
boundData.Actual.Homing := readStatus.Valid AND readStatus.Homing;
boundData.Actual.DiscreteMotion := readStatus.Valid AND readStatus.DiscreteMotion;
boundData.Actual.ContinuousMotion := readStatus.Valid AND readStatus.ContinuousMotion;
boundData.Actual.SynchronizedMotion := readStatus.Valid AND readStatus.SynchronizedMotion;
boundData.Actual.PositionValid := readPosition.Valid;
boundData.Actual.Position := readPosition.Position;
boundData.Actual.VelocityValid := readVelocity.Valid;
boundData.Actual.Velocity := readVelocity.Velocity;
boundData.Actual.AtVelocity := executeVelocity AND state = AxisState.Executing AND velocityMotion.InVelocity;
boundData.Actual.QueueCount := count;
boundData.Actual.QueueFull := count >= capacity;
boundData.Actual.ActiveCommandId := 0;
IF state = AxisState.Executing THEN
    boundData.Actual.ActiveCommandId := activeDemand.CommandId;
END_IF;
boundData.Actual.LastCompletedId := lastCompletedId;
boundData.Actual.LastMode := lastMode;
// Result belongs to the original request, even after a queued segment takes over.
boundData.Actual.LastCommandId := 0;
IF activeDemand.CommandId <> 0 THEN
    boundData.Actual.LastCommandId := lastFiniteCommandId;
END_IF;
boundData.Actual.Result := result;
boundData.Actual.Fault := fault;
boundData.Actual.ErrorId := errorId;
boundData.Actual.StopErrorId := stopErrorId;
boundData.Actual.ResetErrorId := resetErrorId;
boundData.Actual.DriveErrorValid := readAxisError.Valid;
boundData.Actual.DriveError := readAxisError.Valid AND readAxisError.AxisError;
boundData.Actual.DriveErrorId := readAxisError.AxisErrorID;
boundData.Actual.SoftwareLimit := readAxisError.Valid AND readAxisError.SWEndSwitchActive;
END_FUNCTION_BLOCK
