METHOD PUBLIC Disable
VAR_IN_OUT
    Demand : ST_AxisDemand;
END_VAR

// IMPLEMENTATION

Demand.Mode := E_AxisMode.Disabled;
