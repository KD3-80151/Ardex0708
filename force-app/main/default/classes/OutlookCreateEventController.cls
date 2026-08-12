public without sharing class OutlookCreateEventController {

    public class userAndTimeZones{
        @AuraEnabled public List<User> users {get; set;}
        @AuraEnabled public List<Outlook_TimeZones__mdt> timeZones {get; set;}
        @AuraEnabled public User currentUser{get; set;}
    }

    @AuraEnabled(cacheable=true)
    public static userAndTimeZones getAllUsers(){
        userAndTimeZones wrp = new userAndTimeZones();
        try {
            List<User> currentUser = [SELECT Id, Name, Email FROM User WHERE Id =: UserInfo.getUserId()];
            List<User> users = [SELECT Id, Name, Email FROM User WHERE IsActive = true AND Id !=: UserInfo.getUserId()];
            List<Outlook_TimeZones__mdt> timeZones = [SELECT Id, MasterLabel, Value__c, DeveloperName, Active__c FROM Outlook_TimeZones__mdt WHERE Active__c = true];
            wrp.currentUser = currentUser.isEmpty() ? new User() : currentUser[0];
            wrp.users = users.isEmpty() ? new List<User>() : users;
            wrp.timeZones = timeZones.isEmpty() ? new List<Outlook_TimeZones__mdt>() : timeZones;
        } catch (Exception e) {
            System.debug('Error in getAllUsers: ' + e.getLineNumber() + ' ---> ' + e.getMessage());
        }
        return wrp;
    }

    @AuraEnabled
    public static String scheduleOutlookMeeting(Map<String, Object> eventRec, String recordId) {
        try {
            Outlook_Integration_Creditional__mdt creds = [SELECT Client_Id__c, Client_Secret__c, EndpointURL__c, Tenant_Id__c, Event_URL__c FROM Outlook_Integration_Creditional__mdt WHERE DeveloperName = 'Teams_Util' LIMIT 1 ];

            Http http = new Http();
            HttpRequest req = new HttpRequest();
            String organizerEmail = UserInfo.getUserEmail();
            String endpoint = creds.Event_URL__c + '/v1.0/users/' + EncodingUtil.urlEncode(organizerEmail, 'UTF-8') + '/events';
            req.setEndpoint(endpoint);
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/json');
            req.setHeader('Authorization', 'Bearer ' + accessToken());
            
            List<Object> rawList = (List<Object>)eventRec.get('userList');
            List<String> userList = new List<String>();
            for (Object o : rawList) {
                userList.add(String.valueOf(o));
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
                    System.debug('Start Date ---> ' + (String)eventRec.get('StartDateTime'));
                    sfEventRec.ActivityDate = Date.valueOf((String)eventRec.get('StartDateTime'));
                    sfEventRec.ActivityDateTime = DateTime.valueOf(((String)eventRec.get('StartDateTime')).replace('T', ' '));
                    sfEventRec.Subject = (String)eventRec.get('Subject');
                    sfEventRec.StartDateTime = DateTime.valueOf(((String)eventRec.get('StartDateTime')).replace('T', ' '));
                    sfEventRec.EndDateTime = DateTime.valueOf(((String)eventRec.get('EndDateTime')).replace('T', ' '));
                    sfEventRec.Description = (String)eventRec.get('Subject') + ((String)eventRec.get('Description') != null ? (String)eventRec.get('Description') : '');
                    sfEventRec.Type = 'Meeting';
                    insert sfEventRec;
                }
                return 'Meeting scheduled successfully';
            } else {
                System.debug('Failed to schedule meeting. Status: ' + res.getStatusCode() + ', Body: ' + res.getBody());
                return 'Failed to schedule meeting' + res.getBody();
            }

        } catch (Exception e) {
            System.debug('Failed to schedule meeting: ' + e.getMessage()+'Line number--->'+e.getLineNumber());
        }
        return 'Failed to schedule meeting';
    }

    public static string accessToken(){
        try {
            Outlook_Integration_Creditional__mdt creds = [SELECT Client_Id__c, Client_Secret__c, EndpointURL__c, Tenant_Id__c, Event_URL__c FROM Outlook_Integration_Creditional__mdt WHERE DeveloperName = 'Teams_Util' LIMIT 1 ];
            HttpRequest req = new HttpRequest();
            req.setEndpoint(creds.EndpointURL__c + creds.Tenant_Id__c + '/oauth2/v2.0/token');
            req.setMethod('POST');
            req.setHeader('Content-Type', 'application/x-www-form-urlencoded');
            String requestBody = 'client_id=' + EncodingUtil.urlEncode(creds.Client_Id__c, 'UTF-8') +
                '&client_secret=' + EncodingUtil.urlEncode(creds.Client_Secret__c, 'UTF-8') +
                '&grant_type=client_credentials' +
                '&scope=' + EncodingUtil.urlEncode(creds.Event_URL__c + '/.default', 'UTF-8');
            
            req.setBody(requestBody);
            Http http = new Http();
            HttpResponse res = http.send(req);
            
            if(res.getStatusCode() == 200) {
                Map<String, Object> responseMap = (Map<String, Object>)JSON.deserializeUntyped(res.getBody());
                return (String)responseMap.get('access_token');
            } else {
                throw new CalloutException('Error getting access token: ' + res.getStatusCode() + ' - ' + res.getBody());
            }
        } catch (Exception e) {
            System.debug('Error fetching credentials: ' + e.getMessage());
            return null;
        }
    }
}