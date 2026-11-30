TYPE ST_AxisDemand :
STRUCT
    Mode      : E_AxisMode := E_AxisMode.Disabled;
    Velocity  : LREAL; // Signed for Velocity. Positive magnitude for jog and position moves.
    Position  : LREAL; // Home reference or absolute target, in axis units.
    Distance  : LREAL; // Signed relative distance, in axis units.
    CommandId : UDINT; // New nonzero ID for each Home, Absolute or Relative request.
    ResetId   : UDINT; // Change this ID to explicitly acknowledge the current fault.
END_STRUCT
END_TYPE
