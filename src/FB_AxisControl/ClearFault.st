METHOD PRIVATE ClearFault

// IMPLEMENTATION

eFault := E_AxisFault.None;
eError := SMC_ERROR.SMC_NO_ERROR;
eStopError := SMC_ERROR.SMC_NO_ERROR;
eResetError := SMC_ERROR.SMC_NO_ERROR;
bForcePowerOff := FALSE;
eState := E_AxisState.Enabling;
