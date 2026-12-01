TYPE AxisActual :
STRUCT
    State              : AxisState;
    ActiveMode         : AxisMode; // Last selected motion while Executing or Stopping.
    Ready              : BOOL; // A new move can be accepted from standstill.
    RearmRequired      : BOOL; // Observe Idle after fault acknowledgement to rearm motion.
    PowerReady         : BOOL; // MC_Power.Status
    RegulatorOn        : BOOL; // Actual power-stage feedback.
    StatusValid        : BOOL;
    Disabled           : BOOL;
    Standstill         : BOOL;
    ErrorStop          : BOOL;
    Stopping           : BOOL;
    Homing             : BOOL;
    DiscreteMotion     : BOOL;
    ContinuousMotion   : BOOL;
    SynchronizedMotion : BOOL;
    PositionValid      : BOOL;
    Position           : LREAL;
    VelocityValid      : BOOL;
    Velocity           : LREAL;
    AtVelocity         : BOOL; // Target velocity reached for this continuous command.
    LastMode           : AxisMode;
    LastCommandId      : UDINT; // Accepted finite command ID, or zero for continuous motion.
    Result             : AxisResult;
    Fault              : AxisFault; // First fault remains latched until acknowledgement.
    ErrorId            : SMC_ERROR; // PLCopen block error associated with Fault, if available.
    StopErrorId        : SMC_ERROR; // Additional error if the controlled stop failed.
    ResetErrorId       : SMC_ERROR; // Additional error if the most recent MC_Reset failed.
    DriveErrorValid    : BOOL;
    DriveError         : BOOL;
    DriveErrorId       : DWORD;
    SoftwareLimit      : BOOL;
END_STRUCT
END_TYPE
