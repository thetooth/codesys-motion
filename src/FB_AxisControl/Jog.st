METHOD PUBLIC Jog
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR
VAR_INPUT
    Forward : BOOL;
    Reverse : BOOL;
    Speed   : LREAL; // Positive axis units/s.
END_VAR

// IMPLEMENTATION

IF Forward <> Reverse THEN
    Demand.Velocity := Speed;
    IF Forward THEN
        Demand.Mode := E_AxisMode.JogForward;
    ELSE
        Demand.Mode := E_AxisMode.JogReverse;
    END_IF;
ELSIF Demand.Mode = E_AxisMode.JogForward OR Demand.Mode = E_AxisMode.JogReverse THEN
    Demand.Mode := E_AxisMode.Idle;
END_IF;
