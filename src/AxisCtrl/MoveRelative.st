METHOD PUBLIC MoveRelative
VAR_INPUT
    Distance : LREAL;
    Speed    : LREAL;
END_VAR

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Distance := Distance;
boundData.Desired.Velocity := Speed;
boundData.Desired.CommandId := NextId(CurrentId := boundData.Desired.CommandId);
boundData.Desired.Mode := AxisMode.Relative;
