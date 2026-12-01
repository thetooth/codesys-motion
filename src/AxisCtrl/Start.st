METHOD PUBLIC Start
VAR_INPUT
    Speed : LREAL; // Signed axis units/s.
END_VAR

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Velocity := Speed;
boundData.Desired.Mode := AxisMode.Velocity;
