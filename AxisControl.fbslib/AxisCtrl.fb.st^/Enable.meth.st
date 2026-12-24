METHOD PUBLIC Enable

IF NOT IsBound() THEN
    RETURN;
END_IF;

count := 0;
boundData.Desired.Mode := AxisMode.Idle;
END_METHOD
