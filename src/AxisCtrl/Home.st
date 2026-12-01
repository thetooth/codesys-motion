METHOD PUBLIC Home
VAR_INPUT
    ReferencePosition : LREAL;
END_VAR

// IMPLEMENTATION

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Position := ReferencePosition;
boundData.Desired.CommandId := NextId(CurrentId := boundData.Desired.CommandId);
boundData.Desired.Mode := AxisMode.Home;
