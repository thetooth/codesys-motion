TYPE ST_AxisControl :
STRUCT
    Desired          : ST_AxisDemand;
    Actual           : ST_AxisActual;
    MotionDynamics   : ST_AxisDynamics;
    StopDeceleration : LREAL; // Configured before accepting motion.
    StopJerk         : LREAL;
END_STRUCT
END_TYPE
