public class CaseAssignmentHelper {

    public static void afterInsert(List<Case> newList) {
        try {
            List<Id> caseIds = new List<Id>();
            for (Case cs : newList) {
                    caseIds.add(cs.Id);
            }
            System.enqueueJob(new CreateOneDriveFoldersQueueable(caseIds));
        } catch (Exception e) {
            System.debug('Error in Case afterInsert: ' + e.getMessage());
            System.debug('Line number: ' + e.getLineNumber());
        }
    }

    public static void assignQueue(List<Case> casesToAssign) {
    Group queue = [
        SELECT Id
        FROM Group
        WHERE DeveloperName = 'Ardex_Service_Queue'
        AND Type = 'Queue'
        LIMIT 1
    ];

    // Collect domains from incoming cases
    Set<String> emailDomains = new Set<String>();

    for (Case c : casesToAssign) {
        if (c.SuppliedEmail != null && c.SuppliedEmail.contains('@')) {
            emailDomains.add(c.SuppliedEmail);
        }
    }
    System.debug('emailDomains==>'+emailDomains);

    Map<String, Id> domainToAccountId = new Map<String, Id>();
    if (!emailDomains.isEmpty()) {
        for (Account acc : [
            SELECT Id, Website, Email__c
            FROM Account
            WHERE Website IN :emailDomains OR Email__c IN :emailDomains
        ]) {
            if (acc.Website != null) {
                domainToAccountId.put(acc.Website.toLowerCase(), acc.Id);
            }
            if (acc.Email__c != null) {
                domainToAccountId.put(acc.Email__c.toLowerCase(), acc.Id);
            }
        }
    }
       System.debug('domainToAccountId==>'+domainToAccountId);


    for (Case c : casesToAssign) {
        
        if (c.Type == null) {
            c.OwnerId = queue.Id;
        }

        
        if (c.SuppliedEmail != null && c.SuppliedEmail.contains('@')) {
            if (domainToAccountId.containsKey(c.SuppliedEmail)) {
                c.AccountId = domainToAccountId.get(c.SuppliedEmail);
            }
        }
    }
}

    public static void restrictEdits(List<Case> newCases, Map<Id, Case> oldCaseMap) {
        for (Case c : newCases) {
            Case oldCase = oldCaseMap.get(c.Id);

            
            if (c.OwnerId == UserInfo.getUserId()) {

               
                if (!oldCase.Is_Accepted__c	) {

                   
                    Map<String, SObjectField> fieldsMap = Case.SObjectType.getDescribe().fields.getMap();
                    for (String fieldName : fieldsMap.keySet()) {

                       
                        if (fieldName == 'Is_Accepted__c') continue;

                       
                        if (c.get(fieldName) != oldCase.get(fieldName)) {
                            c.addError('You must accept the case before editing any fields.');
                            break; 
                        }
                    }
                }
            }
        }
    }
    


    /*
    public static void sendEmailstoQueueMembers(List<Case> newCases) {
    Group queueGroup = [SELECT Id FROM Group WHERE DeveloperName = 'Ardex_Service_Queue' AND Type = 'Queue' LIMIT 1];
    Id queueGroupId = queueGroup.Id;
        
        for(Case cs : newCases){
             System.debug('cs.Type ==>'+cs.Type);
             if(cs.Origin == 'Dealer Portal'){
                CaseAssignmentContoller.logisticAssignmentGroup(cs.Id);
            } else if(cs.Project__c != null  && cs.Type == 'Testing'){
                 CaseAssignmentContoller.assignProjectOwnerBasisPincode(cs.Id,cs.Type);
             }else if(cs.Project__c != null){
                 CaseAssignmentContoller.assignProjectOwnerBasisPincode(cs.Id,'	On-site Training');
             }else if(cs.Type != null && cs.Type == 'Complaint (Product / Application)'){
                 CaseAssignmentContoller.assignToResearchAndDevelopment(cs.Id);
             }else if(cs.Type != null && cs.Type == 'On-site Sampling' && cs.Service_team__c == 'CTS'){
                 CaseAssignmentContoller.assignCasesOwnerBasisPincode(cs.Id);
             }else if(cs.Type != null && cs.Type == 'On-site Sampling' && cs.Service_team__c == 'Sales'){
                 CaseAssignmentContoller.assignCasesOwnerBasisPincode(cs.Id);
             }
         }

    List<GroupMember> queueMembers = [
        SELECT UserOrGroupId FROM GroupMember WHERE GroupId = :queueGroupId
    ];

    Set<Id> userIds = new Set<Id>();
    for (GroupMember gm : queueMembers) {
        if (gm.UserOrGroupId.getSObjectType() == User.SObjectType) {
            userIds.add(gm.UserOrGroupId);
        }
    }

    List<User> users = [
        SELECT Id, Email FROM User
        WHERE Id IN :userIds AND IsActive = true AND Email != null
    ];

    List<String> emailAddresses = new List<String>();
    for (User u : users) {
        emailAddresses.add(u.Email);
    }
        emailAddresses.add('vamsi36560@gmail.com');

    List<Messaging.SingleEmailMessage> emailMessages = new List<Messaging.SingleEmailMessage>();

    for (Case c : newCases) {
        if (c.OwnerId == queueGroupId) {

            String htmlBody = '<!DOCTYPE html><html><head><style>'
                + 'body { font-family: Arial, sans-serif; color: #333333; background-color: #f4f4f9; }'
                + '.container { width: 80%; max-width: 600px; margin: 0 auto; background-color: #ffffff; border: 1px solid #dddddd; border-radius: 8px; }'
                + '.header { text-align: center; padding: 10px 0; background-color: #5c5c5c; color: #ffffff; font-size: 24px; font-weight: bold; }'
                + '.content { padding: 20px; line-height: 1.6; }'
                + '.content h2 { color: #5c5c5c; font-size: 20px; }'
                + '.button-container { text-align: center; }'
                + '.button { display: inline-block; padding: 10px 15px; margin: 20px 0; background-color: #5c5c5c; color: #ffffff; text-decoration: none; border-radius: 5px; font-weight: bold; }'
                + '.footer { text-align: center; font-size: 12px; color: #888888; padding: 10px; border-top: 1px solid #dddddd; margin-top: 20px; }'
                + '</style></head><body><div class="container">'
                + '<div class="header">New Case Assigned: ' + c.CaseNumber + '</div>'
                + '<div class="content"><p>A new case has been assigned to your queue. Please find the details below:</p>'
                + '<h2>Case Details:</h2>'
                + '<p><strong>Subject:</strong> ' + c.Subject + '</p>'
                + '<p><strong>Case Number:</strong> ' + c.CaseNumber + '</p>'
                + '<p><strong>Priority:</strong> ' + c.Priority + '</p>'
                + '<p><strong>Status:</strong> ' + c.Status + '</p>'
                + '<p><strong>Description:</strong><br />' + c.Description + '</p>'
                + '<div class="button-container">'
                + '<a href="https://power-speed-75952--uat.sandbox.my.salesforce-setup.com/lightning/r/Case/' + c.Id + '/view" class="button">'
                + 'View Case in Salesforce</a></div></div>'
                + '<div class="footer"><p>This is an automated message from Salesforce. Please do not reply.</p>'
                + '<p>&copy; 2025 Ardex Endura. All rights reserved.</p></div></div></body></html>';

            Messaging.SingleEmailMessage email = new Messaging.SingleEmailMessage();
            email.setToAddresses(emailAddresses);
            email.setSubject('New Case Assigned: ' + c.Subject);
            email.setHtmlBody(htmlBody);
            email.setSaveAsActivity(true);
            email.setWhatId(c.Id); // Links to Case record
            emailMessages.add(email);
        }
    }

    if (!emailMessages.isEmpty()) {
        system.debug('emailMessages==>'+emailMessages);
        Messaging.sendEmail(emailMessages, false);
        System.debug('Emails sent successfully!');
    }
}
*/
         
    
     public static void sendEmailsOnOwnerChange(List<Case> newCases, Map<Id, Case> oldMap) {
         System.debug('newCases==>'+newCases);
         System.debug('oldMap==>'+oldMap);
        List<Messaging.SingleEmailMessage> emailMessages = new List<Messaging.SingleEmailMessage>();
        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        EmailTemplate userTemplate = [SELECT Id FROM EmailTemplate WHERE DeveloperName = 'Case_Assigned_To_User' LIMIT 1];
        EmailTemplate contactTemplate = [SELECT Id FROM EmailTemplate WHERE DeveloperName = 'Case_Assigned_Contact_Notification' LIMIT 1];
          
        CustomNotificationType notifType = [SELECT Id FROM CustomNotificationType WHERE DeveloperName = 'Case_Assigned' LIMIT 1 ]; 
         System.debug('Notification Type ==> ' + notifType);

        for (Case newCase : newCases) {
            Case oldCase = oldMap.get(newCase.Id);
            if(oldCase.Type == null && newCase.Type == 'Complaint (Product / Application)'){
                CaseAssignmentContoller.assignToResearchAndDevelopment(newCase.Id);
            }if(oldCase.Type == null && newCase.Type == 'On-site Sampling'){
                 CaseAssignmentContoller.assignToSalesMember(newCase.Id);
             }
                


            // Detect change from queue to user
             if(oldCase.OwnerId != newCase.OwnerId) {
                User assignedUser;
                Contact caseContact;

                // Check if new owner is a User (not a queue)
                if (newCase.OwnerId != null && String.valueOf(newCase.OwnerId).startsWith('005')) {
                    assignedUser = [SELECT Id, Name, Email FROM User WHERE Id = :newCase.OwnerId LIMIT 1];
                    System.debug('assignedUser ==>' + assignedUser);
                    System.debug('caseContact ==>' + caseContact);  

                    if (assignedUser.Email != null) {
                        Messaging.SingleEmailMessage userEmail = new Messaging.SingleEmailMessage();
                        userEmail.setTargetObjectId(assignedUser.Id);
                        userEmail.setTemplateId(userTemplate.Id);
                        userEmail.setOrgWideEmailAddressId(oweaList[0].Id);
                        userEmail.setWhatId(newCase.Id);
                        userEmail.setSaveAsActivity(false);
                        userEmail.setTreatTargetObjectAsRecipient(true);
                        emailMessages.add(userEmail);
                    }

                      // Send to Case Contact
                if (newCase.ContactId != null) {
                    caseContact = [SELECT Id, Name, Email FROM Contact WHERE Id = :newCase.ContactId LIMIT 1];

                    if (caseContact.Email != null) {
                        Messaging.SingleEmailMessage contactEmail = new Messaging.SingleEmailMessage();
                        contactEmail.setTargetObjectId(caseContact.Id);
                        contactEmail.setOrgWideEmailAddressId(oweaList[0].Id);
                        contactEmail.setTemplateId(contactTemplate.Id);
                        contactEmail.setWhatId(newCase.Id);
                        contactEmail.setSaveAsActivity(true);
                          
                        emailMessages.add(contactEmail);
                    }
                    
                }
                    
                   if (notifType != null) {
                    Messaging.CustomNotification notif = new Messaging.CustomNotification();
                    notif.setTitle('New Case Assigned');
                    notif.setBody('Case ' + newCase.CaseNumber + ' has been assigned to you.');
                    notif.setNotificationTypeId(notifType.Id);
                    notif.setTargetId(newCase.Id);
                    notif.setSenderId(UserInfo.getUserId());
                    notif.send(new Set<String>{ String.valueOf(assignedUser.Id) });
                    System.debug('Notification Object ==> ' + notif);

                }
                 
                    
                }

              
            }
        }
        System.debug('emailMessages==>'+emailMessages);

        if (!emailMessages.isEmpty()) {
            try {
                Messaging.sendEmail(emailMessages, false);
            } catch (Exception e) {
                System.debug('Error sending case assignment emails: ' + e.getMessage());
            }
        }
        
         
     
    }
    
    
    public static Void assignServiceType(Case newCase){
        try{
            if(newCase.Type == 'On-site Sampling'){
              //  CaseAssignmentContoller.getNextAssignee(newCase.Id);
            }else if((newCase.Type == 'On-site Training'  || newCase.Type == 'Project Supervision' || newCase.Type == 'Testing') && newCase.Project__c != null){
                // CaseAssignmentContoller.assignProjectOwnerBasisPincode(newCase.Project__c,newCase.Id);
            }else if(newCase.Type == 'Complaint (Product / Application)'){
                CaseAssignmentContoller.assignOwner(newCase.Id);
            }
            
        }catch (Exception e) {
            System.debug('Getting error While Assigning Service Type ' + e.getMessage());
        }
        
    }


    //Chenchu Lakshmi
    //Method to get the account details
    @AuraEnabled(cacheable=true)
    public static List<String> getAccountAddresses(String accountId){      
        Set<String> setOfAddress=new Set<String>();

       try{
             if(accountId!=null){
          
            List<Address__c> addressList=[SELECT Id,Name,Shipping_Address__c,Account__r.Name,Account__r.BillingAddress,Account__r.ShippingAddress
                                          FROM Address__c WHERE Account__c=:accountId];                                         
           if(!addressList.isEmpty()){
              for(Address__c address:addressList){
                if(address.Shipping_Address__c!=null){
                      setOfAddress.add(
                                 (address.Shipping_Address__c.getStreet() != null ? address.Shipping_Address__c.getStreet() + ',' : ',') +
                                 (address.Shipping_Address__c.getCity() != null ? address.Shipping_Address__c.getCity() + ',' : ',') +
                                 (address.Shipping_Address__c.getState() != null ? address.Shipping_Address__c.getState() + ',' : ',') +
                                 (address.Shipping_Address__c.getPostalCode() != null ? address.Shipping_Address__c.getPostalCode() + ',' : ',') +
                                 (address.Shipping_Address__c.getCountry() != null ? address.Shipping_Address__c.getCountry() : ','));
                }
              }
             if(addressList[0].Account__r.ShippingAddress != null) {
                                     setOfAddress.add(
                                          (addressList[0].Account__r.ShippingAddress.getStreet() != null ? addressList[0].Account__r.ShippingAddress.getStreet() + ',' : ',') +
                                          (addressList[0].Account__r.ShippingAddress.getCity() != null ? addressList[0].Account__r.ShippingAddress.getCity() + ',' : ',') +
                                          (addressList[0].Account__r.ShippingAddress.getState() != null ? addressList[0].Account__r.ShippingAddress.getState() + ',' : ',') +
                                          (addressList[0].Account__r.ShippingAddress.getPostalCode() != null ? addressList[0].Account__r.ShippingAddress.getPostalCode() + ',' : ',') +
                                          (addressList[0].Account__r.ShippingAddress.getCountry() != null ? addressList[0].Account__r.ShippingAddress.getCountry() : ','));
             }

            if(addressList[0].Account__r.BillingAddress != null) {
                                    setOfAddress.add(
                                         (addressList[0].Account__r.BillingAddress.getStreet() != null ? addressList[0].Account__r.BillingAddress.getStreet() + ',' : ',') +
                                         (addressList[0].Account__r.BillingAddress.getCity() != null ? addressList[0].Account__r.BillingAddress.getCity() + ',' : ',') +
                                         (addressList[0].Account__r.BillingAddress.getState() != null ? addressList[0].Account__r.BillingAddress.getState() + ',' : ',') +
                                         (addressList[0].Account__r.BillingAddress.getPostalCode() != null ? addressList[0].Account__r.BillingAddress.getPostalCode() + ',' : ',') +
                                         (addressList[0].Account__r.BillingAddress.getCountry() != null ? addressList[0].Account__r.BillingAddress.getCountry() : ',') );
             }
           }
            return new List<String>(setOfAddress);       
        }
       }catch(Exception e){
        System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
       }
        return null;
    }

    @AuraEnabled(cacheable=true)
    public static Map<String, String> getStateCodeMap(){
         Map<String, String> stateCodeMap = new Map<String, String>();
           try{
                 Schema.DescribeFieldResult F2 = Case.Address__StateCode__s.getDescribe();
                List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
                System.debug('P2 ---> ' + P2);
                for(Schema.PicklistEntry p: P2) {
                    if(!stateCodeMap.containsKey(p.getLabel())) {
                        stateCodeMap.put(p.getLabel(), p.getValue());
                    }
                }
                System.debug('stateMapp===>'+stateCodeMap);
                return stateCodeMap;
           }catch(Exception e){
            System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
            return null;
           }
    }
    
    @AuraEnabled
    public static void assignCaseOwner(List<Case> caseList){
       try{
            if(!caseList.isEMpty()){
                Set<String> caseIds=new Set<String>();
                for(Case ca:caseList){
                    caseIds.add(ca.Id);
                }
                
                List<Case> cases=[SELECT Id,OwnerId,Owner.Email,Owner.Name,Training_Requested_By__r.Name,Is_Material_Available_On_Site__c,Sample_Demo__c,Sample_Demo__r.Name,  RecordType.Name,Contact.Name,Account.Name,Visit_Date_Time__c,Region__c,Request_raised_by__r.Name,Product_Segement__c,Product_Sub_Segement__c,Area_of_Application__c,Status,CreatedDate FROM Case WHERE RecordType.DeveloperName IN ('On_site_Training','On_site_Sampling','On_site_Testing') AND Id IN:caseIds];
               /* for(Case ca:cases){
                   CaseAssignmentContoller.assignProjectOwnerBasisPincode1(cases[0].Id);
                }*/
                sendEmail(cases);
            }
        }catch(Exception e){
            System.debug('Error at Line ' + e.getLineNumber() + ': ' + e.getMessage());
        }
    }
    
    public static void sendEmail(List<Case>cases){
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        try{
             EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Case_Assignment_Mail' LIMIT 1];
             OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
            for(Case cs : cases){
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setTemplateId(template.Id);
                mail.setTargetObjectId(cs.OwnerId);
                mail.setWhatId(cs.Id);
                mail.setSaveAsActivity(false);
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                system.debug('emails ==> ' + mail);
                emails.add(mail);

                System.debug('emails'+emails);
            }
            if (!emails.isEmpty()) {
                Messaging.sendEmail(emails);
                System.debug('Email sent successfully');
            }
        }Catch(Exception e){
            System.debug('Failed to send Emails===>'+e.getMessage());
            System.debug('Email send error ===> Line: ' + e.getLineNumber() + ' | Message: ' + e.getMessage());
        }
    }
    
    public static void caseAssignment(List<Case> newCases, Map<Id, Case> oldCaseMap){

        Set<Id> newOwnerIds = new Set<Id>();

        for(Case c : newCases) {
            Case oldCase = oldCaseMap.get(c.Id);
            if(oldCase != null && oldCase.OwnerId != c.OwnerId){
                newOwnerIds.add(c.OwnerId);
            }
        }

        if(newOwnerIds.isEmpty()) return;

        Map<Id, User> userData = new Map<Id, User>(
            [SELECT Id, ManagerId FROM User WHERE Id IN :newOwnerIds]
        );

        Id currentUserId = UserInfo.getUserId();

        for(Case c : newCases) {
            Case oldCase = oldCaseMap.get(c.Id);

            if(oldCase != null && oldCase.OwnerId != c.OwnerId){

                if(!userData.containsKey(c.OwnerId)){
                    continue; 
                }

                User newOwner = userData.get(c.OwnerId);

                if(newOwner != null && newOwner.ManagerId == currentUserId){
                    c.Assigned_By_Manager__c = true;
                } 
                else {
                   // c.addError('Only the user\'s manager can assign this case to them.');
                }
            }
        }
    }
}