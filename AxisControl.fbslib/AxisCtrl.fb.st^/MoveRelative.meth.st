METHOD PUBLIC MoveRelative
VAR_INPUT
    Distance : LREAL;
    Speed    : LREAL;
END_VAR

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Distance := Distance;
boundData.Desired.Velocity := Speed;
BeginCommand();
boundData.Desired.Mode := AxisMode.Relative;
END_METHOD
