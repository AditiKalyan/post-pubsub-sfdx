public with sharing class PostCalloutService {
    @future(callout=true)
    public static void send(String payloadsJson) {
        List<Object> payloads = (List<Object>) JSON.deserializeUntyped(payloadsJson);
        for (Object o : payloads) {
            HttpRequest req = new HttpRequest();
            req.setEndpoint('callout:ConnecttoSlackOrgnamed/services/apexrest/newpost');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setBody(JSON.serialize(o));
            req.setTimeout(120000);

            HttpResponse res = new Http().send(req);
            if (res.getStatusCode() != 200) {
                System.debug('Callout failed: ' + res.getStatusCode()
                    + ' ' + res.getBody());
                // optionally publish a retry event or log to a custom object
            }
        }
    }
}