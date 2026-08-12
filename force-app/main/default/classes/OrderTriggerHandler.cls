public class OrderTriggerHandler {

    // public static void afterInsert(List<Order> newOrders) {
    //     Set<Id> quoteIds = new Set<Id>();
    //     Map<Id, Id> orderIdToQuoteIdMap = new Map<Id, Id>();

    //     for (Order ord : newOrders) {
    //         if (ord.QuoteId != null) {
    //             quoteIds.add(ord.QuoteId);
    //             orderIdToQuoteIdMap.put(ord.Id, ord.QuoteId);
    //         }
    //     }

    //     if (quoteIds.isEmpty()) {
    //         return;
    //     }

    //     List<QuoteLineItem> qlis = [
    //         SELECT Id, QuoteId, Product2Id, Quantity, UnitPrice, PricebookEntryId
    //         FROM QuoteLineItem
    //         WHERE QuoteId IN :quoteIds
    //     ];

    //     List<OrderItem> orderItemsToInsert = new List<OrderItem>();

    //     Map<Id, Id> quoteToOrderIdMap = new Map<Id, Id>();
    //     for (Id ordId : orderIdToQuoteIdMap.keySet()) {
    //         quoteToOrderIdMap.put(orderIdToQuoteIdMap.get(ordId), ordId);
    //     }

    //     for (QuoteLineItem qli : qlis) {
    //         Id relatedOrderId = quoteToOrderIdMap.get(qli.QuoteId);
    //         if (relatedOrderId != null) {
    //             orderItemsToInsert.add(new OrderItem(
    //                 OrderId = relatedOrderId,
    //                 PricebookEntryId = qli.PricebookEntryId,
    //                 Quantity = qli.Quantity,
    //                 UnitPrice = qli.UnitPrice
    //             ));
    //         }
    //     }

    //     if (!orderItemsToInsert.isEmpty()) {
    //         insert orderItemsToInsert;
    //     }
        
    //     List<Order> orderToUpdate = new List<Order>();
    //     for(Order ord:newOrders){
    //         orderToUpdate.add(new Order(
    //          Id=ord.Id,
    //          Status='Activated'   
    //         ));
    //     }
    //     if(!orderToUpdate.isEmpty()){
    //         update orderToUpdate;
    //     }
        
    // }

    public static void oneDraftOrderValidation(List<Order> newRecords) {
        // Validating that only one order should be on draft stage at a time for an account
        if(!newRecords.isEmpty()) {
            Set<Id> accIds = new Set<Id>();
            for(Order ord : newRecords) {
                if(ord.AccountId != null && ord.Status == 'Draft') {
                    accIds.add(ord.AccountId);
                }
            }
            if(!accIds.isEmpty()) {
                List<Order> draftOrders = [SELECT Id, AccountId, Status FROM Order WHERE AccountId IN :accIds AND Status = 'Draft'];
                Map<String, List<Order>> accIdXDraftOrders = new Map<String, List<Order>>();
                for(Order ord : draftOrders) {
                    if(!accIdXDraftOrders.containsKey(ord.AccountId)) {
                        accIdXDraftOrders.put(ord.AccountId, new List<Order>());
                    }
                    accIdXDraftOrders.get(ord.AccountId).add(ord);
                }
                for(Order ord : newRecords) {
                    if(ord.AccountId != null && ord.Status == 'Draft') {
                        if(accIdXDraftOrders.containsKey(ord.AccountId) && !accIdXDraftOrders.get(ord.AccountId).isEmpty()) {
                            ord.addError('This account already has a Draft order. Only one Draft order is allowed per Account.');
                        }
                    }
                }
            }
        }
    }

    public static void handleAfterInsert(List<Order> newOrders){

        Set<Id> accountIds = new Set<Id>();
    
        for(Order ord : newOrders){
            if(ord.AccountId != null){
                accountIds.add(ord.AccountId);
            }
        }
    
        if(accountIds.isEmpty()){
            return;
        }
    
        Map<Id, Account> accountMap = new Map<Id, Account>(
            [
                SELECT Id, Name, SAP_Customer_Code__c
                FROM Account
                WHERE Id IN :accountIds
            ]
        );
    
        List<Order_Submission_Event__e> eventsToPublish = new List<Order_Submission_Event__e>();
        List<Messaging.SingleEmailMessage> emailList = new List<Messaging.SingleEmailMessage>();
    
        for(Order ord : newOrders){
            Account acc = accountMap.get(ord.AccountId);
    
            if(acc != null){
    
                // IF SAP Customer Code Exists -> Publish Platform Event
                if(String.isNotBlank(acc.SAP_Customer_Code__c)){
                    Order_Submission_Event__e eventObj = new Order_Submission_Event__e(
                        Order_Id__c = ord.Id
                    );
                    eventsToPublish.add(eventObj);
                }
    
                // IF SAP Customer Code Missing -> Send Email
                else{
                    Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                    mail.setToAddresses(
                        new List<String>{'isha.raj@utilitarianlabs.com'}
                    );
                    mail.setSubject('SAP Customer Code Missing on Account');
                    mail.setPlainTextBody(
                        'SAP Customer Code is missing for the below Account.\n\n' +
                        'Account Name : ' + acc.Name + '\n' +
                        'Account Id : ' + acc.Id + '\n' +
                        'Order Id : ' + ord.Id
                    );
                    emailList.add(mail);
                }
            }
        }
    
        // Publish Events
        if(!eventsToPublish.isEmpty()){
            List<Database.SaveResult> results = EventBus.publish(eventsToPublish);
    
            for(Database.SaveResult sr : results){
                if(!sr.isSuccess()){
                    System.debug('Platform Event Publish Failed : ' + sr);
                }else {
                    System.debug('Platform Event Published Successfully');
                }
            }
        }
    
        // Send Emails
        if(!emailList.isEmpty()){
            Messaging.sendEmail(emailList);
        }
    }
    
    public static void sendEmailToLogisticUser(Map<Id,Order> newOrders){
         Map<Id, Contact> latestContactByAccountId = new Map<Id, Contact>();
        if(newOrders!=null){
            Set<Id> accIdSet = new Set<Id>();
            for(Order order : newOrders.values()){
                if(order.AccountId!=null){
                    accIdSet.add(order.AccountId);
                }
            }
            if(accIdSet!=null){
                Map<Id,Account> accMap= new Map<Id, Account>([SELECT Id,SAP_Customer_Code__c,GST_Number__c,Pan_Number__c,Name,Type,RecordTypeId,RecordType.DeveloperName,Email__c,Account_Sub_Category__c,Proposed_division_code__c,
								Business_Unit__c,Division_Code__c,Engagement_Status__c,Partnership_Deed_Upload__c,Product_Categories__c,Project__c,Project__r.Name,
								BillingStreet,BillingCity,BillingState,BillingCountry,BillingPostalCode,ShippingStreet,ShippingCity,ShippingState,ShippingCountry,ShippingPostalCode 
								FROM Account WHERE Id IN : accIdSet AND SAP_Customer_Code__c=null]);
                    List<Order> ordersList = [SELECT Id,AccountId,Account.Name,OpportunityId,Opportunity.Account_Shipping_Address__c,Opportunity.Account_Shipping_Address__r.GST_Number__c,
											  Opportunity.Account_Shipping_Address__r.PAN_Number__c,Opportunity.Account_Shipping_Address__r.Aadhar_Number__c,Opportunity.Account_Shipping_Address__r.SAP_Customer_Code__c,
 											  Opportunity.Account_Shipping_Address__r.Account__c,Opportunity.Account_Shipping_Address__r.Account__r.Name,Opportunity.Account_Shipping_Address__r.Name,Opportunity.Account_Shipping_Address__r.Customer_First_Name__c,
											  Opportunity.Account_Shipping_Address__r.Customer_Last_Name__c,Opportunity.Account_Shipping_Address__r.Customer_Phone__c,Opportunity.Account_Shipping_Address__r.Shipping_Address__c 
											  FROM Order WHERE Id IN :newOrders.keySet()];
                        if(accMap!=null){
                            for (Contact c : [SELECT Id, AccountId,Email ,LastName,FirstName,Phone, CreatedDate FROM Contact WHERE AccountId IN :accMap.keySet() ORDER BY AccountId, CreatedDate DESC
                            ]) {
                                if (!latestContactByAccountId.containsKey(c.AccountId)) {
                                    latestContactByAccountId.put(c.AccountId, c);
                                }
                            }
                        }
                    Set<Id> accIds = new Set<Id>();
                    List<EmailTemplate> template = [SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName  = 'SAP_Customer_Code_Creation_Required' LIMIT 1];
                    List<EmailTemplate> template2 = [SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName  = 'SAP_Customer_Code_Pending_for_Shipping_Address' LIMIT 1];
                    OrgWideEmailAddress[] oweaList = [SELECT Id FROM OrgWideEmailAddress  ORDER BY CreatedDate DESC LIMIT 1];
                    String instanceUrl = URL.getOrgDomainUrl().toExternalForm();
                    List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
                    List<User> usersList = [SELECT Id,Name,Email FROM User WHERE Name like '%LINGARAJU%' ];
                    Set<Id> shippAddrsIds = new Set<Id>();
                    if(ordersList!=null && template!=null && usersList!=null && usersList[0].Email!=null){
                        for(Order ord : ordersList){
                            if(ord.AccountId!=null && accMap.containsKey(ord.AccountId) && !accIds.contains(ord.AccountId)){
                                String htmlBody = template[0].HtmlValue
                                    .replace('{!Recipient.Name}', 'LINGARAJU SRINIVASAIAH')
                                    .replace('{!Account.First_Name__c}', latestContactByAccountId.containsKey(ord.AccountId) && latestContactByAccountId.get(ord.AccountId).FirstName != null ? latestContactByAccountId.get(ord.AccountId).FirstName : '')
                                .replace('{!Account.Last_Name__c}', latestContactByAccountId.containsKey(ord.AccountId) && latestContactByAccountId.get(ord.AccountId).LastName != null ? latestContactByAccountId.get(ord.AccountId).LastName : '')
                                .replace('{!Account.Phone}', latestContactByAccountId.containsKey(ord.AccountId) && latestContactByAccountId.get(ord.AccountId).Phone != null ? latestContactByAccountId.get(ord.AccountId).Phone : '')
                                .replace('{!Account.PersonEmail}', latestContactByAccountId.containsKey(ord.AccountId) && latestContactByAccountId.get(ord.AccountId).Email != null ? latestContactByAccountId.get(ord.AccountId).Email : '')
                                .replace('{!Account.Name}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Name != null ? accMap.get(ord.AccountId).Name : '')
                                .replace('{!Account.Type}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Type != null ? accMap.get(ord.AccountId).Type : '')
                                .replace('{!Account.GST_Number__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).GST_Number__c != null ? accMap.get(ord.AccountId).GST_Number__c : '')
                                .replace('{!Account.Pan_Number__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Pan_Number__c != null ? accMap.get(ord.AccountId).Pan_Number__c : '')
                                .replace('{!Account.Account_Sub_Category__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Account_Sub_Category__c != null ? accMap.get(ord.AccountId).Account_Sub_Category__c : '')
                                .replace('{!Account.Business_Unit__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Business_Unit__c != null ? accMap.get(ord.AccountId).Business_Unit__c : '')
                                .replace('{!Account.Division_Code__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Division_Code__c != null ? accMap.get(ord.AccountId).Division_Code__c : '')
                                .replace('{!Account.Proposed_division_code__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Proposed_division_code__c != null ? accMap.get(ord.AccountId).Proposed_division_code__c : '')
                                .replace('{!Account.Engagement_Status__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Engagement_Status__c != null ? accMap.get(ord.AccountId).Engagement_Status__c : '')
                                .replace('{!Account.Project__c}', accMap.containsKey(ord.AccountId) ? (accMap.get(ord.AccountId).Project__c != null ? accMap.get(ord.AccountId).Project__r.Name : '') : '')
                                .replace('{!Account.Product_Categories__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Product_Categories__c != null ? accMap.get(ord.AccountId).Product_Categories__c : '')
                                .replace('{!Account.Sales_Office__c}', 'Ernakulam Depot')
                                .replace('{!Account.Sales_Group__c}', 'VARUN VIJAYAN')
								.replace('{!Account.Partnership_Deed_Upload__c}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).Partnership_Deed_Upload__c != null ? String.valueOf(accMap.get(ord.AccountId).Partnership_Deed_Upload__c) : 'false')
                                .replace('{!Account.portalUser}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).RecordType != null ? String.valueOf(accMap.get(ord.AccountId).RecordType.DeveloperName == 'Channel_partner') : 'false')
                                .replace('{!Account.BillingStreet}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).BillingStreet != null ? accMap.get(ord.AccountId).BillingStreet : '')
                                .replace('{!Account.BillingCity}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).BillingCity != null ? accMap.get(ord.AccountId).BillingCity : '')
                                .replace('{!Account.BillingState}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).BillingState != null ? accMap.get(ord.AccountId).BillingState : '')
                                .replace('{!Account.BillingCountry}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).BillingCountry != null ? accMap.get(ord.AccountId).BillingCountry : '')
                                .replace('{!Account.BillingPostalCode}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).BillingPostalCode != null ? accMap.get(ord.AccountId).BillingPostalCode : '')
                                .replace('{!Account.Shipping_GST_Number__c}', ord.Opportunity.Account_Shipping_Address__c != null && ord.Opportunity.Account_Shipping_Address__r.GST_Number__c != null ? ord.Opportunity.Account_Shipping_Address__r.GST_Number__c : '')
                                .replace('{!Account.Shipping_PAN_Number__c}', ord.Opportunity.Account_Shipping_Address__c != null && ord.Opportunity.Account_Shipping_Address__r.PAN_Number__c != null ? ord.Opportunity.Account_Shipping_Address__r.PAN_Number__c : '')
                                .replace('{!Account.Aadhar_Number__c}', ord.Opportunity.Account_Shipping_Address__c != null && ord.Opportunity.Account_Shipping_Address__r.Aadhar_Number__c != null ? String.valueOf(ord.Opportunity.Account_Shipping_Address__r.Aadhar_Number__c) : '')
                                .replace('{!Account.ShippingStreet}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).ShippingStreet != null ? accMap.get(ord.AccountId).ShippingStreet : '')
                                .replace('{!Account.ShippingCity}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).ShippingCity != null ? accMap.get(ord.AccountId).ShippingCity : '')
                                .replace('{!Account.ShippingState}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).ShippingState != null ? accMap.get(ord.AccountId).ShippingState : '')
                                .replace('{!Account.ShippingCountry}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).ShippingCountry != null ? accMap.get(ord.AccountId).ShippingCountry : '')
                                .replace('{!Account.ShippingPostalCode}', accMap.containsKey(ord.AccountId) && accMap.get(ord.AccountId).ShippingPostalCode != null ? accMap.get(ord.AccountId).ShippingPostalCode : '')
                               	.replace('{!Account.Link}', instanceUrl + '/' + ord.AccountId);
                                
                                 String sub = template[0].Subject.replace('{!Account.Name}',ord.Account.Name);
                                Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
                                mail.setToAddresses(new String[] { usersList[0].Email });
                                mail.setHtmlBody(htmlBody);
                                mail.setSubject(sub);
                                mail.setOrgWideEmailAddressId(oweaList.isEmpty() ? null : oweaList[0].Id);
                                mail.setSaveAsActivity(true);
                                mail.setWhatId(ord.AccountId);
                                emails.add(mail);
                                
                                accIds.add(ord.AccountId);
                            }

                            if(ord.Opportunity.Account_Shipping_Address__c !=null && ord.Opportunity.Account_Shipping_Address__r.SAP_Customer_Code__c ==null && template2!=null && !shippAddrsIds.contains(ord.Opportunity.Account_Shipping_Address__c)){
                                String shippingAddress = '';

                                    if (ord.Opportunity.Account_Shipping_Address__r.Shipping_Address__c != null) {
                                        Address addr = ord.Opportunity.Account_Shipping_Address__r.Shipping_Address__c;
                                    
                                        shippingAddress =
                                            (addr.street == null ? '' : addr.street + ', ') +
                                            (addr.city == null ? '' : addr.city + ', ') +
                                            (addr.state == null ? '' : addr.state + ', ') +
                                            (addr.country == null ? '' : addr.country + ' ') +
                                            (addr.postalCode == null ? '' : addr.postalCode);
                                    }
                                String sub2 = template2[0].Subject.replace('{!AccountShippingAddress.Name}',ord.Opportunity.Account_Shipping_Address__r.Name !=null ? ord.Opportunity.Account_Shipping_Address__r.Name : '');
                                String htmlBody2 = template2[0].HtmlValue
                                    .replace('{!Recipient.Name}','LINGARAJU SRINIVASAIAH')
                                    .replace('{!Account.Name}',ord.Opportunity.Account_Shipping_Address__r.Account__c  !=null ? ord.Opportunity.Account_Shipping_Address__r.Account__r.Name : '')
                                    .replace('{!AccountShippingAddress.Name}',ord.Opportunity.Account_Shipping_Address__r.Name !=null ? ord.Opportunity.Account_Shipping_Address__r.Name : '')
                                    .replace('{!AccountShippingAddress.Customer_First_Name__c}',ord.Opportunity.Account_Shipping_Address__r.Customer_First_Name__c !=null ? ord.Opportunity.Account_Shipping_Address__r.Customer_First_Name__c : '')
                                    .replace('{!AccountShippingAddress.Customer_Last_Name__c}',ord.Opportunity.Account_Shipping_Address__r.Customer_Last_Name__c !=null ? ord.Opportunity.Account_Shipping_Address__r.Customer_Last_Name__c : '')
                                    .replace('{!AccountShippingAddress.Customer_Phone__c}',ord.Opportunity.Account_Shipping_Address__r.Customer_Phone__c !=null ? ord.Opportunity.Account_Shipping_Address__r.Customer_Phone__c : '')
                                    .replace('{!AccountShippingAddress.GST_Number__c}',ord.Opportunity.Account_Shipping_Address__r.GST_Number__c !=null ? ord.Opportunity.Account_Shipping_Address__r.GST_Number__c : '')
                                    .replace('{!AccountShippingAddress.PAN_Number__c}',ord.Opportunity.Account_Shipping_Address__r.PAN_Number__c !=null ? ord.Opportunity.Account_Shipping_Address__r.PAN_Number__c : '')
                                    .replace('{!AccountShippingAddress.Aadhar_Number__c}',ord.Opportunity.Account_Shipping_Address__r.Aadhar_Number__c !=null ? String.valueOf(ord.Opportunity.Account_Shipping_Address__r.Aadhar_Number__c) : '')
                                    .replace('{!AccountShippingAddress.Shipping_Address__c}',shippingAddress)
                                    .replace('{!AccountShippingAddress.Link}',instanceUrl + '/' + ord.Opportunity.Account_Shipping_Address__c);
                                
                                
                                Messaging.SingleEmailMessage mail2 = new Messaging.SingleEmailMessage();
                                mail2.setToAddresses(new String[] { usersList[0].Email });
                                mail2.setHtmlBody(htmlBody2);
                                mail2.setSubject(sub2);
                                mail2.setOrgWideEmailAddressId(oweaList.isEmpty() ? null : oweaList[0].Id);
                                mail2.setSaveAsActivity(true);
                                mail2.setWhatId(ord.Opportunity.Account_Shipping_Address__c);
                                emails.add(mail2);
                                
                                
                                shippAddrsIds.add(ord.Opportunity.Account_Shipping_Address__c);
                            }
                        }

						if (!emails.isEmpty()) {
                            Messaging.sendEmail(emails);
                        }
                    }
            }
        }
        
    }
    
    
    
    
    
    
    
    
    
    
    
}