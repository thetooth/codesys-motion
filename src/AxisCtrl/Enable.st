METHOD PUBLIC Enable

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Mode := AxisMode.Idle;
