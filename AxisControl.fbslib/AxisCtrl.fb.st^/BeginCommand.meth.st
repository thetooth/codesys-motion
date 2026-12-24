METHOD PRIVATE BeginCommand

IF boundData.Desired.CommandId <> queueRootId THEN
    issuedId := boundData.Desired.CommandId;
END_IF;
count := 0;
issuedId := NextId(CurrentId := issuedId);
boundData.Desired.CommandId := issuedId;
END_METHOD
