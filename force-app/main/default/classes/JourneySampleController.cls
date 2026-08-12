public without sharing class JourneySampleController {
    
    public class DataWrapper {
        @AuraEnabled public List<PricebookEntry> priceBookEntries { get; set; }
        @AuraEnabled public Lead lead { get; set; }
        @AuraEnabled public Account account { get; set; }
        @AuraEnabled public Opportunity opportunity { get; set; }
        @AuraEnabled public List<Product2> pdts { get; set; }
        @AuraEnabled public String objectType { get; set; }
        @AuraEnabled public String divisionCode { get; set; }
        @AuraEnabled public List<Address__c> addresses { get; set; }
         @AuraEnabled public List<Associated_Account__c > associateAccountAddress { get; set; }
        @AuraEnabled public List<Contact> contacts { get; set; }
    }
    
    @AuraEnabled
    public static DataWrapper getRecordData(Id recordId) {
        DataWrapper wrapper = new DataWrapper();
        String objectName = recordId.getSObjectType().getDescribe().getName();
        wrapper.objectType = objectName;
        
        try {
            if (objectName == 'Lead') {
                List<Lead> leadList = [SELECT Id, Name, Street, State, City, Country, PostalCode, Proposed_division_code__c, CurrencyIsoCode,Project__c,Project__r.Project_Location__Street__s,Project__r.Project_Location__StateCode__s,Project__r.Project_Location__City__s,Project__r.Project_Location__CountryCode__s,Project__r.Project_Location__PostalCode__s,Business_Unit__c
                        FROM Lead WHERE Id = :recordId LIMIT 1];
                wrapper.lead = leadList.isEmpty() ? null : leadList[0];
            } else if(objectName == 'Account') {
                List<Account> accList = [SELECT Id, Name, BillingState, ShippingState, BillingCity, ShippingCity, CurrencyIsoCode,
                                        BillingCountry, ShippingCountry, BillingPostalCode, ShippingPostalCode, 
                                        BillingStreet, ShippingStreet,Project__c,Project__r.Project_Location__Street__s,Project__r.Project_Location__StateCode__s,Project__r.Project_Location__City__s,Project__r.Project_Location__CountryCode__s,Project__r.Project_Location__PostalCode__s,Business_Unit__c,Proposed_division_code__c
                                        FROM Account WHERE Id = :recordId LIMIT 1];
                wrapper.account = accList.isEmpty() ? null : accList[0];
                wrapper.addresses = [SELECT Id, Name, Shipping_Address__StateCode__s, Shipping_Address__CountryCode__s, 
                                    Shipping_Address__City__s, Shipping_Address__Street__s, Shipping_Address__PostalCode__s 
                                    FROM Address__c WHERE Account__c = :recordId];
                wrapper.associateAccountAddress = [select Id,Associated_Account__c,Associated_Account__r.ShippingStreet,Associated_Account__r.ShippingState,Associated_Account__r.ShippingCountry,Associated_Account__r.ShippingPostalCode,Associated_Account__r.ShippingCity from Associated_Account__c where Account__c =:recordId];
                List<Contact> conList = [ SELECT Id,Name,Phone FROM Contact WHERE AccountId = :accList[0].Id];
                wrapper.contacts = conList;
            } else if (objectName == 'Opportunity') {
                List<Opportunity> oppList = [SELECT Id, Name, AccountId, Billing_Address__City__s, Shipping_Address__City__s, Billing_Address__CountryCode__s, Shipping_Address__CountryCode__s, Billing_Address__StateCode__s, Shipping_Address__StateCode__s,Project__c,Project__r.Project_Location__Street__s,Project__r.Project_Location__StateCode__s,Project__r.Project_Location__City__s,Project__r.Project_Location__CountryCode__s,Project__r.Project_Location__PostalCode__s,Account.Proposed_division_code__c,Account.Business_Unit__c, 
                                            Billing_Address__PostalCode__s, Shipping_Address__PostalCode__s, Billing_Address__Street__s, Shipping_Address__Street__s, Division_Code__c, CurrencyIsoCode,RecordType.DeveloperName,Proposal_Uploaded__c,Product_Type__c,(SELECT ID from OpportunityLineItems) FROM Opportunity WHERE Id = :recordId LIMIT 1];
                wrapper.opportunity = oppList.isEmpty() ? null : oppList[0];
                wrapper.associateAccountAddress = [select Id,Associated_Account__c,Account__c,Account__r.ShippingStreet,Account__r.ShippingState,Account__r.ShippingCountry,Account__r.ShippingPostalCode,Account__r.ShippingCity,Opportunity__c from Associated_Account__c where Opportunity__c =:recordId];
                if (oppList != null && !oppList.isEmpty() && oppList[0].AccountId != null) {
                    List<Contact> conList = [ SELECT Id,Name,Phone FROM Contact WHERE AccountId = :oppList[0].AccountId ];
                    wrapper.contacts = conList;
                }
            }
            
            wrapper.pdts = [SELECT Id, Name, QuantityUnitOfMeasure,ProductCode FROM Product2 ORDER BY Name DESC];
            
            String divisionCode;
            String currencyCode;
            
            if (objectName == 'Lead' && wrapper.lead != null) {
                divisionCode = wrapper.lead.Proposed_Division_Code__c;
                currencyCode = wrapper.lead.CurrencyIsoCode;
            } else if (objectName == 'Account' && wrapper.account != null) {
                divisionCode = wrapper.account.Proposed_Division_Code__c;
                currencyCode = wrapper.account.CurrencyIsoCode;
            } else if (objectName == 'Opportunity' && wrapper.opportunity != null) {
                divisionCode = wrapper.opportunity.Division_Code__c;
                currencyCode = wrapper.opportunity.CurrencyIsoCode;
            }
            wrapper.divisionCode = divisionCode;
            if(String.isNotBlank(divisionCode) && String.isNotBlank(currencyCode)) {
                wrapper.priceBookEntries = [SELECT Id, Product2Id, Product2.ProductCode, Pricebook2.Name, UnitPrice 
                                          FROM PricebookEntry 
                                          WHERE Pricebook2.Name = :divisionCode 
                                          AND CurrencyIsoCode = :currencyCode 
                                          AND IsActive = true];
            }
            return wrapper;
        } catch(Exception e) {
            throw new AuraHandledException('Error loading record data: ' + e.getMessage());
        }
    }

    @AuraEnabled
    public static List<Territory_Pincode_Mapping__c> getCtsPersons(String postalCode) {
        List<Territory_Pincode_Mapping__c > territoryPincode = [select Id,Pincode__c,Role__c,Assigned_To__r.Name,Assigned_To__c from Territory_Pincode_Mapping__c where Pincode__c =: postalCode  and Role__c = 'Service Consultant'];
        System.debug('territoryPincode==>'+territoryPincode);
        return territoryPincode;
    }

   @AuraEnabled
public static Integer getCaseCount(String caseOwnerId, String samplereqDate) {
    try {
        System.debug('caseOwnerId-->' + caseOwnerId);

        Date d = Date.valueOf(samplereqDate);
        System.debug('d==>' + d);

        DateTime startDt = DateTime.newInstance(d, Time.newInstance(0, 0, 0, 0));
        DateTime endDt   = startDt.addDays(1);

        Integer countCases = [
            SELECT COUNT()
            FROM Case
            WHERE OwnerId = :caseOwnerId
            AND CreatedDate >= :startDt
            AND CreatedDate < :endDt
        ];

        return countCases;
    } catch (Exception e) {
        System.debug('Error Occured====>' + e.getMessage());
        return 0;
    }
}



    
    @AuraEnabled
    public static String saveSampleData(Id recordId, String visitId, Sample_Demo__c sampleDemoRec, List<Sample_Line_Item__c> SLIs,Sample_Demo__c sampleObj) {
        try {
            System.debug('sampleObj==>'+sampleObj);
            if(sampleObj.Case_Visit_Date_Time__c == null){
                sampleObj.Case_Visit_Date_Time__c = System.now().addDays(1);
            }
            System.debug('recordId==>'+recordId);
            String objectName = recordId.getSObjectType().getDescribe().getName();
            System.debug('objectName==>'+objectName);
            
            sampleDemoRec.Ship_To__StateCode__s = UtilityClass.getCode(sampleDemoRec.Ship_To__StateCode__s, Sample_Demo__c.Ship_To__StateCode__s);
            sampleDemoRec.Ship_To__CountryCode__s = UtilityClass.getCode(sampleDemoRec.Ship_To__CountryCode__s, Sample_Demo__c.Ship_To__CountryCode__s);
            
            sampleDemoRec.Lead__c = objectName == 'Lead' ? recordId : null;
            sampleDemoRec.Account__c = objectName == 'Account' ? recordId : null;
            sampleDemoRec.Opportunity__c = objectName == 'Opportunity' ? recordId : null;

            System.debug('sampleDemoRec.Opportunity__c ==>'+sampleDemoRec.Account__c );

            
            
            if (objectName == 'Lead') {
                List<Lead> leadRec = [SELECT Id, OwnerId FROM Lead WHERE Id = :recordId LIMIT 1];
                sampleDemoRec.OwnerId = leadRec[0].OwnerId != null ? leadRec[0].OwnerId : UserInfo.getUserId();
            } else if (objectName == 'Account') {
                List<Account> accRec = [SELECT Id, OwnerId FROM Account WHERE Id = :recordId LIMIT 1];
                sampleDemoRec.Account__c = accRec[0].Id;
                //sampleDemoRec.OwnerId = accRec[0].OwnerId != null ? accRec[0].OwnerId : UserInfo.getUserId();
            } else if (objectName == 'Opportunity') {
                List<Opportunity> oppRec = [SELECT Id, OwnerId,AccountId FROM Opportunity WHERE Id = :recordId LIMIT 1];
                System.debug('oppRec==>'+oppRec);
               // sampleDemoRec.OwnerId = oppRec[0].OwnerId != null ? oppRec[0].OwnerId : UserInfo.getUserId();
               sampleDemoRec.Account__c = oppRec[0].AccountId;
            }
            
            
            sampleDemoRec.Visit__c = String.isNotBlank(visitId) ? visitId : null;
            if(sampleDemoRec.Case_no__c != null){
                Date d = Date.valueOf(sampleDemoRec.Sample_Required_Date__c );
                System.debug('d==>' + d);

                DateTime startDt = DateTime.newInstance(d, Time.newInstance(0, 0, 0, 0));
                DateTime endDt   = startDt.addDays(1);

                Integer assignedCases = [
                    SELECT COUNT()
                    FROM Case
                    WHERE OwnerId = :sampleDemoRec.Case_no__c
                    AND CreatedDate >= :startDt
                    AND CreatedDate < :endDt
                ];
                // List<Case> assignedCases = [select Id,OwnerId from Case where CreatedDate = TODAY  and OwnerId =: sampleDemoRec.Case_no__c];
                if(assignedCases >= 2){
                    List<User> ctsUser = [select Id,ManagerId,Manager.Name from User Where Id =: sampleDemoRec.Case_no__c Limit 1];
                    sampleDemoRec.Case_no__c = ctsUser[0].ManagerId;
                    sampleDemoRec.Case_Owner_name__c = ctsUser[0].Manager.Name;
                }
            }
            System.debug('sampleDemoRec==>'+sampleDemoRec);
            insert sampleDemoRec;
            if(sampleDemoRec.Sample_To_Be_Dispatched__c =='Yes'){
                String logisticId = sampleHandler.getLogisticUser();
                if(String.isNotBlank(logisticId)){
                    sampleDemoRec.Logistic_Assignee__c = logisticId;
                    sampleDemoRec.Logistic_Approval__c ='Requested';
                    List<CustomNotificationType> cnList =[SELECT Id,DeveloperName FROM CustomNotificationType WHERE DeveloperName ='Sample_To_Be_Dispatched_Logistic' LIMIT 1];
                    if(!cnList.isEmpty()){
                        Messaging.CustomNotification cn = new Messaging.CustomNotification();
                        cn.setTitle('New Sample for Dispatch');
                        cn.setBody('A new sample requires dispatch. Please check and proceed.');
                        cn.setNotificationTypeId(cnList[0].Id);
                        cn.setTargetId(sampleDemoRec.Id);
                        Set<String> recipients = new Set<String>{logisticId};
                        cn.send(recipients);
                        update sampleDemoRec;
                    }
                }
            }

            if(sampleObj!=null && (objectName == 'Account' || objectName == 'Opportunity')){
                  
                
                sampleObj.Account__c = sampleDemoRec.Account__c;
                sampleObj.Case_AccountId__c = sampleDemoRec.Account__c;
                 
            }
            sampleObj.Id = sampleDemoRec.Id;
            update  sampleObj;
            
            if(!SLIs.isEmpty()) {
                for(Sample_Line_Item__c sli : SLIs) {
                    sli.Sample_Demo__c = sampleDemoRec.Id;
                }
                insert SLIs;
            }
            
            if(objectName == 'Lead') {
                Lead lead = new Lead(Id = recordId, Status = 'Sampling');
                update lead;
            }
            if(objectName == 'Opportunity') {
                List<Opportunity> oppList = [SELECT Id, StageName,RecordType.DeveloperName,Proposal_Uploaded__c FROM Opportunity WHERE Id = :recordId LIMIT 1];
                if(!oppList.isEmpty() && oppList[0].RecordType.DeveloperName == 'Specification' && oppList[0].Proposal_Uploaded__c == true && oppList[0].StageName == 'Proposal Submission') {
                    Opportunity opp = new Opportunity(Id = recordId, StageName = 'Sampling');
                    update opp;
                }
            }
            
            return 'Success';
        } catch(Exception e) {
            throw new AuraHandledException('Error saving sample data: ' + e.getMessage());
        }
    }
}