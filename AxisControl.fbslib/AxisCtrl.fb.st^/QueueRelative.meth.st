METHOD PUBLIC QueueRelative : BOOL
VAR_INPUT
    Distance : LREAL;
    Speed    : LREAL;
    Blend    : AxisBlend := AxisBlend.Next;
END_VAR

QueueRelative := Enqueue(Kind := AxisMode.Relative, Target := Distance, Speed := Speed, Blend := Blend);
END_METHOD
