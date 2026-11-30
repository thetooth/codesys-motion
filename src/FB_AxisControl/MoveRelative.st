METHOD PUBLIC MoveRelative
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR
VAR_INPUT
    Distance : LREAL;
    Speed    : LREAL;
END_VAR

// IMPLEMENTATION

Demand.Distance := Distance;
Demand.Velocity := Speed;
Demand.CommandId := NextId(CurrentId := Demand.CommandId);
Demand.Mode := E_AxisMode.Relative;
