global with sharing class SendingMailOnDispatchEnddateBatch implements Database.Batchable<sObject>{
   global Database.QueryLocator start(Database.BatchableContext bc){
    return Database.getQueryLocator([SELECT Id,Name,Owner.Name,Owner.Email,OwnerId,CTS_Assigned__c,CTS_Assignee__r.Name,CTS_Assignee__r.Email,Sample_Dispatch_Date__c FROM Sample_Demo__c WHERE Sample_Dispatch_Date__c =TODAY]);
   }
   global void execute(Database.BatchableContext bc,List<Sample_Demo__c> samplesList){
       System.debug('Started email sending');
        if(samplesList.size()>0){
            List<Messaging.SingleEmailMessage> emailsToSend=new List<Messaging.SingleEmailMessage>();
         EmailTemplate tmpl=[SELECT Id,HtmlValue FROM EmailTemplate WHERE DeveloperName='DispatchDateExpiryOnSample' LIMIT 1] ;
         String body=tmpl.HtmlValue;
         OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];

         for(Sample_Demo__c sample:samplesList){

            //To Owner
             if(sample.Owner.Email!=null){
                String ownerBody=body;
             Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
             String sampleUrl = System.URL.getOrgDomainUrl().toExternalForm() + '/' +sample.Id;
             ownerBody=ownerBody.replace('{!URLFOR($Action.Sample__c.View, Sample__c.Id)}',sampleUrl);
             ownerBody=ownerBody.replace('{!Recipient.Name}',sample.Owner.Name);
             ownerBody=ownerBody.replace('{!Sample__c.Name}',sample.Name);
             ownerBody=ownerBody.replace('{!Sample__c.Sample_Dispatch_Date__c}',sample.Sample_Dispatch_Date__c.format());
             ownerBody=ownerBody.replace('{!Sample__c.Owner.Name}',sample.Owner.Name);  
             
             System.debug('Owner Email'+sample.Owner.Email);
             mail.setToAddresses(new String[]{sample.Owner.Email});
             mail.setOrgWideEmailAddressId(oweaList[0].Id);
             mail.setHtmlBody(ownerBody);
             mail.setSaveAsActivity(true);
             mail.setWhatId(sample.Id);


             emailsToSend.add(mail);

             }
             //To CTS 
             if(sample.CTS_Assignee__r.Email!=null){
                String cTSBody=body;
                String sampleUr = System.URL.getOrgDomainUrl().toExternalForm() + '/' +sample.Id;
                Messaging.SingleEmailMessage mail2=new Messaging.SingleEmailMessage();
                cTSBody=cTSBody.replace('{!URLFOR($Action.Sample__c.View, Sample__c.Id)}',sampleUr);
                cTSBody=cTSBody.replace('{!Recipient.Name}',sample.CTS_Assignee__r.Name);
                cTSBody=cTSBody.replace('{!Sample__c.Name}',sample.Name);
                cTSBody=cTSBody.replace('{!Sample__c.Sample_Dispatch_Date__c}',sample.Sample_Dispatch_Date__c.format());
                cTSBody=cTSBody.replace('{!Sample__c.Owner.Name}',sample.Owner.Name);  


                System.debug('CTS Email'+sample.CTS_Assignee__r.Email);

                mail2.setToAddresses(new String[]{sample.CTS_Assignee__r.Email});
                mail2.setOrgWideEmailAddressId(oweaList[0].Id);
                mail2.setHtmlBody(cTSBody);
                mail2.setSaveAsActivity(true);
                mail2.setWhatId(sample.Id);

                emailsToSend.add(mail2);
             }
        }
         if(!emailsToSend.isEmpty()){
            Messaging.sendEmail(emailsToSend);
            System.debug('Email sent successfully');
         }
         else{
             System.debug('No email sent');
         }
        }
    }
    global void finish(Database.BatchableContext bc){
        System.debug('Batch completed');
    }
}