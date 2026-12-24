METHOD PUBLIC Jog
VAR_INPUT
    Forward : BOOL;
    Reverse : BOOL;
    Speed   : LREAL; // Positive axis units/s.
END_VAR

IF NOT IsBound() THEN
    RETURN;
END_IF;

IF Forward <> Reverse THEN
    count := 0;
    boundData.Desired.Velocity := Speed;
    IF Forward THEN
        boundData.Desired.Mode := AxisMode.JogForward;
    ELSE
        boundData.Desired.Mode := AxisMode.JogReverse;
    END_IF;
ELSIF boundData.Desired.Mode = AxisMode.JogForward OR boundData.Desired.Mode = AxisMode.JogReverse THEN
    boundData.Desired.Mode := AxisMode.Idle;
END_IF;
END_METHOD
