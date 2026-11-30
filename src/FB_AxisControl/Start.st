METHOD PUBLIC Start
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR
VAR_INPUT
    Speed : LREAL; // Signed axis units/s.
END_VAR

// IMPLEMENTATION

Demand.Velocity := Speed;
Demand.Mode := E_AxisMode.Velocity;
