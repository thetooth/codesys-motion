METHOD PUBLIC Disable

IF NOT IsBound() THEN
    RETURN;
END_IF;

count := 0;
boundData.Desired.Mode := AxisMode.Disabled;
END_METHOD
