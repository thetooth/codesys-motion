METHOD PUBLIC Enable

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Mode := AxisMode.Idle;
END_METHOD
