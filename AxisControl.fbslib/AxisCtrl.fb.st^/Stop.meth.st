METHOD PUBLIC Stop

IF NOT IsBound() THEN
    RETURN;
END_IF;

count := 0;
IF boundData.Desired.Mode <> AxisMode.Disabled THEN
    boundData.Desired.Mode := AxisMode.Idle;
END_IF;
END_METHOD
