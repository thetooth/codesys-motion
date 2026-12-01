METHOD PUBLIC MoveAbsolute
VAR_INPUT
    Position : LREAL;
    Speed    : LREAL;
END_VAR

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Position := Position;
boundData.Desired.Velocity := Speed;
boundData.Desired.CommandId := NextId(CurrentId := boundData.Desired.CommandId);
boundData.Desired.Mode := AxisMode.Absolute;
