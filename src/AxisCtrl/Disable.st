METHOD PUBLIC Disable

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Mode := AxisMode.Disabled;
