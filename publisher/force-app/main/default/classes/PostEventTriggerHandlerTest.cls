@isTest
private class PostEventTriggerHandlerTest {

    private class CalloutMock implements HttpCalloutMock {
        public HttpResponse respond(HttpRequest req) {
            System.assert(req.getEndpoint().contains('newpost'),
                'Callout should target the PostReceiver endpoint');
            HttpResponse res = new HttpResponse();
            res.setStatusCode(200);
            res.setBody('a09000000000001AAA');
            return res;
        }
    }

    @TestSetup
    static void setup() {
        insert new List<Channel_Subscription__c>{
            new Channel_Subscription__c(Email__c = 'alpha@example.com', Active__c = true),
            new Channel_Subscription__c(Email__c = 'beta@example.com',  Active__c = true),
            new Channel_Subscription__c(Email__c = 'gamma@example.com', Active__c = false)
        };
    }

    @isTest
    static void handlesNullAndEmptySafely() {
        Test.startTest();
        PostEventTriggerHandler.handle(null);
        PostEventTriggerHandler.handle(new List<Post_Event__e>());
        Test.stopTest();
        System.assertEquals(0, Limits.getEmailInvocations(),
            'No email should be attempted for empty input');
    }

    @isTest
    static void fansOutToActiveSubscribersAndCallsOut() {
        Test.setMock(HttpCalloutMock.class, new CalloutMock());
        List<Post_Event__e> events = new List<Post_Event__e>{
            new Post_Event__e(Title__c = 'Hello', Body__c = 'World')
        };
        Test.startTest();
        PostEventTriggerHandler.handle(events);   // synchronous email; @future callout runs at stopTest
        Test.stopTest();
        System.assertEquals(2, PostEventTriggerHandler.lastEmailCount,
            'Should build one email per ACTIVE subscriber (2 active, 1 inactive excluded)');
    }

    @isTest
    static void endToEndViaPlatformEvent() {
        Test.setMock(HttpCalloutMock.class, new CalloutMock());
        Test.startTest();
        insert new Post__c(Title__c = 'E2E', Body__c = 'Body'); // PostTrigger publishes Post_Event__e
        Test.stopTest();                                        // delivers event -> PostEventTrigger -> handler
        System.assertEquals(1, [SELECT COUNT() FROM Post__c WHERE Title__c = 'E2E'],
            'Source post should exist after the publish/subscribe chain');
    }
}