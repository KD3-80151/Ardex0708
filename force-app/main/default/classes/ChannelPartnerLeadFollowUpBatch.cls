global class ChannelPartnerLeadFollowUpBatch 
implements Database.Batchable<SObject>, Schedulable {
    
    global Database.QueryLocator start(Database.BatchableContext bc) {
        
        Date threeMonthsAgo = System.today().addMonths(-3);
        
        return Database.getQueryLocator([
            SELECT Id,
                   Name,
                   OwnerId,
                   Customer_Type__c,
                   Not_Interested_Reason__c,
                   Not_Interested_Follow_up_Date__c,
                   IsConverted
            FROM Lead
            WHERE Customer_Type__c = 'Channel Partner'
            AND Not_Interested_Reason__c = 'Follow Up'
            AND Not_Interested_Follow_up_Date__c <= :threeMonthsAgo
            AND IsConverted = false
        ]);
    }
    
    global void execute(
        Database.BatchableContext bc,
        List<Lead> scope
    ) {
        
        Set<Id> ownerIds = new Set<Id>();
        
        for(Lead ld : scope) {
            
            if(ld.OwnerId != null) {
                ownerIds.add(ld.OwnerId);
            }
        }
        
        Map<Id, User> userMap = new Map<Id, User>([
            SELECT Id,
                   Name,
                   Email,
                   ManagerId,
                   Manager.Name,
                   Manager.Email,
                   Profile.Name
            FROM User
            WHERE Id IN :ownerIds
        ]);
        
        List<Messaging.SingleEmailMessage> emailList =
            new List<Messaging.SingleEmailMessage>();
        
        // EMAIL TEMPLATE
        EmailTemplate template = [
            SELECT Id
            FROM EmailTemplate
            WHERE DeveloperName =
            'Lead_Pending_in_Follow_Up_Stage_for_More_Than_3_Months'
            LIMIT 1
        ];
        
        // ORG WIDE EMAIL
        OrgWideEmailAddress orgWideEmail = [
            SELECT Id, Address
            FROM OrgWideEmailAddress
            LIMIT 1
        ];
        
        // CUSTOM NOTIFICATION TYPE
        List<CustomNotificationType> notificationTypes = [
            SELECT Id
            FROM CustomNotificationType
            WHERE DeveloperName = 'General_Notification'
            LIMIT 1
        ];
        
        if(notificationTypes.isEmpty()) {
            
            System.debug(
                'Custom Notification Type Not Found'
            );
            
            return;
        }
        
        Id notificationTypeId = notificationTypes[0].Id;
        
        for(Lead ld : scope) {
            
            User ownerUser = userMap.get(ld.OwnerId);
            
            if(ownerUser == null) {
                continue;
            }
            
            // ONLY SOLUTION CONSULTANT
            if(ownerUser.Profile.Name == 'Solution Consultant') {
                
                Set<String> notificationUsers =
                    new Set<String>();
                
                // OWNER EMAIL
                if(ownerUser.Email != null) {
                    
                    Messaging.SingleEmailMessage ownerMail =
                        new Messaging.SingleEmailMessage();
                    
                    ownerMail.setTargetObjectId(
                        ld.Id
                    );
                    ownerMail.setTreatTargetObjectAsRecipient(
    false
);
                    ownerMail.setToAddresses(
                        new List<String>{
                            ownerUser.Email
                        }
                    );
                    
                    ownerMail.setTemplateId(
                        template.Id
                    );
                    
                    ownerMail.setSaveAsActivity(false);
                    
                    ownerMail.setOrgWideEmailAddressId(
                        orgWideEmail.Id
                    );
                    
                    emailList.add(ownerMail);
                }
                
                notificationUsers.add(ownerUser.Id);
                
                // MANAGER EMAIL
                if(
                    ownerUser.ManagerId != null &&
                    ownerUser.Manager.Email != null
                ) {
                    
                    Messaging.SingleEmailMessage managerMail =
                        new Messaging.SingleEmailMessage();
                    
                    managerMail.setTargetObjectId(
                        ld.Id
                    );
                    managerMail.setTreatTargetObjectAsRecipient(false);
                    managerMail.setToAddresses(
                        new List<String>{
                            ownerUser.Manager.Email
                        }
                    );
                    
                    managerMail.setTemplateId(
                        template.Id
                    );
                    
                    managerMail.setSaveAsActivity(false);
                    
                    managerMail.setOrgWideEmailAddressId(
                        orgWideEmail.Id
                    );
                    
                    emailList.add(managerMail);
                    
                    notificationUsers.add(
                        ownerUser.ManagerId
                    );
                }
                
                if(!notificationUsers.isEmpty()) {
                    
                    try {
                        
                        Messaging.CustomNotification notification =
                            new Messaging.CustomNotification();
                        
                        notification.setTitle(
                            'Lead Pending Follow Up'
                        );
                        
                        notification.setBody(
                            'Lead "' + ld.Name +
                            '" is still in Follow Up stage after 3 months.'
                        );
                        
                        notification.setNotificationTypeId(
                            notificationTypeId
                        );
                        
                        notification.setTargetId(
                            ld.Id
                        );
                        
                        notification.send(notificationUsers);
                        
                    } catch(Exception e) {
                        
                        System.debug(
                            'NOTIFICATION ERROR --> ' +
                            e.getMessage()
                        );
                    }
                }
            }
        }
        
        if(!emailList.isEmpty()) {
            
            Messaging.SendEmailResult[] results =
                Messaging.sendEmail(emailList);
            
            System.debug(
                'Email Results --> ' + results
            );
        }
    }
    
    global void finish(
        Database.BatchableContext bc
    ) {
        
        System.debug(
            'ChannelPartnerLeadFollowUpBatch Completed'
        );
    }
    
    global void execute(
        SchedulableContext sc
    ) {
        
        Database.executeBatch(
            new ChannelPartnerLeadFollowUpBatch(),
            200
        );
    }
}