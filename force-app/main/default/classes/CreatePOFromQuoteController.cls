public with sharing class CreatePOFromQuoteController {
    public class dataWrap {
        @AuraEnabled public List<QuoteLineItem> estimateLineItems {get; set;}
        @AuraEnabled public Quote rec {get; set;}
        @AuraEnabled public List<String> PONamesList{get;set;}
        @AuraEnabled public List<Document__c> documentsList{get;set;}
        @AuraEnabled public List<Purchase_Order__c> pendingPos{get;set;}
        
    }
    @AuraEnabled
    public static dataWrap getEstimateLineItems(String quoteId){
        try {
            dataWrap wrap = new dataWrap();
            List<String> PONamesList=new List<String>();
            System.debug('quoteId================>'+quoteId);
            if(quoteId==null){
                return null;
            }
            List<QuoteLineItem> estimateLineItems=[SELECT Id,QuoteId,LineNumber,Quantity,ListPrice,UnitPrice,Remaining_Quantity__c,Consumed_Quantity__c,Discount,TotalPrice,Product2Id,Product2.ProductCode,Product2.Name FROM QuoteLineItem WHERE QuoteId=:quoteId];
            System.debug('Estimate Line Items ===> '+estimateLineItems);
            if(!estimateLineItems.isEmpty()){
                wrap.estimateLineItems = estimateLineItems;
            }
            List<Quote> recList = [SELECT Id, ExpirationDate,Partnership_document__c,GST_Certificate__c,AccountId FROM Quote WHERE Id =:quoteId LIMIT 1];
            if(!recList.isEmpty()){
                wrap.rec = recList[0];
                List<Purchase_Order__c> pos = [SELECT Id,Name FROM Purchase_Order__c WHERE QuoteId__c =:quoteId AND Verification_Status__c = 'Pending'];
                wrap.pendingPos = pos;

                List<Document__c> docList = new List<Document__c>();
                List<Document__c> docList1 = [SELECT Id,Name, Document_Id__c FROM Document__c WHERE  Account__c =:recList[0].AccountId AND Name = 'GST' LIMIT 1];
                List<Document__c> docList2 = [SELECT Id,Name, Document_Id__c FROM Document__c WHERE  Account__c =:recList[0].AccountId AND Name = 'Partnership Deed' LIMIT 1];
                if(!docList1.isEmpty()){
                    docList.addAll(docList1);
                }
                if(!docList2.isEmpty()){
                    docList.addAll(docList2);
                }
                if(!docList.isEmpty() && docList.size()==2){ 
                    wrap.documentsList = docList;                   
                }else{
                    wrap.documentsList = null;
                }
                List<Purchase_Order__c> POList=[SELECT Id,Name FROM Purchase_Order__c WHERE QuoteId__c =:quoteId];
                if(!POList.isEmpty()){
                    for(Purchase_Order__c po:POList){
                        PONamesList.add(po.Name);
                    }
                }
                wrap.PONamesList=PONamesList;
            }
            
            return wrap;
        } catch (Exception e) {
            System.debug('Error occured ---->Line number'+e.getLineNumber()+'message------------->'+e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }
    public class EstimateLineItemsWrapper{
        @AuraEnabled public String Product2Id{get;set;}
        @AuraEnabled public String Id{get;set;}
        @AuraEnabled public Decimal Quantity{get;set;}
        @AuraEnabled public Decimal TotalPrice{get;set;}
        @AuraEnabled public String itemPOQty{get;set;}
    }
    @AuraEnabled
    public static void createPO(String quoteId, String PODate,String PONumber,List<EstimateLineItemsWrapper> estimateLineItems){
        try {
            System.debug('quoteId================>'+quoteId);
            System.debug('PODate================>'+PODate);
            System.debug('PONumber================>'+PONumber);
            System.debug('estimateLineItems================>'+estimateLineItems);
            if(String.isNotBlank(quoteId) && String.isNotBlank(PODate) && String.isNotBlank(PONumber) && estimateLineItems!=null && !estimateLineItems.isEmpty()){
                Purchase_Order__c po=new Purchase_Order__c();
                po.QuoteId__c=quoteId;
                po.Date__c =Date.valueOf(PODate);
                po.Name=PONumber;
                insert po;
                System.debug('po created---->'+po);
                List<Purchase_Order__c> poList = [SELECT Id FROM Purchase_Order__c WHERE QuoteId__c =:quoteId];
                System.debug('poList ---->'+poList);
                if(poList.size()==1){
                    sendDocsVerificationMailToLogistic(quoteId,po);
                }
                List<Purchase_Order_Line_Item__c> POItemsToInsert=new List<Purchase_Order_Line_Item__c>();
                for(EstimateLineItemsWrapper eli:estimateLineItems){
                    Decimal qty=eli.itemPOQty!=null?Decimal.valueOf(eli.itemPOQty):0;
                    System.debug('eli.itemPOQty================>'+qty);
                    Purchase_Order_Line_Item__c  poItem=new Purchase_Order_Line_Item__c();
                    poItem.Purchase_Order__c=po.Id;
                    poItem.ProductId__c=eli.Product2Id;
                    poItem.PO_Quantity__c=qty;
                    poItem.Price__c=(eli.TotalPrice/eli.Quantity)*(qty);
                    POItemsToInsert.add(poItem);
                }
                if(!POItemsToInsert.isEmpty()){
                    insert POItemsToInsert;
                }
                
            }
        } catch (Exception e) {
            System.debug('Error occured while craeting the PO---->Line number'+e.getLineNumber()+'message------------->'+e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }
    @AuraEnabled
    public static void updateQuote(String quoteId){
        try {
            System.debug('Quote Id========>'+quoteId);
            if(String.isNotBlank(quoteId)){
                Quote quote =new Quote();
                quote.Id = quoteId;
                quote.GST_Certificate__c = true;
                quote.Partnership_document__c = true;
                update quote;
            }
        } catch (Exception e) {
            System.debug('Error occured while upadting quote GST_Certificate__c,Partnership_document__c---->Line number'+e.getLineNumber()+'message------------->'+e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }
    public static void sendDocsVerificationMailToLogistic(String quoteId,Purchase_Order__c po){
        try{
            System.debug('quoteId---->'+quoteId);
            if(String.isNotBlank(quoteId)){
                List<Quote> quotes = [SELECT Id,Account.Name,QuoteNumber,Owner.Name,OwnerId  FROM Quote WHERE Id =:quoteId LIMIT 1];
                System.debug('quotes---->'+quotes);
                if(!quotes.isEmpty()){
                    String logisticId = sampleHandler.getLogisticUser();
                    if(String.isNotBlank(logisticId)){
                        List<User> users = [SELECT Id,Name,Email FROM User WHERE Id=:logisticId LIMIT 1];
                        if(!users.isEmpty()){
                            //Mail
                            EmailTemplate tmpl=[SELECT Id,Htmlvalue FROM EmailTemplate WHERE DeveloperName='Logistic_Documents_Verification' LIMIT 1];
                            OrgWideEmailAddress[] oweaList=[SELECT Id FROM OrgWideEmailAddress ORDER BY CreatedDate DESC LIMIT 1];
                            
                            String body=tmpl.HtmlValue;
                            body=body.replace('{!User.Name}',users[0].Name);
                            body=body.replace('{!Quote.Name}',quotes[0].QuoteNumber);
                            body=body.replace('{!Quote.Owner}',quotes[0].Owner.Name);
                            body=body.replace('{!Quote.AccountId}',quotes[0].Account.Name);
                            body = body.replace('{!Quote.verificatonStatus}', 'Pending');
                            
                            String quoteUrl=System.URL.getOrgDomainUrl().toExternalForm()+'/'+quotes[0].Id;
                            body=body.replace('{!URLFOR($Action.Opportunity.View, relatedTo.Id)}',quoteUrl);
                            
                            Messaging.SingleEmailMessage mail=new Messaging.SingleEmailMessage();
                            System.debug('users[0].Email---->'+users[0].Email);
                            mail.setToAddresses(new String[]{users[0].Email});
                            mail.setOrgWideEmailAddressId(oweaList[0].Id);
                            mail.setSubject('Verication Needed For: '+quotes[0].QuoteNumber +' documents');
                            mail.setSaveAsActivity(true);
                            mail.setHtmlBody(body);
                            mail.setWhatId(quotes[0].Id);
                            
                            Messaging.sendEmail(new Messaging.SingleEmailMessage[]{mail});
                            System.debug('Email Sent successfully to the Logistic user');

                            //Notification
                            CustomNotificationType notificationType = [SELECT Id, DeveloperName FROM CustomNotificationType  WHERE DeveloperName='Logistic_Documents_Verification' LIMIT 1];                            
                            Messaging.CustomNotification notification = new Messaging.CustomNotification();
                            notification.setTitle('Verification needed');
                            notification.setBody('Please Verify the GST and Partnership Deed Documents');
                            notification.setNotificationTypeId(notificationType.Id);
                            notification.setTargetId(quotes[0].Id);

                            notification.send(new Set<String>{users[0].Id});
                            System.debug('Notification Sent successfully to the Logistic user');

                            Quote q = new Quote();
                            q.Id = quotes[0].Id;
                            q.Verification_Status__c = 'Pending';
                            q.Logistic_User__c = users[0]!=null?users[0].Id:null;
                            update q;
                            Purchase_Order__c puo = new Purchase_Order__c();
                            puo.Id = po.Id;
                            puo.Verification_Status__c = 'Pending';
                            update puo;
                        }
                    }
                }
            }
        }catch(Exception e){
            System.debug('Error occured while sending mail to logistic---->Line number'+e.getLineNumber()+'message------------->'+e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }
}