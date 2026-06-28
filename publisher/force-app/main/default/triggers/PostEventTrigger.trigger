trigger PostEventTrigger on Post_Event__e (after insert) {
    PostEventTriggerHandler.handle(Trigger.New);
}