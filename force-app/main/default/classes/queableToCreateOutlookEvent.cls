public without sharing class queableToCreateOutlookEvent implements Queueable, Database.AllowsCallouts {
    private Map<String, Object> eventRec;
    private String recordId;

    public queableToCreateOutlookEvent(Map<String, Object> eventRec, String recordId) {
        this.eventRec = eventRec;
        this.recordId = recordId;
    }

    public void execute(QueueableContext qc) {
        try {
            Outlook_Integration_Creditional__mdt creds = [SELECT Client_Id__c, Client_Secret__c, EndpointURL__c, Tenant_Id__c, Event_URL__c FROM Outlook_Integration_Creditional__mdt WHERE DeveloperName = 'Teams_Util' LIMIT 1 ];
            List<Visit__c> v = [SELECT Id, Name, OwnerId, Owner.Email, Owner.Name FROM Visit__c WHERE Id = :recordId LIMIT 1];
            List<Event> oldEvents = [SELECT Id, Teams_Event_Id__c, WhatId FROM Event WHERE WhatId = :recordId ORDER BY CreatedDate DESC LIMIT 1];
            String organizerEmail = UserInfo.getUserEmail();
            if(!oldEvents.isEmpty() && oldEvents[0].Teams_Event_Id__c != null) {
                Map<String, Object> cancelBody = new Map<String, Object>{
                    'Comment' => 'Cancelling this event as it has been rescheduled to ' + eventRec.get('start')
                };
                Http http1 = new Http();
                HttpRequest req1 = new HttpRequest();
                String endpoint1 = creds.Event_URL__c + '/v1.0/users/' + EncodingUtil.urlEncode(organizerEmail, 'UTF-8') + '/events/' + oldEvents[0].Teams_Event_Id__c + '/cancel';
                req1.setEndpoint(endpoint1);
                req1.setMethod('POST');
                req1.setHeader('Content-Type', 'application/json');
                req1.setHeader('Authorization', 'Bearer ' + OutlookCreateEventController.accessToken());
                req1.setBody(JSON.serialize(cancelBody));
                HttpResponse res1 = http1.send(req1);
                if (res1.getStatusCode() == 202) {
                    System.debug('Meeting rescheduled successfully: ' + res1.getBody());
                } else {
                    System.debug('Failed to reschedule meeting. Status: ' + res1.getStatusCode() + ', Body: ' + res1.getBody());
                }
            } else {
                System.debug('No events scheduled for this record.');
            }
            Http http = new Http();
            HttpRequest req = new HttpRequest();
            String endpoint = creds.Event_URL__c + '/v1.0/users/' + EncodingUtil.urlEncode(organizerEmail, 'UTF-8') + '/events';
            req.setEndpoint(endpoint);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Authorization', 'Bearer ' + OutlookCreateEventController.accessToken());
            
            // List<Object> rawList = (List<Object>)eventRec.get('userList');
            List<String> userList = new List<String>();
            if(!v.isEmpty() && v[0].OwnerId != null && (v[0].Owner.Email != null || v[0].Owner.Email != '')) {
                userList.add(v[0].Owner.Email);
            }
            List<Object> attendeesList = new List<Object>();
            for (String email : userList) {
                if (!email.equalsIgnoreCase(organizerEmail)) {
                    attendeesList.add(new Map<String, Object>{
                        'emailAddress' => new Map<String, String>{
                            'address' => email,
                            'name' => email
                        },
                        'type' => 'required'
                    });
                }
            }
            Map<String, Object> requestBody = new Map<String, Object>{
                'subject' => (String)eventRec.get('Subject'),
                'start' => new Map<String, String>{
                    'dateTime' => (String)eventRec.get('StartDateTime'),
                    'timeZone' => (String)eventRec.get('TimeZone')
                },
                'end' => new Map<String, String>{
                    'dateTime' => (String)eventRec.get('EndDateTime'),
                    'timeZone' => (String)eventRec.get('TimeZone')
                },
                'location' => new Map<String, String>{
                    'displayName' => 'Zoom / Teams'
                },
                'body' => new Map<String, String>{
                    'contentType' => 'HTML',
                    'content' => (String)eventRec.get('Description')
                },
                'attendees' => attendeesList,
                'isOnlineMeeting' => true,
                'onlineMeetingProvider' => 'teamsForBusiness'
            };
            req.setBody(JSON.serialize(requestBody));
            HttpResponse res = http.send(req);
            if (res.getStatusCode() == 201) {
                System.debug('Meeting scheduled successfully: ' + res.getBody());
                Map<String, Object> resMap = (Map<String, Object>) JSON.deserializeUntyped(res.getBody());
                if(recordId != null && recordId != '' ) {
                    String objectApiName = ((Id)recordId).getSObjectType().getDescribe().getName();
                    String soql = 'SELECT Id, Name FROM ' + objectApiName + ' WHERE Id = :recordId LIMIT 1';
                    List<SObject> objectList = Database.query(soql);
                    Event sfEventRec = new Event();
                    sfEventRec.OwnerId = UserInfo.getUserId();
                    if((objectApiName == 'Lead' 
                        || objectApiName == 'Contact')) {
                            sfEventRec.WhoId = recordId;
                    }
                    else {
                        sfEventRec.WhatId = recordId;
                    }
                    sfEventRec.ActivityDate = Date.valueOf((String)eventRec.get('StartDateTime'));
                    sfEventRec.ActivityDateTime = DateTime.valueOf(((String)eventRec.get('StartDateTime')).replace('T', ' '));
                    sfEventRec.Subject = (String)eventRec.get('Subject');
                    sfEventRec.Teams_Event_Id__c = (String)resMap.get('id');
                    sfEventRec.StartDateTime = DateTime.valueOf(((String)eventRec.get('StartDateTime')).replace('T', ' '));
                    sfEventRec.EndDateTime = DateTime.valueOf(((String)eventRec.get('EndDateTime')).replace('T', ' '));
                    sfEventRec.Description = (String)eventRec.get('Subject') + (String)eventRec.get('Description');
                    sfEventRec.Type = 'Meeting';
                    insert sfEventRec;
                    delete oldEvents[0];
                }
            } else {
                System.debug('Failed to schedule meeting. Status: ' + res.getStatusCode() + ', Body: ' + res.getBody());
            }

        } catch (Exception e) {
            System.debug('Failed to schedule meeting: ' + e.getMessage());
        }

    }
}