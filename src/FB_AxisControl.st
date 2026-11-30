FUNCTION_BLOCK FB_AxisControl
VAR_IN_OUT
    Axis    : AXIS_REF_SM3;
    Control : ST_AxisControl;
END_VAR
VAR
    fbPower        : MC_Power;
    fbStatus       : MC_ReadStatus;
    fbPosition     : MC_ReadActualPosition;
    fbVelocity     : MC_ReadActualVelocity;
    fbAxisError    : MC_ReadAxisError;
    fbHome         : MC_Home;
    fbAbsolute     : MC_MoveAbsolute;
    fbRelative     : MC_MoveRelative;
    fbRun          : MC_MoveVelocity;
    fbStop         : MC_Stop;
    fbReset        : MC_Reset;

    eState         : E_AxisState;
    eFault         : E_AxisFault;
    eLastMode      : E_AxisMode;
    eResult        : E_AxisResult;
    eError         : SMC_ERROR;
    eStopError     : SMC_ERROR;
    eResetError    : SMC_ERROR;
    stActive       : ST_AxisDemand;
    stDynamics     : ST_AxisDynamics;
    lrStopDecel    : LREAL;
    lrStopJerk     : LREAL;
    lrRunVelocity  : LREAL;
    eRunDirection  : MC_DIRECTION;
    udiLastFinite  : UDINT;
    udiLastReset   : UDINT;
    bStopReleased  : BOOL;
    bForcePowerOff : BOOL;
    bRequireIdle   : BOOL;
    bRearmMotion   : BOOL;
END_VAR
VAR_TEMP
    stDemand       : ST_AxisDemand;
    bPower         : BOOL;
    bResetRequest  : BOOL;
    bFinite        : BOOL;
    bContinuous    : BOOL;
    bRequestMotion : BOOL;
    bHome          : BOOL;
    bAbsolute      : BOOL;
    bRelative      : BOOL;
    bRun           : BOOL;
    bStop          : BOOL;
    bReset         : BOOL;
    bMoveDone      : BOOL;
    bMoveAborted   : BOOL;
    bMoveError     : BOOL;
    eMoveError     : SMC_ERROR;
END_VAR

// IMPLEMENTATION

stDemand := Control.Desired;
bReset := FALSE;
bMoveDone := FALSE;
bMoveAborted := FALSE;
bMoveError := FALSE;
bResetRequest := stDemand.ResetId <> udiLastReset;
udiLastReset := stDemand.ResetId;

bPower := NOT bForcePowerOff AND
    (stDemand.Mode <> E_AxisMode.Disabled OR
     eState = E_AxisState.Executing OR eState = E_AxisState.Stopping);
fbPower(Axis := Axis, Enable := TRUE, bRegulatorOn := bPower, bDriveStart := bPower);
fbStatus(Axis := Axis, Enable := TRUE);
fbPosition(Axis := Axis, Enable := TRUE);
fbVelocity(Axis := Axis, Enable := TRUE);
fbAxisError(Axis := Axis, Enable := TRUE);

bFinite := stDemand.Mode = E_AxisMode.Home OR stDemand.Mode = E_AxisMode.Absolute OR
    stDemand.Mode = E_AxisMode.Relative;
bContinuous := stDemand.Mode = E_AxisMode.Velocity OR
    stDemand.Mode = E_AxisMode.JogForward OR stDemand.Mode = E_AxisMode.JogReverse;
bRequestMotion := bContinuous OR
    (bFinite AND stDemand.CommandId <> 0 AND stDemand.CommandId <> udiLastFinite);

// Read the physical axis before arming any motion block.
IF eState <> E_AxisState.Faulted AND eState <> E_AxisState.Resetting THEN
    IF fbStatus.Valid AND fbStatus.ErrorStop THEN
        Trip(Source := E_AxisFault.AxisErrorStop, Code := SMC_ERROR.SMC_NO_ERROR);
    ELSIF NOT fbPower.Status AND
        (eState = E_AxisState.Executing OR
         (eState = E_AxisState.Stopping AND NOT bStopReleased)) THEN
        bForcePowerOff := TRUE;
        Trip(Source := E_AxisFault.PowerLost, Code := SMC_ERROR.SMC_NO_ERROR);
    ELSIF fbPower.Error THEN
        Trip(Source := E_AxisFault.Power, Code := fbPower.ErrorID);
    ELSIF fbStatus.Error OR (NOT fbStatus.Valid AND eState = E_AxisState.Executing) THEN
        Trip(Source := E_AxisFault.ReadStatus, Code := fbStatus.ErrorID);
    END_IF;
END_IF;

CASE eState OF
    E_AxisState.Disabled, E_AxisState.Disabling, E_AxisState.Enabling, E_AxisState.Ready:
        IF NOT bPower THEN
            IF fbStatus.Valid AND fbStatus.Disabled AND NOT fbPower.bRegulatorRealState THEN
                eState := E_AxisState.Disabled;
            ELSE
                eState := E_AxisState.Disabling;
            END_IF;
        ELSIF fbPower.Status AND fbStatus.Valid AND fbStatus.StandStill THEN
            eState := E_AxisState.Ready;
            IF stDemand.Mode = E_AxisMode.Idle THEN
                bRequireIdle := FALSE;
            END_IF;
            IF bRequestMotion AND NOT bRequireIdle AND NOT bRearmMotion THEN
                IF NOT (Control.StopDeceleration > 0.0 AND Control.StopJerk > 0.0)
                    OR (stDemand.Mode <> E_AxisMode.Home AND
                        NOT (Control.MotionDynamics.Acceleration > 0.0 AND
                             Control.MotionDynamics.Deceleration > 0.0 AND
                             Control.MotionDynamics.Jerk > 0.0 AND
                             (stDemand.Velocity > 0.0 OR
                              (stDemand.Mode = E_AxisMode.Velocity AND stDemand.Velocity < 0.0)))) THEN
                    Trip(Source := E_AxisFault.InvalidRequest, Code := SMC_ERROR.SMC_NO_ERROR);
                ELSE
                    stActive := stDemand;
                    stDynamics := Control.MotionDynamics;
                    lrStopDecel := Control.StopDeceleration;
                    lrStopJerk := Control.StopJerk;
                    lrRunVelocity := ABS(stDemand.Velocity);
                    eRunDirection := MC_DIRECTION.positive;
                    IF stDemand.Mode = E_AxisMode.JogReverse OR stDemand.Velocity < 0.0 THEN
                        eRunDirection := MC_DIRECTION.negative;
                    END_IF;
                    eLastMode := stDemand.Mode;
                    IF bFinite THEN
                        udiLastFinite := stDemand.CommandId;
                    ELSE
                        stActive.CommandId := 0;
                    END_IF;
                    eResult := E_AxisResult.Running;
                    eState := E_AxisState.Executing;
                END_IF;
            END_IF;
        ELSE
            eState := E_AxisState.Enabling;
        END_IF;

    E_AxisState.Executing:
        IF stDemand.Mode <> stActive.Mode OR
            (bFinite AND stDemand.CommandId <> stActive.CommandId) OR
            (bContinuous AND stDemand.Velocity <> stActive.Velocity) THEN
            eResult := E_AxisResult.Interrupted;
            bStopReleased := FALSE;
            eState := E_AxisState.Stopping;
        END_IF;

    E_AxisState.Stopping:
        IF bStopReleased AND fbStatus.Valid AND fbStatus.StandStill THEN
            IF eFault <> E_AxisFault.None THEN
                eState := E_AxisState.Faulted;
            ELSE
                // Select the next request on the following scan, after the stop is released.
                eState := E_AxisState.Ready;
            END_IF;
        END_IF;

    E_AxisState.Faulted:
        IF bResetRequest AND stDemand.Mode = E_AxisMode.Idle AND fbStatus.Valid THEN
            eResetError := SMC_ERROR.SMC_NO_ERROR;
            IF fbStatus.ErrorStop THEN
                eState := E_AxisState.Resetting;
                bReset := TRUE;
            ELSIF (fbStatus.StandStill OR fbStatus.Disabled) AND NOT fbPower.Error THEN
                ClearFault();
            END_IF;
        END_IF;

    E_AxisState.Resetting:
        IF fbReset.Error THEN
            eResetError := fbReset.ErrorID;
            eState := E_AxisState.Faulted;
        ELSIF fbReset.Done AND fbStatus.Valid AND NOT fbStatus.ErrorStop THEN
            ClearFault();
        ELSE
            bReset := TRUE;
        END_IF;
END_CASE;

// All motion blocks are called every scan, including after interruption.
bRearmMotion := FALSE;
bHome := eState = E_AxisState.Executing AND stActive.Mode = E_AxisMode.Home;
bAbsolute := eState = E_AxisState.Executing AND stActive.Mode = E_AxisMode.Absolute;
bRelative := eState = E_AxisState.Executing AND stActive.Mode = E_AxisMode.Relative;
bRun := eState = E_AxisState.Executing AND NOT (bHome OR bAbsolute OR bRelative);
bStop := eState = E_AxisState.Stopping AND NOT bStopReleased;

fbHome(Axis := Axis, Execute := bHome, Position := stActive.Position);
fbAbsolute(Axis := Axis, Execute := bAbsolute, Position := stActive.Position,
    Velocity := stActive.Velocity, Acceleration := stDynamics.Acceleration,
    Deceleration := stDynamics.Deceleration, Jerk := stDynamics.Jerk,
    Direction := MC_DIRECTION.shortest, BufferMode := MC_BUFFER_MODE.Aborting);
fbRelative(Axis := Axis, Execute := bRelative, Distance := stActive.Distance,
    Velocity := stActive.Velocity, Acceleration := stDynamics.Acceleration,
    Deceleration := stDynamics.Deceleration, Jerk := stDynamics.Jerk,
    BufferMode := MC_BUFFER_MODE.Aborting);
fbRun(Axis := Axis, Execute := bRun, Velocity := lrRunVelocity,
    Acceleration := stDynamics.Acceleration, Deceleration := stDynamics.Deceleration,
    Jerk := stDynamics.Jerk, Direction := eRunDirection, BufferMode := MC_BUFFER_MODE.Aborting);
fbStop(Axis := Axis, Execute := bStop, Deceleration := lrStopDecel, Jerk := lrStopJerk);
fbReset(Axis := Axis, Execute := bReset);

// Inspect only the block which owned this scan. CommandAborted from a planned stop is expected.
IF bHome THEN
    bMoveDone := fbHome.Done;
    bMoveAborted := fbHome.CommandAborted;
    bMoveError := fbHome.Error;
    eMoveError := fbHome.ErrorID;
ELSIF bAbsolute THEN
    bMoveDone := fbAbsolute.Done;
    bMoveAborted := fbAbsolute.CommandAborted;
    bMoveError := fbAbsolute.Error;
    eMoveError := fbAbsolute.ErrorID;
ELSIF bRelative THEN
    bMoveDone := fbRelative.Done;
    bMoveAborted := fbRelative.CommandAborted;
    bMoveError := fbRelative.Error;
    eMoveError := fbRelative.ErrorID;
ELSIF bRun THEN
    bMoveAborted := fbRun.CommandAborted;
    bMoveError := fbRun.Error;
    eMoveError := fbRun.ErrorID;
END_IF;

IF bMoveError THEN
    Trip(Source := E_AxisFault.Motion, Code := eMoveError);
ELSIF bMoveAborted THEN
    Trip(Source := E_AxisFault.UnexpectedAbort, Code := SMC_ERROR.SMC_NO_ERROR);
ELSIF bMoveDone THEN
    eResult := E_AxisResult.Done;
    // Give this Execute input a low scan before accepting another finite move.
    bRearmMotion := TRUE;
    eState := E_AxisState.Ready;
END_IF;

IF bStop THEN
    IF fbStop.Error THEN
        eStopError := fbStop.ErrorID;
        bForcePowerOff := TRUE;
        Trip(Source := E_AxisFault.Stop, Code := fbStop.ErrorID);
    ELSIF fbStop.Done THEN
        bStopReleased := TRUE;
    END_IF;
END_IF;

Control.Actual.State := eState;
Control.Actual.ActiveMode := stActive.Mode;
IF eState <> E_AxisState.Executing AND eState <> E_AxisState.Stopping THEN
    Control.Actual.ActiveMode := E_AxisMode.Idle;
END_IF;
Control.Actual.Ready := eState = E_AxisState.Ready AND bPower AND
    stDemand.Mode <> E_AxisMode.Disabled AND fbPower.Status AND
    fbStatus.Valid AND fbStatus.StandStill AND NOT bRequireIdle AND NOT bRearmMotion;
Control.Actual.RearmRequired := bRequireIdle;
Control.Actual.PowerReady := fbPower.Status;
Control.Actual.RegulatorOn := fbPower.bRegulatorRealState;
Control.Actual.StatusValid := fbStatus.Valid;
Control.Actual.Disabled := fbStatus.Valid AND fbStatus.Disabled;
Control.Actual.Standstill := fbStatus.Valid AND fbStatus.StandStill;
Control.Actual.ErrorStop := fbStatus.Valid AND fbStatus.ErrorStop;
Control.Actual.Stopping := fbStatus.Valid AND fbStatus.Stopping;
Control.Actual.Homing := fbStatus.Valid AND fbStatus.Homing;
Control.Actual.DiscreteMotion := fbStatus.Valid AND fbStatus.DiscreteMotion;
Control.Actual.ContinuousMotion := fbStatus.Valid AND fbStatus.ContinuousMotion;
Control.Actual.SynchronizedMotion := fbStatus.Valid AND fbStatus.SynchronizedMotion;
Control.Actual.PositionValid := fbPosition.Valid;
Control.Actual.Position := fbPosition.Position;
Control.Actual.VelocityValid := fbVelocity.Valid;
Control.Actual.Velocity := fbVelocity.Velocity;
Control.Actual.AtVelocity := bRun AND eState = E_AxisState.Executing AND fbRun.InVelocity;
Control.Actual.LastMode := eLastMode;
Control.Actual.LastCommandId := stActive.CommandId;
Control.Actual.Result := eResult;
Control.Actual.Fault := eFault;
Control.Actual.ErrorId := eError;
Control.Actual.StopErrorId := eStopError;
Control.Actual.ResetErrorId := eResetError;
Control.Actual.DriveErrorValid := fbAxisError.Valid;
Control.Actual.DriveError := fbAxisError.Valid AND fbAxisError.AxisError;
Control.Actual.DriveErrorId := fbAxisError.AxisErrorID;
Control.Actual.SoftwareLimit := fbAxisError.Valid AND fbAxisError.SWEndSwitchActive;
