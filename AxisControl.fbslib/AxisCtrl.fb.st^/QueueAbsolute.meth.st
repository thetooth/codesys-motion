METHOD PUBLIC QueueAbsolute : BOOL
VAR_INPUT
    Position : LREAL;
    Speed    : LREAL;
    Blend    : AxisBlend := AxisBlend.Next;
END_VAR

QueueAbsolute := Enqueue(Kind := AxisMode.Absolute, Target := Position, Speed := Speed, Blend := Blend);
END_METHOD
