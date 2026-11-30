METHOD PRIVATE Trip
VAR_INPUT
    Source : E_AxisFault;
    Code   : SMC_ERROR;
END_VAR

// IMPLEMENTATION

IF eFault = E_AxisFault.None THEN
    eFault := Source;
    eError := Code;
END_IF;
bRequireIdle := TRUE;
IF eResult = E_AxisResult.Running OR eState = E_AxisState.Stopping THEN
    eResult := E_AxisResult.Failed;
END_IF;

IF bForcePowerOff OR (fbStatus.Valid AND fbStatus.ErrorStop) THEN
    eState := E_AxisState.Faulted;
ELSIF eState = E_AxisState.Executing AND fbPower.Status THEN
    bStopReleased := FALSE;
    eState := E_AxisState.Stopping;
ELSIF eState <> E_AxisState.Stopping THEN
    eState := E_AxisState.Faulted;
END_IF;
