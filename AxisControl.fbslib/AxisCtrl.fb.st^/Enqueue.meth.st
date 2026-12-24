METHOD PRIVATE Enqueue : BOOL
VAR_INPUT
    Kind   : AxisMode;
    Target : LREAL;
    Speed  : LREAL;
    Blend  : AxisBlend;
END_VAR
VAR
    root : AxisDemand;
    tail : UINT;
    buffer : MC_BUFFER_MODE;
END_VAR

Enqueue := FALSE;
IF NOT IsBound() OR NOT (Speed > 0.0) OR requireIdle OR
    state = AxisState.Stopping OR state = AxisState.Faulted OR state = AxisState.Resetting THEN
    RETURN;
END_IF;
root := boundData.Desired;
IF (root.Mode <> AxisMode.Absolute AND root.Mode <> AxisMode.Relative) OR root.CommandId = 0 THEN
    RETURN;
END_IF;
// Only append to an outstanding sequence. A replacement must first complete MC_Stop.
IF state = AxisState.Executing THEN
    IF root.Mode <> rootMode OR root.CommandId <> lastFiniteCommandId THEN
        RETURN;
    END_IF;
ELSIF root.CommandId = lastFiniteCommandId THEN
    RETURN;
END_IF;
IF count > 0 AND (root.CommandId <> queueRootId OR root.Mode <> queueRootMode) THEN
    count := 0;
END_IF;
IF count >= capacity THEN
    RETURN;
END_IF;
CASE Blend OF
    AxisBlend.Next:     buffer := MC_BUFFER_MODE.BlendingNext;
    AxisBlend.Previous: buffer := MC_BUFFER_MODE.BlendingPrevious;
    AxisBlend.Low:      buffer := MC_BUFFER_MODE.BlendingLow;
    AxisBlend.High:     buffer := MC_BUFFER_MODE.BlendingHigh;
    AxisBlend.Stop:     buffer := MC_BUFFER_MODE.Buffered;
ELSE
    RETURN;
END_CASE;
queueRootId := root.CommandId;
queueRootMode := root.Mode;
IF state <> AxisState.Executing AND count = 0 THEN
    issuedId := root.CommandId;
END_IF;
issuedId := NextId(CurrentId := issuedId);
tail := (head + count) MOD capacity;
moves[tail].Mode := Kind;
moves[tail].Position := Target;
moves[tail].Distance := Target;
moves[tail].Velocity := Speed;
moves[tail].CommandId := issuedId;
buffers[tail] := buffer;
count := count + 1;
Enqueue := TRUE;
END_METHOD
