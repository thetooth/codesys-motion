METHOD PRIVATE ClearFault

// IMPLEMENTATION

fault := AxisFault.None;
errorId := SMC_ERROR.SMC_NO_ERROR;
stopErrorId := SMC_ERROR.SMC_NO_ERROR;
resetErrorId := SMC_ERROR.SMC_NO_ERROR;
forcePowerOff := FALSE;
state := AxisState.Enabling;
