global class QueueableForRevisitsChannelPartner implements Queueable, Database.AllowsCallouts {
        
    global void execute(QueueableContext context) {
        try {
            Date targetDate = System.today().addDays(-31);
            List<Visit__c> visitList = [SELECT Id, Name, Lead__c, Visit_Status__c, CreatedDate, OwnerId, Lead__r.Name, Lead__r.Customer_Type__c, Lead__r.OwnerId, Visit_Address_GeoLocation__Latitude__s, Visit_Address_GeoLocation__Longitude__s,
                Visit_Address__Street__s, Visit_Address__City__s, Visit_Address__StateCode__s, Visit_Address__PostalCode__s, Visit_Address__CountryCode__s FROM Visit__c WHERE DAY_ONLY(CreatedDate) = :targetDate
                AND Lead__c != null AND Lead__r.Customer_Type__c = 'Channel Partner' AND Visit_Status__c IN ('Requested','Accepted')];
            if (visitList.isEmpty()) return;            
            Set<Id> leadIds = new Set<Id>();
            Set<Id> ownerIds = new Set<Id>();
            for (Visit__c v : visitList) {
                leadIds.add(v.Lead__c);
                ownerIds.add(v.OwnerId);
            }
            
            Map<Id, Integer> leadVisitCountMap = new Map<Id, Integer>();
            for (AggregateResult ar : [ SELECT Lead__c leadId, COUNT(Id) total FROM Visit__c WHERE Lead__c IN :leadIds GROUP BY Lead__c ]) {
                leadVisitCountMap.put((Id)ar.get('leadId'), (Integer)ar.get('total'));
            }

            Set<Id> leadsWithCompleted = new Set<Id>();
            for (AggregateResult ar2 : [ SELECT Lead__c leadId FROM Visit__c WHERE Lead__c IN :leadIds AND Visit_Status__c = 'Completed' GROUP BY Lead__c ]) {
                leadsWithCompleted.add((Id)ar2.get('leadId'));
            }

            Map<Id, User> userMap = new Map<Id, User>([SELECT Id, ManagerId, Manager.Email, Manager.Name FROM User WHERE Id IN :ownerIds] );
            EmailTemplate temp = [SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName='Channel_Partner_Visit_Escalation' LIMIT 1];
            OrgWideEmailAddress[] oweaList = [ SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1 ];
            
            List<Visit__c> newVisits = new List<Visit__c>();
            List<Visit__c> oldVisits = new List<Visit__c>();
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            
            for (Visit__c v : visitList) {
                Integer visitCount = leadVisitCountMap.containsKey(v.Lead__c) ? leadVisitCountMap.get(v.Lead__c) : 0;
                User ownerUser = userMap.get(v.OwnerId);
                
                v.Visit_Status__c = 'Cancelled';
                v.Outcome_Summary__c = 'Closed as it exceeded 90 days and a new visit may be created.';
                oldVisits.add(v);

                if (leadsWithCompleted.contains(v.Lead__c)) {
                    System.debug('Skipping Lead ' + v.Lead__c + ' because a Completed Visit already exists.');
                    continue;
                }

                if (visitCount < 4) {
                    Visit__c visit = new Visit__c();
                    visit.Lead__c = v.Lead__c;
                    visit.Visit_Created_From__c = 'Automation';
                    visit.Visit_Date_Time__c = System.now();
                    visit.Visit_Type__c = 'Others';
                    visit.OwnerId = v.Lead__r.OwnerId;
                    visit.Bypass_Validation__c = true;
                    visit.Visit_Address__Street__s = v.Visit_Address__Street__s != null ? v.Visit_Address__Street__s : '';
                    visit.Visit_Address__City__s = v.Visit_Address__City__s != null ? v.Visit_Address__City__s : '';
                    visit.Visit_Address__StateCode__s = v.Visit_Address__StateCode__s != null ? v.Visit_Address__StateCode__s : '';
                    visit.Visit_Address__PostalCode__s = v.Visit_Address__PostalCode__s != null ? v.Visit_Address__PostalCode__s : '';
                    visit.Visit_Address__CountryCode__s = v.Visit_Address__CountryCode__s != null ? v.Visit_Address__CountryCode__s : '';
                    visit.Visit_Address_GeoLocation__Latitude__s = v.Visit_Address_GeoLocation__Latitude__s;
                    visit.Visit_Address_GeoLocation__Longitude__s = v.Visit_Address_GeoLocation__Longitude__s;
                    newVisits.add(visit);
                } else {
                    if (ownerUser != null && ownerUser.ManagerId != null && ownerUser.Manager.Email != null) {
                        Messaging.SingleEmailMessage escalationMail = new Messaging.SingleEmailMessage();
                        String vistUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' + v.Id;
                        String body = temp.HtmlValue;
                        body = body.replace('{!URLFOR($Action.Account.View, relatedTo.Id)}', vistUrl);
                        body = body.replace('{!Visit__c.Lead__r.Name}', v.Lead__r != null ? v.Lead__r.Name : '');
                        body = body.replace('{!Visit__c.Name}', v.Name != null ? v.Name : '');
                        body = body.replace('{!User.Name}', ownerUser.Manager.Name != null ? ownerUser.Manager.Name : '');
                        
                        String subjectLine = temp.Subject;
                        subjectLine = subjectLine.replace('{!Visit__c.Name}', v.Name != null ? v.Name : '');
                        escalationMail.setSubject(subjectLine);
                        escalationMail.setToAddresses(new String[]{ownerUser.Manager.Email});
                        escalationMail.setOrgWideEmailAddressId(oweaList[0].Id);
                        escalationMail.setHtmlBody(body);
                        escalationMail.setSaveAsActivity(true);
                        escalationMail.setWhatId(v.Id);
                        emails.add(escalationMail);
                    }
                }
            }

            if (!oldVisits.isEmpty()) update oldVisits;
            if (!newVisits.isEmpty()) insert newVisits;
            if (!emails.isEmpty()) Messaging.sendEmail(emails);
            
        } catch (Exception e) {
            System.debug('Error in Queueable: Line ' + e.getLineNumber() + ' Message: ' + e.getMessage());
        }
    }
}