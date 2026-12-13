METHOD PUBLIC Disable

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Mode := AxisMode.Disabled;
END_METHOD
