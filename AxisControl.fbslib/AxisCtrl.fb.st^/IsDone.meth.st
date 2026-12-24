METHOD PUBLIC IsDone : BOOL

IsDone := FALSE;
IF NOT IsBound() THEN
    RETURN;
END_IF;

IsDone := boundData.Actual.Result = AxisResult.Done AND
          boundData.Actual.LastCommandId = boundData.Desired.CommandId;
END_METHOD
