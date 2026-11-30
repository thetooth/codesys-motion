METHOD PUBLIC MoveAbsolute
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR
VAR_INPUT
    Position : LREAL;
    Speed    : LREAL;
END_VAR

// IMPLEMENTATION

Demand.Position := Position;
Demand.Velocity := Speed;
Demand.CommandId := NextId(CurrentId := Demand.CommandId);
Demand.Mode := E_AxisMode.Absolute;
