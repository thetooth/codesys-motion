METHOD PUBLIC ResetFault

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

IF state = AxisState.Faulted THEN
    boundData.Desired.Mode := AxisMode.Idle;
    boundData.Desired.ResetId := NextId(CurrentId := boundData.Desired.ResetId);
END_IF;
