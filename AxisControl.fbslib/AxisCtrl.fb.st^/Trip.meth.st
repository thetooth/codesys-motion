METHOD PRIVATE Trip
VAR_INPUT
    Source : AxisFault;
    Code   : SMC_ERROR;
END_VAR

count := 0;
IF fault = AxisFault.None THEN
    fault := Source;
    errorId := Code;
END_IF;
requireIdle := TRUE;
IF result = AxisResult.Running OR state = AxisState.Stopping THEN
    result := AxisResult.Failed;
END_IF;

IF forcePowerOff OR (readStatus.Valid AND readStatus.ErrorStop) THEN
    state := AxisState.Faulted;
ELSIF state = AxisState.Executing AND powerControl.Status THEN
    stopReleased := FALSE;
    state := AxisState.Stopping;
ELSIF state <> AxisState.Stopping THEN
    state := AxisState.Faulted;
END_IF;
END_METHOD
