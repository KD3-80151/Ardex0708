public class VisitTriggerHandler {
    
    public static void afterUpdate(List<Visit__c> newVisits, Map<Id, Visit__c> oldMap) {
        try {
            System.debug('inside trigger handler');
            // rescheduling teams event
            for(Visit__c visit : newVisits) {
                if(visit.Visit_Date_Time__c != null && visit.Visit_Date_Time__c != oldMap.get(visit.Id).Visit_Date_Time__c) {
                    Map<String, Object> eventRec = new Map<String, Object>();
                    eventRec.put('Subject', 'Visit rescheduled on ' + visit.Visit_Date_Time__c.format('yyyy-MM-dd HH:mm'));
                    eventRec.put('StartDateTime', visit.Visit_Date_Time__c.format('yyyy-MM-dd HH:mm:ss'));
                    eventRec.put('TimeZone', UserInfo.getTimeZone().getID());
                    eventRec.put('EndDateTime', visit.Visit_Date_Time__c.addHours(1).format('yyyy-MM-dd HH:mm:ss'));
                    eventRec.put('Description', '');
                    System.enqueueJob(new queableToCreateOutlookEvent(eventRec, visit.Id));
                }
            }
            //new code
            if(!newVisits.isEmpty() && !oldMap.isEmpty()){
                Set<Id> visitIdSet=new Set<Id>();
                for(Visit__c visit:newVisits){
                    Visit__c oldvist=oldMap.get(visit.Id);
                    if(visit.Check_Out_Time__c!=oldvist.Check_Out_Time__c && visit.Output_Status__c!=oldvist.Output_Status__c && visit.Output_Status__c=='Completed'){
                        visitIdSet.add(visit.Id);
                    }
                }
                System.debug('inside method handler');
                if(!visitIdSet.isEmpty()){
                    OrgWideEmailAddress[] orgEmailList = [
                        SELECT Id 
                        FROM OrgWideEmailAddress  
                        ORDER BY CreatedDate DESC 
                        LIMIT 1
                    ];
                    EmailTemplate ownrtmpl = [
                        SELECT Id, HtmlValue,Subject
                        FROM EmailTemplate 
                        WHERE DeveloperName = 'Field_Visit_Completed_To_Owner' 
                        LIMIT 1
                    ];
                    EmailTemplate mngrtmpl = [
                        SELECT Id, HtmlValue,Subject
                        FROM EmailTemplate 
                        WHERE DeveloperName = 'Field_Visit_Completed_To_Manager' 
                        LIMIT 1
                    ];
                    EmailTemplate casetmpl = [
                        SELECT Id, HtmlValue,Subject
                        FROM EmailTemplate 
                        WHERE DeveloperName = 'Field_Visit_Completed_Case_Owner' 
                        LIMIT 1
                    ];
                    CustomNotificationType cnTypeowner = [
                        SELECT Id 
                        FROM CustomNotificationType 
                        WHERE DeveloperName = 'FieldVisit_Completed_To_Owner'
                        LIMIT 1
                    ];
                    CustomNotificationType cnTypemanager = [
                        SELECT Id 
                        FROM CustomNotificationType 
                        WHERE DeveloperName = 'FieldVisit_Completed_To_Manager'
                        LIMIT 1
                    ];
                    CustomNotificationType cnTypecaseOwner = [
                        SELECT Id 
                        FROM CustomNotificationType 
                        WHERE DeveloperName = 'FieldVisit_Completed_To_Case_Owner'
                        LIMIT 1
                    ];
                    
                    List<Visit__c> updatedVisits=[SELECT Id,Case__r.CaseNumber,Name,Visit_Type__c,Output_Status__c,Visit_Date_Time__c,OwnerId,Owner.Name,Owner.Email,Account__c,Account__r.Name,Lead__c,Lead__r.Name,Opportunity__c,Opportunity__r.Name,Project__c,Project__r.Name,Case__c,Sample_Demo__c,Sample_Demo__r.Name FROM Visit__c WHERE Id IN:visitIdSet];
                    List<Messaging.SingleEmailMessage> emailsToOwnMangs=new List<Messaging.SingleEmailMessage>(); 
                    List<User> allUsers=[SELECT Id,ManagerId,Name,Manager.Name,Manager.Email from User ];
                    Map<Id,User> managers=new Map<Id,User>(allUsers);
                    List<Case> casesListToUpd=new List<Case>();
                    Map<Id, Case> caseMap = new Map<Id, Case>([SELECT Id, Subject, Status,OwnerId,Owner.Email,Owner.Name FROM Case]);
                    for(Visit__c visit:updatedVisits){
                        String accountName=visit.Account__c!=null?visit.Account__r.Name:visit.Lead__c!=null?visit.Lead__r.Name:visit.Opportunity__c!=null?visit.Opportunity__r.Name:visit.Project__c!=null?visit.Name:visit.Case__c!=null?visit.Case__r.CaseNumber:visit.Sample_Demo__c!=null?visit.Sample_Demo__r.Name:visit.Name;
                        System.debug('Account Name==============>'+accountName);
                        String ownerBody = ownrtmpl.HtmlValue;
                        String ownerSubj=ownrtmpl.Subject;
                        String vistrecUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' +visit.Id;
                        ownerSubj=ownerSubj.replace('{!Account.Name}',accountName);
                        ownerBody=ownerBody.replace('{!Account.Name}',accountName);
                        ownerBody=ownerBody.replace('{!URLFOR($Action.Account.View, relatedTo.Id)}',vistrecUrl);
                        ownerBody=ownerBody.replace('{!Visit_Date__c}',String.valueOf(visit.Visit_Date_Time__c));
                        ownerBody=ownerBody.replace('{!Owner.Name}',visit.Owner.Name);
                        System.debug('owner Email===============>'+visit.Owner.Email);
                        Messaging.SingleEmailMessage ownerEmail=new Messaging.SingleEmailMessage();
                        ownerEmail.setToAddresses(new String[]{visit.Owner.Email});
                        ownerEmail.setOrgWideEmailAddressId(orgEmailList[0].Id);
                        ownerEmail.setHtmlBody(ownerBody);
                        ownerEmail.setSubject(ownerSubj);
                        ownerEmail.setSaveAsActivity(true);
                        ownerEmail.setWhatId(visit.Id);
                        
                        emailsToOwnMangs.add(ownerEmail);
                        
                        Messaging.CustomNotification customNtfctoOwner = new Messaging.CustomNotification();
                        customNtfctoOwner.setBody('The Visit for '+ accountName+' Completed on '+visit.Visit_Date_Time__c);
                        customNtfctoOwner.setTitle('Visit Completed- '+visit.Name);
                        customNtfctoOwner.setNotificationTypeId(cnTypeowner.Id);
                        customNtfctoOwner.setSenderId(UserInfo.getUserId());
                        customNtfctoOwner.setTargetId(visit.Id);
                        customNtfctoOwner.send(new Set<String>{visit.OwnerId});
                        
                        System.debug('Owner Email =============== added ');
                        
                        
                        String managerBody = mngrtmpl.HtmlValue;
                        String managerSubj=mngrtmpl.Subject;
                        String vistcUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' +visit.Id;
                        managerSubj=managerSubj.replace('{!Account.Name}',accountName);
                        managerBody=managerBody.replace('{!URLFOR($Action.Account.View, relatedTo.Id)}',vistcUrl);
                        managerBody=managerBody.replace('{!Visit_Date__c}',String.valueOf(visit.Visit_Date_Time__c));
                        managerBody=managerBody.replace('{!Manager.Name}',managers.get(visit.OwnerId).Manager.Name);
                        managerBody=managerBody.replace('{!Account.Name}',accountName);
                        managerBody=managerBody.replace('{!Visit_Owner__c}',visit.Owner.Name);
                        managerBody=managerBody.replace('{!Visit_Type__c}',visit.Visit_Type__c);
                        managerBody=managerBody.replace('{!Output_Status__c}',visit.Output_Status__c);
                        System.debug('manager Email===============>'+managers.get(visit.OwnerId).Manager.Email);
                        Messaging.SingleEmailMessage managerEmail=new Messaging.SingleEmailMessage();
                        managerEmail.setToAddresses(new String[]{managers.get(visit.OwnerId).Manager.Email});
                        managerEmail.setOrgWideEmailAddressId(orgEmailList[0].Id);
                        managerEmail.setHtmlBody(managerBody);
                        managerEmail.setSubject(managerSubj);
                        managerEmail.setSaveAsActivity(true);
                        managerEmail.setWhatId(visit.Id);
                        
                        emailsToOwnMangs.add(managerEmail);
                        
                        Messaging.CustomNotification customNtfctoManager = new Messaging.CustomNotification();
                        customNtfctoManager.setBody('The Visit for '+ accountName+' Completed by '+visit.Owner.Name);
                        customNtfctoManager.setTitle('Visit Completed- '+visit.Name);
                        customNtfctoManager.setNotificationTypeId(cnTypemanager.Id);
                        customNtfctoManager.setSenderId(UserInfo.getUserId());
                        customNtfctoManager.setTargetId(visit.Id);
                        customNtfctoManager.send(new Set<String>{managers.get(visit.OwnerId).ManagerId});
                        
                        
                        System.debug('manager Email =============== added ');
                        
                        if(visit.Case__c!=null){
                            String caseBody = casetmpl.HtmlValue;
                            String caseSubj=casetmpl.Subject;
                            caseSubj=caseSubj.replace('{!Case.CaseNumber}',visit.Case__r.CaseNumber);
                            caseBody=caseBody.replace('{!Case.CaseNumber}',visit.Case__r.CaseNumber);
                            caseBody=caseBody.replace('{!Case.OwnerFullName}',visit.Owner.Name);
                            caseBody=caseBody.replace('{!URLFOR($Action.Account.View, relatedTo.Id)}',vistcUrl);
                            caseBody=caseBody.replace('{!Account.Name}',accountName);
                            System.debug('case Email===============>'+(caseMap.get(visit.Case__c)).Owner.Email);
                            Messaging.SingleEmailMessage caseEmail=new Messaging.SingleEmailMessage();
                            caseEmail.setToAddresses(new String[]{(caseMap.get(visit.Case__c)).Owner.Email});
                            caseEmail.setOrgWideEmailAddressId(orgEmailList[0].Id);
                            caseEmail.setHtmlBody(caseBody);
                            caseEmail.setSubject(caseSubj);
                            caseEmail.setSaveAsActivity(true);
                            caseEmail.setWhatId(visit.Id);
                            
                            emailsToOwnMangs.add(caseEmail);
                            
                            
                            Messaging.CustomNotification customNtfctoManagerCase = new Messaging.CustomNotification();
                            customNtfctoManagerCase.setBody('The Visit related to Case - '+ visit.Case__r.CaseNumber+' has been resolved');
                            customNtfctoManagerCase.setTitle('Visit Completed- '+visit.Name);
                            customNtfctoManagerCase.setNotificationTypeId(cnTypemanager.Id);
                            customNtfctoManagerCase.setSenderId(UserInfo.getUserId());
                            customNtfctoManagerCase.setTargetId(visit.Id);
                            customNtfctoManagerCase.send(new Set<String>{caseMap.get(visit.Case__c).OwnerId});      
                            
                            System.debug('case Email =============== added ');
                            Case ca=new Case(Id=visit.Case__c,Status='Closed');
                            casesListToUpd.add(ca);
                        }
                        
                    }
                    
                    if(!emailsToOwnMangs.isEmpty()){
                        Messaging.sendEmail(emailsToOwnMangs);
                        System.debug('Email sent successfully');
                    }
                    if(!casesListToUpd.isEmpty()){
                        update casesListToUpd;
                        System.debug('Case Updated Successfully');
                    }
                    
                }
                
                
            } 
            //old code
            OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
            if (oweaList.isEmpty()) return;
            
            EmailTemplate template = [
                SELECT Id, HtmlValue, Subject 
                FROM EmailTemplate 
                WHERE DeveloperName = 'visit_rejected' 
                LIMIT 1
            ];
            
            Set<Id> userIdsToQuery = new Set<Id>();
            Map<Id, Visit__c> cancelledVisits = new Map<Id, Visit__c>();
            
            for (Visit__c newVisit : newVisits) {
                Visit__c oldVisit = oldMap.get(newVisit.Id);
                if (oldVisit.Visit_Status__c != 'Cancelled' && newVisit.Visit_Status__c == 'Cancelled') {
                    if (newVisit.OwnerId != null && String.valueOf(newVisit.OwnerId).startsWith('005')) {
                        userIdsToQuery.add(newVisit.OwnerId);
                        cancelledVisits.put(newVisit.Id, newVisit);
                    }
                }
            }
            
            if (userIdsToQuery.isEmpty()) return;
            
            Map<Id, User> userIdToUser = new Map<Id, User>(
                [SELECT Id, FirstName, LastName, Email, Manager.Email, Manager.FirstName, Manager.LastName 
                 FROM User 
                 WHERE Id IN :userIdsToQuery]
            );
            
            List<Messaging.SingleEmailMessage> emailsToSend = new List<Messaging.SingleEmailMessage>();
            for (Visit__c visit : cancelledVisits.values()) {
                User owner = userIdToUser.get(visit.OwnerId);
                if (owner != null && owner.Manager != null && String.isNotBlank(owner.Manager.Email)) {
                    String htmlBody = template.HtmlValue;
                    String subject = template.Subject;
                    
                    htmlBody = htmlBody
                        .replace('{!User.FirstName}', owner.Manager.FirstName)
                        .replace('{!User.LastName}', owner.Manager.LastName)
                        .replace('{!Visit__c.Name}', visit.Name)
                        .replace('{!Visit__c.Reject_Reason__c}', visit.Reject_Reason__c != null ? visit.Reject_Reason__c : '')
                        .replace('{!Visit__c.Visit_Date_Time__c}', visit.Visit_Date_Time__c != null ? String.valueOf(visit.Visit_Date_Time__c) : '')
                        .replace('{!Visit__c.Visit_Type__c}', visit.Visit_Type__c != null ? visit.Visit_Type__c : '')
                        .replace('{!Visit__c.Visit_Status__c}', visit.Visit_Status__c != null ? visit.Visit_Status__c : '')
                        .replace('{!Visit__c.Visit_Description__c}', visit.Visit_Description__c != null ? visit.Visit_Description__c : '')
                        .replace('{!Visit__c.Owner.Name}', owner.FirstName + ' ' + owner.LastName)
                        .replace('{!Visit__c.CreatedDate}', String.valueOf(visit.CreatedDate));
                    
                    subject = subject .replace('{!Visit__c.Name}', visit.Name);
                    
                    
                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new List<String>{ owner.Manager.Email });
                    mail.setSubject(subject);
                    mail.setHtmlBody(htmlBody);
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    mail.setSaveAsActivity(true);
                    mail.setWhatId(visit.Id);
                    emailsToSend.add(mail);
                }
            }
            
            if (!emailsToSend.isEmpty()) {
                Messaging.sendEmail(emailsToSend);
            }
        } catch (Exception e) {
            System.debug('Email send error ===> Line: ' + e.getLineNumber() + ' | Message: ' + e.getMessage());
        }
    }
    
    public static void afterInsert(List<Visit__c> newVisits) {
        try {
            OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
            EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Accept_Reject_Visit' LIMIT 1];
            CustomNotificationType notificationType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'FTC' LIMIT 1];
            List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
            if (oweaList.isEmpty()) {
                return;
            }
            Set<Id> visitIds = new Set<id>();
            for(Visit__c v : newVisits){
                visitIds.add(v.Id);
            }
            List<Visit__c> visitList = [SELECT Id,Lead__c,Lead__r.Specification_Opportunity__c from Visit__c where Id IN: visitIds AND Lead__r.Specification_Opportunity__c = null and Lead__c != null];
            Set<Id> noSpecificationVisits = new Set<Id>();
            for(Visit__c v: visitList){
                noSpecificationVisits.add(v.Id);
            }
            
            for (Visit__c visit : newVisits) {
                if (visit.OwnerId != null && String.valueOf(visit.OwnerId).startsWith('005') && (visit.Lead__c == null || (visit.Lead__c != null && noSpecificationVisits.contains(visit.Id)))) {
                    system.debug('firing email' + visit.Lead__c + visit.Lead__r.Specification_Opportunity__c);
                    User owner = [SELECT FirstName, LastName, Email FROM User WHERE Id = :visit.OwnerId LIMIT 1];
                    String htmlBody = template.HtmlValue;
                    htmlBody = htmlBody
                        .replace('{!Visit__c.OwnerFullName}', owner.FirstName + ' ' + owner.LastName)
                        .replace('{!Visit__c.Name}', visit.Name)
                        .replace('{!Visit__c.Id}', visit.Id)
                        .replace('{!Visit__c.Visit_Date_Time__c}', visit.Visit_Date_Time__c != null ? String.valueOf(visit.Visit_Date_Time__c) : '')
                        .replace('{!Visit__c.Visit_Status__c}', visit.Visit_Status__c != null ? visit.Visit_Status__c : '')
                        .replace('{!Visit__c.Visit_Type__c}', visit.Visit_Type__c != null ? visit.Visit_Type__c : '')
                        .replace('{!Visit__c.Visit_Description__c}', visit.Visit_Description__c != null ? visit.Visit_Description__c : '');
                    
                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    mail.setToAddresses(new List<String>{ owner.Email });
                    mail.setSubject(template.Subject);
                    mail.setHtmlBody(htmlBody);
                    mail.setOrgWideEmailAddressId(oweaList[0].Id);
                    mail.setSaveAsActivity(true);
                    mail.setWhatId(visit.Id);
                    emails.add(mail);
                    
                    Messaging.CustomNotification notification = new Messaging.CustomNotification();
                    notification.setTitle('New Visit has been Assigned To You');
                    notification.setBody('New Visit "' + visit.Name + '" has been assigned to you');
                    notification.setNotificationTypeId(notificationType.Id);
                    notification.setTargetId(visit.Id);
                    
                    Map<String, Object> eventRec = new Map<String, Object>();
                    eventRec.put('Subject', 'Visit scheduled on ' + visit.Visit_Date_Time__c.format('yyyy-MM-dd HH:mm'));
                    eventRec.put('StartDateTime', visit.Visit_Date_Time__c.format('yyyy-MM-dd HH:mm:ss'));
                    eventRec.put('TimeZone', UserInfo.getTimeZone().getID());
                    eventRec.put('EndDateTime', visit.Visit_Date_Time__c.addHours(1).format('yyyy-MM-dd HH:mm:ss'));
                    eventRec.put('Description', '');
                    System.enqueueJob(new queableToCreateOutlookEvent(eventRec, visit.Id));
                    try {
                        notification.send(new Set<String>{ visit.OwnerId });
                    } catch (Exception ne) {
                        System.debug('Failed to send notification for Visit ' + visit.Id + ': ' + ne.getMessage());
                    }
                }
            }
            if (!emails.isEmpty()) {
                System.debug('Sending ' + emails.size() + ' emails.');
                Messaging.sendEmail(emails);
            } else {
                System.debug('No emails to send.');
            }
        } catch (Exception e) {
            System.debug('error ===> ' + e.getLineNumber() + ' message ===> ' + e.getMessage());
        }
    }
    
    public static void beforeUpdate(List<Visit__c> newVisits, Map<Id, Visit__c> oldMap) {
        try{
            List<Visit__c> checkOutVisits = new List<Visit__c>();
            for(Visit__c v : newVisits) {
                Visit__c oldVisit = oldMap.get(v.Id);
                if(v.Check_Out_Location__Latitude__s != null && oldVisit.Check_Out_Location__Latitude__s != v.Check_Out_Location__Latitude__s) {
                    checkOutVisits.add(v);
                    system.debug('v ===> ' + v);
                }
            }
            
            if(!checkOutVisits.isEmpty()){
                List<Day_Visit_Plan__c> dayPlans = [SELECT Id, Start_Location__Latitude__s, Start_Location__Longitude__s FROM Day_Visit_Plan__c WHERE Start_Date__c = today LIMIT 1 ];
                system.debug('dayPlans ===> ' + dayPlans);
                List<Visit__c> todayVisits = [SELECT Id, Check_Out_Time__c, Check_Out_Location__Latitude__s, Check_Out_Location__Longitude__s FROM Visit__c 
                                              WHERE Visit_Date_Time__c = today AND Check_Out_Location__Latitude__s != null ORDER BY Check_Out_Time__c DESC LIMIT 1];
                system.debug('todayVisits ===> ' + todayVisits);
                Decimal startLat = null;
                Decimal startLon = null;
                if(!todayVisits.isEmpty()) {
                    startLat = todayVisits[0].Check_Out_Location__Latitude__s;
                    startLon = todayVisits[0].Check_Out_Location__Longitude__s;
                }else if(!dayPlans.isEmpty()) {
                    startLat = dayPlans[0].Start_Location__Latitude__s;
                    startLon = dayPlans[0].Start_Location__Longitude__s;
                }
                system.debug('startLat ===> ' + startLat);
                system.debug('startLon ===> ' + startLon);
                if(startLat != null){
                    for(Visit__c visit : checkOutVisits) {
                        if(visit.Visit_Address_GeoLocation__Latitude__s != null) {
                            visit.Travelled_Distance__c = calculateDistance(startLat, startLon, visit.Visit_Address_GeoLocation__Latitude__s, visit.Visit_Address_GeoLocation__Longitude__s);
                            system.debug('visit.Travelled_Distance__c ===> ' + visit.Travelled_Distance__c);
                        }
                    }
                }
            } 
        }catch(Exception e){
            system.debug('error ===> ' + e.getLineNumber() + ' message ===> ' + e.getMessage());
        }
    }
    
    public static Decimal calculateDistance(Decimal lat1, Decimal lon1, Decimal lat2, Decimal lon2) {
        Double radius = 6371; 
        Double dLat = (lat2 - lat1) * Math.PI / 180;
        Double dLon = (lon2 - lon1) * Math.PI / 180;
        Double a = Math.sin(dLat/2) * Math.sin(dLat/2) +
            Math.cos(lat1 * Math.PI / 180) * 
            Math.cos(lat2 * Math.PI / 180) *
            Math.sin(dLon/2) * Math.sin(dLon/2);
        Double c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
        Double distance = radius * c;
        Decimal roundedDistance = Decimal.valueOf(distance).setScale(2, RoundingMode.HALF_UP);
        return roundedDistance;
    }
}