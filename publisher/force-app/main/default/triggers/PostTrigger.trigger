trigger PostTrigger on Post__c (after insert) {
    List<Post_Event__e> events = new List<Post_Event__e>();
    for (Post__c rec : Trigger.New) {
        events.add(new Post_Event__e(
            Title__c = rec.Title__c,
            Body__c  = rec.Body__c
        ));
    }
    if (!events.isEmpty()) {
        EventBus.publish(events);
    }
}