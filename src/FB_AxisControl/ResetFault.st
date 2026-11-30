METHOD PUBLIC ResetFault
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR

// IMPLEMENTATION

IF eState = E_AxisState.Faulted THEN
    Demand.Mode := E_AxisMode.Idle;
    Demand.ResetId := NextId(CurrentId := Demand.ResetId);
END_IF;
