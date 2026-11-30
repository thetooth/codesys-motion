METHOD PUBLIC Home
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR
VAR_INPUT
    ReferencePosition : LREAL;
END_VAR

// IMPLEMENTATION

Demand.Position := ReferencePosition;
Demand.CommandId := NextId(CurrentId := Demand.CommandId);
Demand.Mode := E_AxisMode.Home;
