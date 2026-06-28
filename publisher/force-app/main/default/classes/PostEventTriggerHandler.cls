/**
 * Handles Post_Event__e platform events in the publisher (Fed) org:
 *   1) forwards each post to the Comm org via REST callout (PostCalloutService)
 *   2) fans out an email to every active Channel_Subscription__c (the registry)
 * One handler/trigger serves N subscribers - scaling means adding rows, not triggers.
 */
public with sharing class PostEventTriggerHandler {

    @TestVisible private static Integer lastEmailCount = 0;

    public static void handle(List<Post_Event__e> events) {
        if (events == null || events.isEmpty()) {
            return;
        }
        forwardToCommOrg(events);
        emailSubscribers(events);
    }

    private static void forwardToCommOrg(List<Post_Event__e> events) {
        List<Map<String, Object>> payloads = new List<Map<String, Object>>();
        for (Post_Event__e evt : events) {
            payloads.add(new Map<String, Object>{
                'title' => evt.Title__c,
                'body'  => evt.Body__c
            });
        }
        if (!payloads.isEmpty()) {
            PostCalloutService.send(JSON.serialize(payloads));
        }
    }

    private static void emailSubscribers(List<Post_Event__e> events) {
        List<String> emails = new List<String>();
        for (Channel_Subscription__c s : [
                SELECT Email__c FROM Channel_Subscription__c
                WHERE Active__c = true AND Email__c != null]) {
            emails.add(s.Email__c);
        }
        if (emails.isEmpty()) {
            return;
        }

        Id senderId = getOrgWideEmailId();
        List<Messaging.SingleEmailMessage> msgs = new List<Messaging.SingleEmailMessage>();
        for (Post_Event__e evt : events) {
            for (String addr : emails) {                 // a separate email per subscriber
                Messaging.SingleEmailMessage m = new Messaging.SingleEmailMessage();
                m.setToAddresses(new List<String>{ addr });
                m.setSubject('New post published: ' + evt.Title__c);
                m.setPlainTextBody('A new post was published.\n\nTitle: '
                    + evt.Title__c + '\n\n' + evt.Body__c);
                if (senderId != null) {
                    m.setOrgWideEmailAddressId(senderId);
                }
                m.setSaveAsActivity(false);
                msgs.add(m);
            }
        }
        lastEmailCount = msgs.size();
        try {
            Messaging.sendEmail(msgs, false);
        } catch (Exception e) {
            System.debug(LoggingLevel.WARN, 'Subscriber email failed: ' + e.getMessage());
        }
    }

    /** Verified Org-Wide Email Address to send from (no hardcoded ids). */
    private static Id getOrgWideEmailId() {
        List<OrgWideEmailAddress> owea = [
            SELECT Id FROM OrgWideEmailAddress
            WHERE IsAllowAllProfiles = true
            ORDER BY DisplayName
            LIMIT 1];
        return owea.isEmpty() ? null : owea[0].Id;
    }
}