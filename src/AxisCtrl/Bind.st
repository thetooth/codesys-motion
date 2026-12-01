METHOD PUBLIC Bind : BOOL
VAR_IN_OUT
    Axis : AXIS_REF_SM3;
    Data : AxisData;
END_VAR

// IMPLEMENTATION

Bind := FALSE;
IF NOT bindingSet THEN
    boundAxis REF= Axis;
    boundData REF= Data;
    bindingSet := TRUE;
    Bind := TRUE;
ELSIF IsBound() THEN
    Bind := (ADR(boundAxis) = ADR(Axis)) AND (ADR(boundData) = ADR(Data));
END_IF;
