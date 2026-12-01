TYPE AxisDynamics :
STRUCT
    Acceleration     : LREAL; // Axis units/s²
    Deceleration     : LREAL; // Axis units/s²
    Jerk             : LREAL; // Axis units/s³
    StopDeceleration : LREAL; // Axis units/s²
    StopJerk         : LREAL; // Axis units/s³
END_STRUCT
END_TYPE
