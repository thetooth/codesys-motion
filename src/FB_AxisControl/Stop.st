METHOD PUBLIC Stop
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR

// IMPLEMENTATION

IF Demand.Mode <> E_AxisMode.Disabled THEN
    Demand.Mode := E_AxisMode.Idle;
END_IF;
