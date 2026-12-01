METHOD PUBLIC Stop

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

IF boundData.Desired.Mode <> AxisMode.Disabled THEN
    boundData.Desired.Mode := AxisMode.Idle;
END_IF;
