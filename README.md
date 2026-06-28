# Post Publish/Subscribe (Cross-Org Platform Event Demo)

A two-org Salesforce **publish/subscribe** demo. A `Post__c` created in the **Publisher** org
is broadcast via a **Platform Event** and then:

1. **Synced** to a **Subscriber** org (a `Post__c` is created there via an Apex REST endpoint), and
2. **Fanned out** as an email to every active subscriber in a registry (`Channel_Subscription__c`).

> One trigger handles N subscribers — you scale by adding **rows** to the registry, not triggers.

## Architecture

```
PUBLISHER org (e.g. "Fed")                         SUBSCRIBER org (e.g. "Comm")
────────────────────────────                       ────────────────────────────
insert Post__c
  └─ PostTrigger ─ publishes Post_Event__e
       └─ PostEventTrigger
            └─ PostEventTriggerHandler.handle()
                 ├─ HTTP callout (Named Credential) ───────▶ POST /services/apexrest/newpost
                 │                                              └─ PostReceiver inserts Post__c
                 └─ reads Channel_Subscription__c registry
                      └─ emails each ACTIVE subscriber
                         (from a verified Org-Wide Email Address)
```

| Folder | Deploys to | Key components |
|--------|-----------|----------------|
| `publisher/` | Publisher org | `Post__c`, `Post_Event__e`, `Channel_Subscription__c`, `PostTrigger`, `PostEventTrigger`, `PostEventTriggerHandler`(+test), `PostCalloutService`, 2 permission sets |
| `subscriber/` | Subscriber org | `Post__c`, `PostReceiver` (Apex REST), `New_Post_Notification` notification type, `PostReceiver_API_Access` permission set |

## Prerequisites
- Salesforce CLI (`sf`) v2+
- Two orgs authenticated, e.g.:
  ```bash
  sf org login web -a publisherOrg
  sf org login web -a subscriberOrg
  ```

## Install

### 1. Deploy the subscriber org first (it exposes the REST endpoint)
```bash
cd subscriber
sf project deploy start -o subscriberOrg
```

### 2. Deploy the publisher org
```bash
cd ../publisher
sf project deploy start -o publisherOrg
```

### 3. Manual configuration (NOT in source — secrets/auth excluded)

**Subscriber org**
1. Create/confirm an **integration user** that the inbound callout will authenticate as
   (e.g. a "Salesforce API Only System Integrations" user).
2. Assign that user the **`PostReceiver_API_Access`** permission set
   (grants the `PostReceiver` class + `Post__c` CRUD/FLS):
   ```bash
   sf org assign permset -n PostReceiver_API_Access -b <integrationUsername> -o subscriberOrg
   ```

**Publisher org**
1. Create an **Auth. Provider + External Credential + Named Credential** pointing at the
   subscriber org's My Domain (`https://<subscriber>.my.salesforce.com`). Authenticate it
   as the subscriber integration user. Note the Named Credential developer name.
2. Set that Named Credential name in **`PostCalloutService`**
   (`req.setEndpoint('callout:<YourNamedCredential>/services/apexrest/newpost')`) and redeploy the class.
3. **Critical gotcha:** Platform Event triggers (and their `@future`) run as the **Automated Process**
   user. If you use a new-model **External Credential**, that user needs **External Credential
   Principal Access**. Grant it via the included **`Post_Callout_ExtCred_Access`** permission set
   (edit the `externalCredentialPrincipal` to match your principal), then assign it to Automated Process.
   The UI blocks assigning permsets to Automated Process — do it via Apex:
   ```apex
   Id ap = [SELECT Id FROM User WHERE Name='Automated Process' LIMIT 1].Id;
   Id ps = [SELECT Id FROM PermissionSet WHERE Name='Post_Callout_ExtCred_Access' LIMIT 1].Id;
   insert new PermissionSetAssignment(AssigneeId=ap, PermissionSetId=ps);
   ```
4. Create a **verified Org-Wide Email Address** (Setup → Email → Organization-Wide Addresses),
   "Allow All Profiles". The handler auto-selects an all-profiles OWEA as the email sender.
5. Seed the **subscriber registry** and assign yourself the admin permset:
   ```bash
   sf org assign permset -n Channel_Subscription_Manage -o publisherOrg
   ```
   ```apex
   insert new List<Channel_Subscription__c>{
     new Channel_Subscription__c(Email__c='a@example.com', Active__c=true),
     new Channel_Subscription__c(Email__c='b@example.com', Active__c=true)
   };
   ```

## Test it
```apex
// Publisher org:
insert new Post__c(Title__c='Hello', Body__c='world');
```
Within seconds: a matching `Post__c` appears in the subscriber org, and every active subscriber
receives an email titled "New post published: Hello".

## Run Apex tests
```bash
sf apex run test -n PostEventTriggerHandlerTest -o publisherOrg --result-format human
```
