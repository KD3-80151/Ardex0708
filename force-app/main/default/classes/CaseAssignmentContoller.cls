public class CaseAssignmentContoller {

    public static void assignCasesOwnerBasisPincode(String caseId) {
        if (String.isBlank(caseId)) return;

        Case csRecord = [SELECT Id, Subject, Address__PostalCode__s, Service_team__c FROM Case WHERE Id = :caseId LIMIT 1];

        if (String.isBlank(csRecord.Address__PostalCode__s)) return;
       
        String businessUnit = (csRecord.Service_team__c == 'CTS')? 'CTS' : 'Infrastructure and Industrial';
        String uniqueKey = csRecord.Address__PostalCode__s + '|' + businessUnit;

        Map<String, Territory_Pincode_Mapping__c> buPinToRecordMap = new Map<String, Territory_Pincode_Mapping__c>();
        List<Territory_Pincode_Mapping__c> territoryPinMappings =
            QueryRepository.getTerritoryMappingsByPincodes(new Set<String>{ csRecord.Address__PostalCode__s });

        for (Territory_Pincode_Mapping__c tmap : territoryPinMappings) {
            if (!String.isBlank(tmap.Pincode_With_BU__c)) {
                buPinToRecordMap.put(tmap.Pincode_With_BU__c, tmap);
            }
        }

        if (!buPinToRecordMap.containsKey(uniqueKey)) return;
           
        Territory_Pincode_Mapping__c mappingRec = buPinToRecordMap.get(uniqueKey);

 
        if (mappingRec.Assigned_To__c == null) return;

        try {
            Case updateCase = new Case(
                Id = csRecord.Id,
                OwnerId = mappingRec.Assigned_To__c
            );
            update updateCase;
            System.debug('Case ' + csRecord.Id + ' owner updated to ' + mappingRec.Assigned_To__c);
        } catch (Exception e) {
            System.debug('Error updating Case: ' + e.getMessage() + ' at line ' + e.getLineNumber());
        }
    }


    
    
    public static Map<Id, Id> getAssignedUsers(List<Id> territoryIdList) {
       
        List<UserTerritory2Association> utaList = [
            SELECT UserId, Territory2Id 
            FROM UserTerritory2Association 
            WHERE Territory2Id IN :territoryIdList 
            AND IsActive = true
        ];

        Map<Id, Id> territoryToUserMap = new Map<Id, Id>();

        for (UserTerritory2Association uta : utaList) {
            if (!territoryToUserMap.containsKey(uta.Territory2Id)) {
                territoryToUserMap.put(uta.Territory2Id, uta.UserId);
            }
        }

        return territoryToUserMap;
    }
    public static Id assignToSalesMember(String caseId) {
        try {
            Assignment_Group__c assignGroup = [SELECT Id, Name, Last_Allocated_RRID__c FROM Assignment_Group__c WHERE Name = : 'SalesAssignment' LIMIT 1];
            List<Assignment_Group_Member__c> members = [SELECT Id, Assignment_Id__c, Active__c, Group_Member__c FROM Assignment_Group_Member__c WHERE Assignment_Group__c = :assignGroup.Id AND Active__c = TRUE ORDER BY Assignment_Id__c];
            if (members.isEmpty()) {
                return null; 
            }
            Decimal lastAssignedId = assignGroup.Last_Allocated_RRID__c;
            Assignment_Group_Member__c nextAssignee;
            if (lastAssignedId == null) {  
                nextAssignee = members[0];
            } else {
                Integer nextIndex = 0;
                for (Integer i = 0; i < members.size(); i++) {
                    if (members[i].Assignment_Id__c == lastAssignedId) {
                        nextIndex = i + 1;
                        break;
                    }
                }
                if (nextIndex >= members.size()) {
                    nextIndex = 0;
                }
                nextAssignee = members[nextIndex];
            }
            assignGroup.Last_Allocated_RRID__c = nextAssignee.Assignment_Id__c;
            update assignGroup;
            List<Case> getCaseRecord = [Select Id, OwnerId From Case Where Id =: caseId Limit 1];
            if(!getCaseRecord.isEmpty()) {
                getCaseRecord[0].OwnerId = nextAssignee.Group_Member__c;
                getCaseRecord[0].Service_team__c = 'Sales';
                update getCaseRecord;
            }
            return  nextAssignee.Group_Member__c;
        } catch (Exception e) {
            System.debug('ERROR in CaseAssignmentContoller.getNextAssignee(): ' + e.getMessage() + ' at line ' + e.getLineNumber());
            return null;
        }
    }


    /**
     * Use this method to assign territories basis PinCode of Project When Case is On-site Training / Testing
     */
    public static void assignProjectOwnerBasisPincode(String caseId, String caseType) {
        if (String.isBlank(caseId)) return;
   
        Case caseRecord = [SELECT Id, Project__c FROM Case WHERE Id = :caseId LIMIT 1];

        if (String.isBlank(caseRecord.Project__c)) return;
  
        Project__c projectDetails = [SELECT Id, Project_Location__PostalCode__s FROM Project__c WHERE Id = :caseRecord.Project__c LIMIT 1];

        if (String.isBlank(projectDetails.Project_Location__PostalCode__s)) return;

        String businessUnit = 'CTS'; 
        String uniqueKey = projectDetails.Project_Location__PostalCode__s + '|' + businessUnit;

        List<Territory_Pincode_Mapping__c> territoryPinMappings = QueryRepository.getTerritoryMappingsByPincodes(
                new set<String>{ projectDetails.Project_Location__PostalCode__s }
            );

        if (territoryPinMappings.isEmpty()) return;
          

        Map<String, Territory_Pincode_Mapping__c> buPinToRecordMap = new Map<String, Territory_Pincode_Mapping__c>();
        for (Territory_Pincode_Mapping__c tmap : territoryPinMappings) {
            if (!String.isBlank(tmap.Pincode_With_BU__c)) {
                buPinToRecordMap.put(tmap.Pincode_With_BU__c, tmap);
            }
        }

        if (!buPinToRecordMap.containsKey(uniqueKey)) return;

        Territory_Pincode_Mapping__c mappingRec = buPinToRecordMap.get(uniqueKey);

        if (String.isBlank(mappingRec.Assigned_To__c)) return;

        try {
            Case updateCase = new Case(
                Id = caseRecord.Id,
                OwnerId = mappingRec.Assigned_To__c,
                Service_team__c = businessUnit,
                Type = caseType
            );
            update updateCase;
            System.debug('Case ' + updateCase.Id + ' owner updated to ' + updateCase.OwnerId);
        } catch (Exception e) {
            System.debug('Error updating Case: ' + e.getMessage() + ' at line ' + e.getLineNumber());
        }
    }
    
    
     public static void assignProjectOwnerBasisPincode1(String caseId) {
        if (String.isBlank(caseId)) return;
   
        Case caseRecord = [SELECT Id,AccountId,Sample_Demo__c,CaseNumber FROM Case WHERE Id = :caseId LIMIT 1];
		Account accountDetails;
        String uniqueKey;
        String businessUnit = 'CTS'; 
        List<Sample_Demo__c> sampleRec;
        List<Territory_Pincode_Mapping__c> territoryPinMappings;
         
         if (!String.isBlank(caseRecord.AccountId)){
              accountDetails = [SELECT Id,BillingPostalCode FROM Account WHERE Id = :caseRecord.AccountId LIMIT 1];
             uniqueKey = accountDetails.BillingPostalCode + '|' + businessUnit;
              territoryPinMappings = QueryRepository.getTerritoryMappingsByPincodes(
                new set<String>{ accountDetails.BillingPostalCode }
            );
         }else if(!String.isBlank(caseRecord.Sample_Demo__c)){
             sampleRec = [select Id,Lead__r.PostalCode from Sample_Demo__c where Id =: caseRecord.Sample_Demo__c];
             uniqueKey = sampleRec[0].Lead__r.PostalCode + '|' + businessUnit;
              territoryPinMappings = QueryRepository.getTerritoryMappingsByPincodes(
                new set<String>{ sampleRec[0].Lead__r.PostalCode }
            );
         }
        if (territoryPinMappings.isEmpty()) return;
         
        Map<String, Territory_Pincode_Mapping__c> buPinToRecordMap = new Map<String, Territory_Pincode_Mapping__c>();
        for (Territory_Pincode_Mapping__c tmap : territoryPinMappings) {
            if (!String.isBlank(tmap.Pincode_With_BU__c)) {
                buPinToRecordMap.put(tmap.Pincode_With_BU__c, tmap);
            }
        }

        if (!buPinToRecordMap.containsKey(uniqueKey)) return;

        Territory_Pincode_Mapping__c mappingRec = buPinToRecordMap.get(uniqueKey);

        if (String.isBlank(mappingRec.Assigned_To__c)) return;

        try {
            List<Case> caseRec = [select Id,ownerId from Case Where CreatedDate = today and ownerId = :mappingRec.Assigned_To__c];
            System.debug('caseRec==>'+caseRec);
            if(caseRec.isEmpty()  || caseRec.size() < 2){
                    Case updateCase = new Case(
                    Id = caseRecord.Id,
                    OwnerId = mappingRec.Assigned_To__c,
                    Service_team__c = businessUnit,
                    Status = 'Assigned'

                );
                update updateCase;
                 System.debug('Case ' + updateCase.Id + ' owner updated to ' + updateCase.OwnerId);
            System.debug('update owner...'+updateCase.OwnerId);
                
                
                List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
                EmailTemplate template = [ SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Case_Assignment_Mail' LIMIT 1];
                OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
                List<Case> casess=[SELECT Id,OwnerId,Owner.Email,Owner.Name,Training_Requested_By__r.Name,Is_Material_Available_On_Site__c,Sample_Demo__c,Sample_Demo__r.Name,  RecordType.Name,Contact.Name,Account.Name,Visit_Date_Time__c,Region__c,Request_raised_by__r.Name,Product_Segement__c,Product_Sub_Segement__c,Area_of_Application__c,Status,CreatedDate FROM Case WHERE RecordType.DeveloperName IN ('On_site_Training','On_site_Sampling','On_site_Testing') AND Id =:caseRecord.Id];
                
                System.debug('casess==>'+casess);
               
                        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                        mail.setTemplateId(template.Id);
                        mail.setTargetObjectId(casess[0].OwnerId);
                        mail.setWhatId(casess[0].Id);
                        mail.setSaveAsActivity(true);
                        mail.setOrgWideEmailAddressId(oweaList[0].Id);
                        System.debug('casessId==>'+casess[0].Id);
                        system.debug('emails ==> ' + mail);
                        emails.add(mail);
                    
                    if (!emails.isEmpty()) {
                        Messaging.sendEmail(emails);
                        System.debug('Email sent successfully');
                    }

            }else{
                List<User> userList = [
        SELECT Id, Name, ManagerId, Manager.Name, Manager.Email
        FROM User
        WHERE Id = :mappingRec.Assigned_To__c
        LIMIT 1
    ];

    if (!userList.isEmpty() && userList[0].ManagerId != null) {
        User assignedUser = userList[0];
        User manager = [SELECT Id, Name, Email FROM User WHERE Id = :assignedUser.ManagerId LIMIT 1];
        System.debug('manager==?'+manager.Id);
        
        Case updateCase = new Case(
                    Id = caseRecord.Id,
                    OwnerId = manager.Id,
                    Service_team__c = businessUnit,
                    Status = 'Assigned'

                );
        update updateCase;
        
        System.debug('updateCase==>'+updateCase);
        
        

       
        EmailTemplate alertTemplate = [ SELECT Id, HtmlValue FROM EmailTemplate WHERE DeveloperName = 'Case_Assignment_Alert_Manager' LIMIT 1];

       
        String htmlBody = alertTemplate.HtmlValue;
        htmlBody = htmlBody
            .replace('{!ManagerName}', manager.Name)
            .replace('{!AssignedUserName}', assignedUser.Name)
            .replace('{!CaseNumber}', caseRecord.CaseNumber)
            .replace('{!CaseId}', caseRecord.Id)
            .replace('{!$Label.Instance_URL}', System.URL.getOrgDomainUrl().toExternalForm());

        // 🔹 Dynamic Subject Line
        String subject = 'Action Required: {!AssignedUserName} Already Assigned Two Cases Today';
        subject = subject.replace('{!AssignedUserName}', assignedUser.Name);

        // Send email to manager
        Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
        mail.setToAddresses(new String[] { manager.Email });
        mail.setSubject(subject);
        mail.setHtmlBody(htmlBody);

        Messaging.sendEmail(new Messaging.SingleEmailMessage[] { mail });

        System.debug('Alert email sent to manager: ' + manager.Email);
                

            }
        }  
           
        } catch (Exception e) {
            System.debug('Error updating Case: ' + e.getMessage() + ' at line ' + e.getLineNumber());
        }
    }
    
    
    
    

    
    /**
 * Use this method to assign R&D Users When Type is (Complaint (Product / Application))
 */
    public static Id assignToResearchAndDevelopment(String caseId) {
        try {
            Assignment_Group__c assignGroup = [SELECT Id, Name, Last_Allocated_RRID__c FROM Assignment_Group__c WHERE Name = : 'R&D Assignment' LIMIT 1];
            List<Assignment_Group_Member__c> members = [SELECT Id, Assignment_Id__c, Active__c, Group_Member__c FROM Assignment_Group_Member__c WHERE Assignment_Group__c = :assignGroup.Id AND Active__c = TRUE ORDER BY Assignment_Id__c];
            if (members.isEmpty()) {
                return null; 
            }
            Decimal lastAssignedId = assignGroup.Last_Allocated_RRID__c;
            Assignment_Group_Member__c nextAssignee;
            if (lastAssignedId == null) {  
                nextAssignee = members[0];
            } else {
                Integer nextIndex = 0;
                for (Integer i = 0; i < members.size(); i++) {
                    if (members[i].Assignment_Id__c == lastAssignedId) {
                        nextIndex = i + 1;
                        break;
                    }
                }
                if (nextIndex >= members.size()) {
                    nextIndex = 0;
                }
                nextAssignee = members[nextIndex];
            }
            assignGroup.Last_Allocated_RRID__c = nextAssignee.Assignment_Id__c;
            update assignGroup;
            List<Case> getCaseRecord = [Select Id, OwnerId From Case Where Id =: caseId Limit 1];
            System.debug('nextAssignee.Group_Member__c==>'+nextAssignee.Group_Member__c);
            if(!getCaseRecord.isEmpty()) {
                getCaseRecord[0].OwnerId = nextAssignee.Group_Member__c;
                getCaseRecord[0].Service_team__c = 'R&D';
                update getCaseRecord;
                System.debug('getCaseRecord==>'+getCaseRecord);
            }
            return  nextAssignee.Group_Member__c;
        } catch (Exception e) {
            System.debug('ERROR in CaseAssignmentContoller.assignToResearchAndDevelopment(): ' + e.getMessage() + ' at line ' + e.getLineNumber());
            return null;
        }
    }





     /**
     * Use this method to assign Owner Based on Account Team members 
     */

    public static void assignOwner(String caseId) {
        try{
            List<Case> caseRecords = [Select Id, OwnerId, AccountId,Service_team__c, Account.OwnerId From Case Where Id =: caseId];
            if (caseRecords.isEmpty()) return;
            Case currentCase = caseRecords[0];
            currentCase.Service_team__c = 'R&D';
            update currentCase;
            Boolean ownerAssigned = false;

            List<AccountTeamMember> accountMembers = [SELECT Id, UserId, User.Name, TeamMemberRole, AccountId  FROM AccountTeamMember  WHERE AccountId = :currentCase.AccountId];
            if (!accountMembers.isEmpty()) {
                for (AccountTeamMember accMember : accountMembers) {
                    if (currentCase.Service_team__c == 'Logistics' && accMember.TeamMemberRole == 'Logistics' && accMember.UserId != null) {
                        currentCase.OwnerId = accMember.UserId;
                        ownerAssigned = true;
                        break;
                    } else if (currentCase.Service_team__c == 'R&D' && accMember.TeamMemberRole == 'R&D' && accMember.UserId != null) {
                        currentCase.OwnerId = accMember.UserId;
                        ownerAssigned = true;
                        break;
                    }
                }
            }
            if (!ownerAssigned) {
                
                Group queue = [SELECT Id FROM Group WHERE Type = 'Queue' AND DeveloperName = 'Default_Case_Queue' LIMIT 1];
                List<GroupMember> members = [SELECT UserOrGroupId FROM GroupMember WHERE GroupId = :queue.Id];
                List<Id> userIds = new List<Id>();
                for (GroupMember gm : members) {
                    if (gm.UserOrGroupId.getSObjectType() == User.SObjectType) {
                        userIds.add(gm.UserOrGroupId);
                    }
                }
                List<User> queueUsers = [SELECT Id,Name, Email,IsActive FROM User WHERE Id IN :userIds AND IsActive = true];
                currentCase.OwnerId = queue.Id;
                currentCase.Service_team__c = 'R&D';
                sendCaseAssignmentEmail(currentCase.Id, queueUsers);
            }
            update currentCase;
        }Catch(Exception e){
            System.debug('--- error'+ e.getMessage());
            System.debug('--- line no'+ e.getLineNumber());
        }
            
     }

    public static void sendCaseAssignmentEmail(Id caseId, List<User> queueUsers) {
        System.debug('queueUsers ==> ' + queueUsers);

        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
        EmailTemplate template = [SELECT Id FROM EmailTemplate WHERE DeveloperName = 'Case_Assign_Queue' LIMIT 1];
        System.debug('template ==> ' + template);

        for (User userRec : queueUsers) {
            System.debug('Preparing email for: ' + userRec.Name + ' | Email: ' + userRec.Email);

            if (userRec.IsActive && String.isNotBlank(userRec.Email)) {
                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                mail.setOrgWideEmailAddressId(oweaList[0].Id);
                mail.setTemplateId(template.Id);
                mail.setTargetObjectId(userRec.Id);
                mail.setWhatId(caseId);
                mail.setSaveAsActivity(false);
                emails.add(mail);
            } else {
                System.debug('Skipping inactive or email-less user: ' + userRec.Name);
            }
        }

        System.debug('Prepared Emails ==> ' + emails);

        if (!emails.isEmpty()) {
            try {
                Messaging.sendEmail(emails, false);
                System.debug('Emails sent successfully');
            } catch (Exception e) {
                System.debug('Email Send Error: ' + e.getMessage());
            }
        }
    }



     /**
 * Use this method to assign to Logistic Users (Case are coming from Dealer Portal)
 */
    public static Id logisticAssignmentGroup(String caseId) {
        try {
            Assignment_Group__c assignGroup = [SELECT Id, Name, Last_Allocated_RRID__c FROM Assignment_Group__c WHERE Name = : 'Logistic Assignment' LIMIT 1];
            List<Assignment_Group_Member__c> members = [SELECT Id, Assignment_Id__c, Active__c, Group_Member__c FROM Assignment_Group_Member__c WHERE Assignment_Group__c = :assignGroup.Id AND Active__c = TRUE ORDER BY Assignment_Id__c];
            if (members.isEmpty()) {
                return null; 
            }
            Decimal lastAssignedId = assignGroup.Last_Allocated_RRID__c;
            Assignment_Group_Member__c nextAssignee;
            if (lastAssignedId == null) {  
                nextAssignee = members[0];
            } else {
                Integer nextIndex = 0;
                for (Integer i = 0; i < members.size(); i++) {
                    if (members[i].Assignment_Id__c == lastAssignedId) {
                        nextIndex = i + 1;
                        break;
                    }
                }
                if (nextIndex >= members.size()) {
                    nextIndex = 0;
                }
                nextAssignee = members[nextIndex];
            }
            assignGroup.Last_Allocated_RRID__c = nextAssignee.Assignment_Id__c;
            update assignGroup;
            List<Case> getCaseRecord = [Select Id, OwnerId From Case Where Id =: caseId Limit 1];
            System.debug('nextAssignee.Group_Member__c==>'+nextAssignee.Group_Member__c);
            if(!getCaseRecord.isEmpty()) {
                getCaseRecord[0].OwnerId = nextAssignee.Group_Member__c;
                getCaseRecord[0].Service_team__c = 'Logistics';
                update getCaseRecord;
                System.debug('getCaseRecord==>'+getCaseRecord);
            }
            return  nextAssignee.Group_Member__c;
        } catch (Exception e) {
            System.debug('ERROR in CaseAssignmentContoller.assignToResearchAndDevelopment(): ' + e.getMessage() + ' at line ' + e.getLineNumber());
            return null;
        }
    }	
}