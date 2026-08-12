public class VisitPendingMailToOwnerQueueable implements Queueable{
    public void execute(QueueableContext contx){
        List<Messaging.SingleEmailMessage> emailsToSend=new List<Messaging.SingleEmailMessage>();
        List<Visit__c> visits=[SELECT Id,Name,Visit_Date_Time__c,Visit_Status__c,Night_Stay__c,Visit_Accepted_Escalation__c,OwnerId,Owner.Name FROM Visit__c WHERE Visit_Status__c ='Requested' AND Visit_Accepted_Time__c=null AND CreatedDate <= :System.now().addHours(-24) AND Visit_Accepted_Escalation__c=false LIMIT 150  ];
        if(visits!=null){
          List<User> allUsers=[SELECT Id,ManagerId,Name,Manager.Name,Manager.Email from User ];
          
           Map<Id,User> managers=new Map<Id,User>(allUsers);  
          
            if(managers!=null){
                    EmailTemplate tmpl = [
                    SELECT Id, HtmlValue
                    FROM EmailTemplate 
                    WHERE DeveloperName = 'Visit_Requested_Date_Time_greate_than24hrs' 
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
                WHERE DeveloperName = 'Field_Visit_Request_Notification'
                LIMIT 1
            ];
                List<Visit__c> visitsToUpd=new List<Visit__c>();
                
                for(Visit__c visit:visits){                   
                    if(visit.OwnerId!=null && managers.get(visit.OwnerId).Manager.Email!=null ){
                        
                       Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                       String vistUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' +visit.Id;
                       body=body.replace('{!URLFOR($Action.Account.View, relatedTo.Id)}',vistUrl);
                       body=body.replace('{!Manager.Name}',managers.get(visit.OwnerId).Manager.Name);
                       body=body.replace('{!Owner Name}',visit.Owner.Name);
                       body=body.replace('{!Visit.Name}',visit.Name);
                       body=body.replace('{!Visit Date_Time}',String.valueOf(visit.Visit_Date_Time__c));
                      
                        
                       System.debug('manager Email===============>'+managers.get(visit.OwnerId).Manager.Email);
                       mail.setToAddresses(new String[]{managers.get(visit.OwnerId).Manager.Email});
                       mail.setOrgWideEmailAddressId(oweaList[0].Id);
                       mail.setHtmlBody(body);
                       mail.setSaveAsActivity(true);
                       mail.setWhatId(visit.Id);
                       
                        emailsToSend.add(mail);
                        
                        //notification
                        Messaging.CustomNotification customNtfc = new Messaging.CustomNotification();
                        customNtfc.setBody('Escalation: Visit Not Responded Within 24 Hours');
                        customNtfc.setTitle('Visit Not Accepted - '+visit.Name);
                        customNtfc.setNotificationTypeId(cnType.Id);
                        customNtfc.setSenderId(UserInfo.getUserId());
                        customNtfc.setTargetId(visit.Id);
                        customntfc.send(new Set<String>{ managers.get(visit.OwnerId).ManagerId});
    
                       System.debug('Notification sent successfully');
                    }
                    visit.Visit_Accepted_Escalation__c=true;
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
                System.enqueueJob(new VisitPendingMailToOwnerQueueable());
            }
            catch(Exception e){
                System.debug('Error occured while recalling queueable');
            }
        }
    }
}