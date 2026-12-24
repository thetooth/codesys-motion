METHOD PUBLIC Home
VAR_INPUT
    ReferencePosition : LREAL;
END_VAR

IF NOT IsBound() THEN
    RETURN;
END_IF;

boundData.Desired.Position := ReferencePosition;
BeginCommand();
boundData.Desired.Mode := AxisMode.Home;
END_METHOD
