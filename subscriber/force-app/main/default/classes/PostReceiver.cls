@RestResource(urlMapping='/newpost/*')
global with sharing class PostReceiver {

    global class PostPayload {
        public String title;
        public String body;
        public String publisherUserId; // optional
    }

    @HttpPost
    global static String receivePost() {
        RestRequest req = RestContext.request;
        PostPayload p = (PostPayload) JSON.deserialize(
            req.requestBody.toString(), PostPayload.class);

        // 1. Create the record in this org
        Post__c rec = new Post__c(Title__c = p.title, Body__c = p.body);
        insert rec;

        // 2. Best-effort bell notification. Must NOT roll back the post insert,
        //    e.g. when the inbound integration user can't access notifications.
        try {
            Id typeId = getNotificationTypeId();
            if (typeId != null) {
                Messaging.CustomNotification notif = new Messaging.CustomNotification();
                notif.setTitle('New post from publisher');
                notif.setBody(p.title);
                notif.setNotificationTypeId(typeId);
                notif.setTargetId(rec.Id);
                notif.send(new Set<String>{ UserInfo.getUserId() });
            }
        } catch (Exception e) {
            System.debug(LoggingLevel.WARN, 'Post notification skipped: ' + e.getMessage());
        }

        return rec.Id;
    }

    private static Id getNotificationTypeId() {
        List<CustomNotificationType> types = [SELECT Id FROM CustomNotificationType
                WHERE DeveloperName = 'New_Post_Notification' LIMIT 1];
        return types.isEmpty() ? null : types[0].Id;
    }
}