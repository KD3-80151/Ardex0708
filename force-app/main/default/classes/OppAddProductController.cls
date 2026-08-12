//sagar kumar
//15/05
public without sharing class OppAddProductController {
    @AuraEnabled(cacheable=true)
    public static List<OpportunityLineItem> fetchExistingOLIs(Id opportunityId) {
        System.debug('opportunityId:::>>>' + opportunityId);
        return [SELECT Id, Quantity,UnitPrice,ListPrice, ServiceDate, Description, Product2Id, Product2.Name, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure from OpportunityLineItem where OpportunityId = :opportunityId
        ];
    }

    public class ProductWrapper {
       // @AuraEnabled public List<Rate_Card_Line_Item__c> rlis { get; set; }
        @AuraEnabled public Map<String, String> pdtData { get; set; }
    }
    
    @AuraEnabled
    public static ProductWrapper getProductDetails(String opportunityId, String productId, String divisionCode) {
        ProductWrapper wrap = new ProductWrapper();
        //List<Rate_Card_Line_Item__c> rliList = new List<Rate_Card_Line_Item__c>();
        Map<String, String> result = new Map<String, String>();
        try {
            System.debug('productId ::::::: ' + productId);
            System.debug('opportunityId ::::::: ' + opportunityId);
            System.debug('divisionCode ---> ' + divisionCode);
            List<Opportunity> opp = [SELECT AccountId, Pricebook2Id, CurrencyIsoCode FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
            String userCurIso = UserInfo.getDefaultCurrency();
            String oppCurrIso = opp[0].CurrencyIsoCode;
            System.debug('userCurrency ====> ' + userCurIso);
            // 16/05- multiple currency handles
            Map<String, Decimal> cRates = new Map<String, Decimal>();
            for (CurrencyType ct : [SELECT IsoCode, ConversionRate from CurrencyType where IsActive = true]) {
                cRates.put(ct.IsoCode, ct.ConversionRate);
            }
            decimal userRate = cRates.containsKey(userCurIso) ? cRates.get(userCurIso) : 1;
            decimal baseRate = cRates.containsKey('INR') ? cRates.get('INR') : 1;
            decimal conversionRate = userCurIso == 'INR' ? 1 : (userRate / baseRate);
            System.debug('userRate::>> ' + userRate + ', <<>>baseRate: ' + baseRate + ', <<>>>conversionRate:<<>> ' + conversionRate);
            // Check Rate Card First
            if(!opp.isEmpty() && String.isNotBlank(opp[0].AccountId)){
                Set<String> accIds = new Set<String>();
                String accountId = opp[0].AccountId;
                accIds.add(accountId);
                List<Account> acc = [SELECT Id, Division_Code__c, (SELECT Id, Name, Associated_Account__c, Associated_Account__r.Finance_Approval_Status__c FROM Associated_Accounts__r WHERE Associated_Account__r.Finance_Approval_Status__c = 'Approved' ORDER BY CreatedDate DESC) FROM Account WHERE Id =: accountId LIMIT 1];
                System.debug('acc ---> ' + acc);
                if(!acc[0].Associated_Accounts__r.isEmpty()){
                    for(Associated_Account__c aa : acc[0].Associated_Accounts__r){
                        accIds.add(aa.Associated_Account__c);
                    }
                }
               // rliList = [SELECT Id, Rate_Card__c, Product__c, Price__c, Rate_Card__r.Name, Rate_Card__r.Account__c, Rate_Card__r.Active__c, Rate_Card__r.Division_Code__c, Rate_Card__r.Final_Approval_Approved__c, Rate_Card__r.version__c, Rate_Card__r.Start_Date__c, Rate_Card__r.End_Date__c, Product__r.ProductCode, Product__r.Family, Product__r.QuantityUnitOfMeasure 
                          //  FROM Rate_Card_Line_Item__c 
                          //  WHERE Product__c =: productId 
                          //  AND Rate_Card__r.Division_Code__c =: divisionCode 
                          //  AND Rate_Card__r.Active__c = true 
                          //  AND Rate_Card__r.Final_Approval_Approved__c = true 
                           // AND Rate_Card__r.Account__c IN: accIds 
                           // ORDER BY CreatedDate DESC];
               // System.debug('rliList ---> ' + rliList);
            }
            List<PricebookEntry> pbes = new List<PricebookEntry>();
            if (opp[0].Pricebook2Id != null) {
                pbes = [SELECT UnitPrice, Product2.Name, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure FROM PricebookEntry WHERE Pricebook2Id = :opp[0].Pricebook2Id AND Product2Id = :productId AND CurrencyIsoCode = :oppCurrIso AND IsActive = true LIMIT 1];
            } 
            if (!pbes.isEmpty()) {
                PricebookEntry pbe = pbes[0];
                Decimal price = pbe.UnitPrice;
                result.put('unitPrice', String.valueOf(price.setScale(2)));
                result.put('name', pbe.Product2.Name);
                result.put('productGroup', pbe.Product2.Family);
                result.put('productCode', pbe.Product2.ProductCode);
                result.put('uom', pbe.Product2.QuantityUnitOfMeasure);
                System.debug('product pricebook::>>' + String.valueOf(price.setScale(2)));
            } else {
                pbes = [SELECT UnitPrice, Product2.Name, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure FROM PricebookEntry WHERE Product2Id = :productId AND CurrencyIsoCode = :oppCurrIso AND IsActive = true ORDER BY Pricebook2.IsStandard DESC LIMIT 1];
                System.debug(' No PricebookEntry found for fallback with product: ' + productId + ' and currency: ' + userCurIso);
                PricebookEntry pbe = pbes[0];
                Decimal price = pbe.UnitPrice;
                result.put('unitPrice', String.valueOf(price.setScale(2)));
                result.put('name', pbe.Product2.Name);
                result.put('productGroup', pbe.Product2.Family);
                result.put('productCode', pbe.Product2.ProductCode);
                result.put('uom', pbe.Product2.QuantityUnitOfMeasure);
                System.debug('product pricebook::>>' + String.valueOf(price.setScale(2)));
            }
            System.debug('Final Result => ' + result);
            wrap.pdtData = result;
            //wrap.rlis = rliList;
        } catch (Exception e) {
            System.debug(' Error in getProductDetails: ' + e.getMessage());
            throw new AuraHandledException('Failed to fetch product details: ' + e.getMessage());
        }
        return wrap;
    }

    @AuraEnabled
    public static void upsertOLIs(Id opportunityId, List<OpportunityLineItem> lineItems, Decimal initialAmount, Decimal initialQuantity) {
        try {
            System.debug('>> Received OpportunityId: ' + opportunityId);
            System.debug('>> Line Items Payload: ' + JSON.serializePretty(lineItems));
            List<Opportunity> oppList = [SELECT Id, Division_Code__c, StageName, Initial_Quantity__c, Initial_Amount__c, Opportunity__c, RecordTypeId, RecordType.Name, Pricebook2Id, CurrencyIsoCode, Product_Expiration_Date__c, (SELECT Id FROM OpportunityLineItems) FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
            Id specRTId = [SELECT Id FROM RecordType WHERE SObjectType = 'Opportunity' AND DeveloperName = 'Specification' LIMIT 1].Id;
            Set<Id> productIds = new Set<Id>();
            Map<Id, Id> productToPBEMap = new Map<Id, Id>();
            String priceBookName = oppList[0].Division_Code__c != null ? '%' + oppList[0].Division_Code__c + '%' : '';
            if(!oppList.isEmpty()) {
                if(initialAmount > 0) {
                    oppList[0].Initial_Amount__c = initialAmount;
                }
                if(initialQuantity > 0) {
                    oppList[0].Initial_Quantity__c = initialQuantity;
                }
                if(oppList[0].RecordTypeId != specRTId && ((oppList[0].Opportunity__c == null && oppList[0].OpportunityLineItems.isEmpty()) || (oppList[0].Opportunity__c != null && !oppList[0].OpportunityLineItems.isEmpty() && (oppList[0].StageName == 'Discovery' || oppList[0].StageName == 'Sampling')))) {
                    oppList[0].StageName = 'Pricing';
                }
                if(oppList[0].Product_Expiration_Date__c != lineItems[0].ServiceDate) {
                    oppList[0].Product_Expiration_Date__c = lineItems[0].ServiceDate;
                    if(lineItems[0].ServiceDate > System.today().addMonths(6)) {
                        oppList[0].Expiry_Date_MD_Approval_Status__c = 'Pending';
                    }
                }
            }
            if(!oppList.isEmpty()){
                for (OpportunityLineItem oli : lineItems) {
                    productIds.add(oli.Product2Id);
                }
                System.debug('productIds ====> ' + productIds);
                List<PricebookEntry> pbes = new List<PricebookEntry>();
                if (oppList[0].Pricebook2Id != null) {
                    pbes = [SELECT UnitPrice, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure FROM PricebookEntry WHERE Pricebook2Id = :oppList[0].Pricebook2Id AND Product2Id IN :productIds AND CurrencyIsoCode = :oppList[0].CurrencyIsoCode AND IsActive = true];
                }else {
                    pbes = [ SELECT Id, Product2Id FROM PricebookEntry WHERE Product2Id IN :productIds AND Pricebook2.Name LIKE :priceBookName AND CurrencyIsoCode = :oppList[0].CurrencyIsoCode AND IsActive = true];
                }
                System.debug('pbes ====> ' + pbes);
                if(!pbes.isEmpty()){
                    for (PricebookEntry pbe : pbes) {
                        productToPBEMap.put(pbe.Product2Id, pbe.Id);
                    }
                    System.debug('productToPBEMap ===> ' + productToPBEMap);
                    for (OpportunityLineItem oli : lineItems) {
                        System.debug('oli ====> ' + oli);
                        if (oli.Id == null) {
                            oli.OpportunityId = opportunityId;
                            if (!productToPBEMap.containsKey(oli.Product2Id)) {
                                throw new AuraHandledException('No active PricebookEntry found for Product ' + oli.Product2Id + ' with matching currency ' + oppList[0].CurrencyIsoCode);
                            }
                            oli.PricebookEntryId = productToPBEMap.get(oli.Product2Id);
                        }
                    }
                    /*
                    new code to send approval            
                     */
                    Map<Id,OpportunityLineItem> qliListBefore;
                    Map<Id,OpportunityLineItem> qliListAfter;

                    Map<Id,OpportunityLineItem> qlisForApproval =new Map<Id,OpportunityLineItem>();
                    if(opportunityId!=null){
                        qliListBefore=new  Map<Id,OpportunityLineItem>([SELECT Id,TotalPrice,Quantity,ListPrice,UnitPrice,ServiceDate FROM OpportunityLineItem WHERE OpportunityId =:opportunityId]);
                        System.debug('qliListBefore ====> ' + qliListBefore);
                    }
                    if (!lineItems.isEmpty()) {
                        System.debug('lineItems ====> ' + lineItems);
                        upsert lineItems;
                        update oppList;
                        qliListAfter=new  Map<Id,OpportunityLineItem>([SELECT Id,TotalPrice,Quantity,ListPrice,UnitPrice,ServiceDate,OpportunityId FROM OpportunityLineItem WHERE OpportunityId =:opportunityId]);
                        System.debug('qliListAfter ====> ' + qliListAfter);
                    }
                    if(opportunityId!=null && lineItems.size()>0 && qliListBefore!=null && qliListAfter!=null){
                        for(OpportunityLineItem qli:qliListAfter.values()){
                            if(qliListBefore.containsKey(qli.Id)){
                                if(qliListBefore.get(qli.Id).TotalPrice != qli.TotalPrice || qliListBefore.get(qli.Id).ServiceDate != qli.ServiceDate){
                                    qlisForApproval.put(qli.Id,qli);
                                }
                            }else{
                                qlisForApproval.put(qli.Id,qli);
                            }
                        }
                    }
                    if(qlisForApproval !=null){
                        System.debug('qlisForApproval ====> ' + qlisForApproval);
                        OpportunityProductHandler.callSubmitForApproval(qlisForApproval, qliListBefore);
                    }
                }
            }
        } catch (Exception e) {
            System.debug('Error in upsertOLIs: ' + e.getLineNumber() +  e.getMessage());
        }
    }
    
    private static Id getStandardPricebookId() {
        return [SELECT Id FROM Pricebook2 WHERE IsStandard = true LIMIT 1].Id;
    }
    
    @AuraEnabled
    public static Opportunity getOpportunityDetails(Id opportunityId) {
        return [SELECT Id, Name, StageName, Initial_Amount__c, Initial_Quantity__c, CloseDate, Opportunity__c, Account.Id, Account.Name, Owner.Id, Owner.Name, Division_Code__c, Product_Expiration_Date__c, Product_Type__c,RecordType.DeveloperName FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
    }
    
    // @AuraEnabled
    // public static Opportunity getSpecificationOpportunityDetails(Id opportunityId) {
    //     Id specOppId = [SELECT Opportunity__c FROM Opportunity WHERE Id = :opportunityId LIMIT 1].Opportunity__c;
        
    //     system.debug('specOppId :::>>>' + specOppId);
    //     if (specOppId == null) {
    //         return null;
    //     }
    //     return [SELECT Id, Name, StageName, CloseDate, Opportunity__c, Account.Id, Account.Name, Owner.Id, Owner.Name, Division_Code__c, Product_Expiration_Date__c, Product_Type__c FROM Opportunity WHERE Id = :specOppId LIMIT 1];
    // }

    @AuraEnabled
    public static void deleteOLIs(List<Id> oliIds) {
        List<OpportunityLineItem> toDelete = [SELECT Id FROM OpportunityLineItem WHERE Id IN :oliIds];
        if (!toDelete.isEmpty()) {
            delete toDelete;
        }
    }
    
    @AuraEnabled
    public static void updateDivisionCode(String opportunityId, String divisionCode) {
        try {
            if(String.isNotBlank(opportunityId) && String.isNotBlank(divisionCode)) {
                List<Opportunity> opp = [SELECT Id, Division_Code__c FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
                if(!opp.isEmpty()){
                    opp[0].Division_Code__c = divisionCode;
                    update opp;
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static void updatePdtType(String opportunityId, String pdtCode) {
        try {
            if(String.isNotBlank(opportunityId) && String.isNotBlank(pdtCode)) {
                List<Opportunity> opp = [SELECT Id, Product_Type__c FROM Opportunity WHERE Id = :opportunityId LIMIT 1];
                if(!opp.isEmpty()){
                    opp[0].Product_Type__c = pdtCode;
                    update opp;
                }
            }
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static string getDivisionCodes( String recordId ){
        System.debug('recordId ---> ' + recordId);
        try {
            List<Opportunity> opp = [SELECT Id, Name, AccountId FROM Opportunity WHERE Id =: recordId LIMIT 1];
            if(!opp.isEmpty() && String.isNotBlank(opp[0].AccountId)){
                String accountId = opp[0].AccountId;
                List<Account> acc = [SELECT Id, Division_Code__c FROM Account WHERE Id =: accountId LIMIT 1];
                System.debug('acc ---> ' + acc);
                return acc[0].Division_Code__c;
            }
            return '';
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable = true)
    public static User getLoggedInUserDetails(){
        try {
            List<User> userList = [SELECT Id, Name,FirstName,LastName FROM User WHERE Id =: UserInfo.getUserId() LIMIT 1];
            return userList[0];
        } catch (Exception e) {
            System.debug('Error ===> ' + e.getLineNumber() + '--->' + e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled
    public static String getOrderItemProdIds(String oppId){
        try {
            String result='';
            List<Opportunity> oppList=[SELECT Id,AccountId FROM Opportunity   WHERE Id =: oppId LIMIT 1];
            if(!oppList.isEmpty() && String.isNotBlank(oppList[0].AccountId)){
                List<OrderItem> orderItems=[SELECT Id,Product2Id FROM OrderItem  WHERE Order.AccountId=:oppList[0].AccountId];
                for(OrderItem oi:orderItems){
                    result+=oi.Product2Id+';';
                }
            }
            return result;
            
        } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }

    @AuraEnabled(cacheable=true)
    public static Boolean checkTenderAndDocs(Id opportunityId) {
        List<Opportunity> oppList = [SELECT Id, Tender_Upload__c,RecordType.DeveloperName FROM Opportunity WHERE Id = :opportunityId LIMIT 1 ];
        if (oppList.isEmpty()) {
            return true; 
        }

        Opportunity opp = oppList[0];
        String tenderValue = opp.Tender_Upload__c == null ? '' : opp.Tender_Upload__c.trim();
        String oppRecType = opp.RecordType.DeveloperName == 'Sales' ? 'Sales Opportunity' : 'Specification Opportunity';

        if (tenderValue == '' || tenderValue.equalsIgnoreCase('No')) {
            return true;
        }
            List<Sub_Document__c> files = [SELECT Id,Document__r.Opportunity__c FROM Sub_Document__c WHERE Document__r.Opportunity__c = :opportunityId AND Tender_Uploaded_From__c =: oppRecType AND Document__r.Name ='Tender Document' LIMIT 1];

            return !files.isEmpty();
    }









   /* @AuraEnabled
    public static List<Rate_Card__c> getRateCards( String divisionCode, String recordId ){
        System.debug('recordId ---> ' + recordId);
        System.debug('divisionCode ---> ' + divisionCode);
        try {
            List<Opportunity> opp = [SELECT Id, Name, AccountId FROM Opportunity WHERE Id =: recordId LIMIT 1];
            if(!opp.isEmpty() && String.isNotBlank(opp[0].AccountId)){
                Set<String> accIds = new Set<String>();
                String accountId = opp[0].AccountId;
                accIds.add(accountId);
                List<Account> acc = [SELECT Id, Division_Code__c, (SELECT Id, Name, Associated_Account__c, Associated_Account__r.Finance_Approval_Status__c FROM Associated_Accounts__r WHERE Associated_Account__r.Finance_Approval_Status__c = 'Approved' ORDER BY CreatedDate DESC) FROM Account WHERE Id =: accountId LIMIT 1];
                System.debug('acc ---> ' + acc);
                if(!acc[0].Associated_Accounts__r.isEmpty()){
                    for(Associated_Account__c aa : acc[0].Associated_Accounts__r){
                        accIds.add(aa.Associated_Account__c);
                    }
                }
                List<Rate_Card__c> rcs = [SELECT Id, Name, Account__c, Active__c, Division_Code__c, Final_Approval_Approved__c, version__c, Start_Date__c, End_Date__c FROM Rate_Card__c WHERE Division_Code__c =: divisionCode AND Active__c = true AND Final_Approval_Approved__c = true AND Account__c IN: accIds ORDER BY CreatedDate DESC];
                System.debug('rcs ---> ' + rcs);
                return rcs;
            }
            System.debug('No Parent Account found of this Opportunity.');
            return null;
        } catch(Exception e) {
            System.debug('Error at LineNumber ====> ' + e.getLineNumber() + 'Error Message ====> ' + e.getMessage());
            return null;
        }
    }*/
}