public class VisitDateTimeMailQueueable implements Queueable{
    public void execute(QueueableContext contx){
        List<Messaging.SingleEmailMessage> emailsToSend=new List<Messaging.SingleEmailMessage>();
        List<Visit__c> visits=[SELECT Id,Name,Visit_Date_Time__c,Visit_Status__c,Night_Stay__c,OwnerId,Owner.Name FROM Visit__c WHERE Visit_Date_Time__c =YESTERDAY AND  Visit_Status__c !='Completed' AND  Visit_Status__c !='Cancelled' AND Night_Stay__c =false AND Escalated_To_Manager__c=false LIMIT 150  ];
        if(visits!=null){
          List<User> allUsers=[SELECT Id,ManagerId,Name,Manager.Name,Manager.Email from User ];
          
           Map<Id,User> managers=new Map<Id,User>(allUsers);  
          
            if(managers!=null){
                    EmailTemplate tmpl = [
                    SELECT Id, HtmlValue
                    FROM EmailTemplate 
                    WHERE DeveloperName = 'Sending_Email_On_VisitDateTime_To_Owner' 
                    LIMIT 1
                    ];
                 String body = tmpl.HtmlValue;
                 OrgWideEmailAddress[] oweaList = [
                        SELECT Id 
                        FROM OrgWideEmailAddress  
                        ORDER BY CreatedDate DESC 
                        LIMIT 1
                    ];
                CustomNotificationType cnType = [
                SELECT Id 
                FROM CustomNotificationType 
                WHERE DeveloperName = 'Visit_notification_for_manager'
                LIMIT 1
            ];
                List<Visit__c> visitsToUpd=new List<Visit__c>();
                
                for(Visit__c visit:visits){                   
                    if(visit.OwnerId!=null && managers.get(visit.OwnerId).Manager.Email!=null ){
                        
                       Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                       String vistUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' +visit.Id;
                       body=body.replace('{!URLFOR($Action.Visit__c.View, Visit__c.Id)}',vistUrl);
                       body=body.replace('{!Owner.Manager}',managers.get(visit.OwnerId).Manager.Name);
                       body=body.replace('{!Visit__c.Owner.Name}',visit.Owner.Name);
                       body=body.replace('{!Visit__c.Name}',visit.Name);
                       body=body.replace('{!Visit__c.Visit_Date_Time__c}',String.valueOf(visit.Visit_Date_Time__c));
                      // body=body.replace('{!Visit__c.Visit_Status__c}',visit.Visit_Status__c);
                       body=body.replace('{!Visit__c.Owner.Name}',visit.Owner.Name);
                        
                       System.debug('manager Email===============>'+managers.get(visit.OwnerId).Manager.Email);
                       mail.setToAddresses(new String[]{managers.get(visit.OwnerId).Manager.Email});
                       mail.setOrgWideEmailAddressId(oweaList[0].Id);
                       mail.setHtmlBody(body);
                       mail.setSaveAsActivity(true);
                       mail.setWhatId(visit.Id);
                       
                        emailsToSend.add(mail);
                        
                        //notification
                        Messaging.CustomNotification customNtfc = new Messaging.CustomNotification();
                        customNtfc.setBody('Visit was due on VisitDate');
                        customNtfc.setTitle('Task not completed - '+visit.Name);
                        customNtfc.setNotificationTypeId(cnType.Id);
                        customNtfc.setSenderId(UserInfo.getUserId());
                        customNtfc.setTargetId(visit.Id);
                        customntfc.send(new Set<String>{ managers.get(visit.OwnerId).ManagerId});
    
                       System.debug('Notification sent successfully');
                    }
                    visit.Escalated_To_Manager__c=true;
                    visitsToUpd.add(visit);
                }
                if(!emailsToSend.isEmpty()){
                    Messaging.sendEmail(emailsToSend);
                    System.debug('Email sent successfully');
                 }
                else{
                     System.debug('No email sent');
                 }
                if(visitsToUpd!=null){
                    update visitsToUpd;
                }
                
            }
            try{
                System.enqueueJob(new VisitDateTimeMailQueueable());
            }
            catch(Exception e){
                System.debug('Error occured while recalling queueable');
            }
        }
        
        
        
        

        
        
    }
}