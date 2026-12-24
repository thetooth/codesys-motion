METHOD PUBLIC Start
VAR_INPUT
    Speed : LREAL; // Signed axis units/s.
END_VAR

IF NOT IsBound() THEN
    RETURN;
END_IF;

count := 0;
boundData.Desired.Velocity := Speed;
boundData.Desired.Mode := AxisMode.Velocity;
END_METHOD
