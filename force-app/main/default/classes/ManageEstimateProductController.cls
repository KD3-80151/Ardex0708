public without sharing class ManageEstimateProductController {
        @AuraEnabled(cacheable=true)
    public static List<QuoteLineItem> fetchExistingELIs(Id estimateId) {
        System.debug('EstimateId:::>>>' + estimateId);
        return [SELECT Id, Quantity,UnitPrice,ListPrice, ServiceDate, Description, Product2Id, Product2.Name, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure from QuoteLineItem   where QuoteId = :estimateId
        ];
    }
    @AuraEnabled
    public static Boolean isQuoteUnderApproval(String quoteId){
        try {
            List<ProcessInstance> pendingApprovals=[SELECT Id,TargetObjectId,Status FROM ProcessInstance WHERE TargetObjectId=:quoteId AND Status='Pending'];
            return pendingApprovals.size()>0?true:false;
        } catch (Exception e) {
            System.debug('Error occured while checking the approval status on Quote------>'+e.getMessage());
            return false;
        }
    }
    public class ProductWrapper {
        @AuraEnabled public Map<String, String> pdtData { get; set; }
    }
    
    @AuraEnabled
    public static ProductWrapper getProductDetails(String estimateId, String productId) {
        ProductWrapper wrap = new ProductWrapper();
        //List<Rate_Card_Line_Item__c> rliList = new List<Rate_Card_Line_Item__c>();
        Map<String, String> result = new Map<String, String>();
        try {
            System.debug('productId ::::::: ' + productId);
            System.debug('estimateId ::::::: ' + estimateId);
            List<Quote> opp = [SELECT AccountId, Pricebook2Id, CurrencyIsoCode FROM Quote WHERE Id = :estimateId LIMIT 1];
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
                          //  AND Rate_Card__r.Active__c = true 
                          //  AND Rate_Card__r.Final_Approval_Approved__c = true 
                           // AND Rate_Card__r.Account__c IN: accIds 
                           // ORDER BY CreatedDate DESC];
               // System.debug('rliList ---> ' + rliList);
            }
            List<PricebookEntry> pbes = new List<PricebookEntry>();
            if (opp[0].Pricebook2Id != null) {
                pbes = [SELECT UnitPrice, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure FROM PricebookEntry WHERE Pricebook2Id = :opp[0].Pricebook2Id AND Product2Id = :productId AND CurrencyIsoCode = :oppCurrIso AND IsActive = true LIMIT 1];
            } 
            if (!pbes.isEmpty()) {
                PricebookEntry pbe = pbes[0];
                Decimal price = pbe.UnitPrice;
                result.put('unitPrice', String.valueOf(price.setScale(2)));
                //result.put('productGroup', pbe.Product2.Product_Group__c);
                result.put('productGroup', pbe.Product2.Family);
                result.put('productCode', pbe.Product2.ProductCode);
                result.put('uom', pbe.Product2.QuantityUnitOfMeasure);
                System.debug('product pricebook::>>' + String.valueOf(price.setScale(2)));
            } else {
                pbes = [SELECT UnitPrice, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure FROM PricebookEntry WHERE Product2Id = :productId AND CurrencyIsoCode = :oppCurrIso AND IsActive = true ORDER BY Pricebook2.IsStandard DESC LIMIT 1];
                System.debug(' No PricebookEntry found for fallback with product: ' + productId + ' and currency: ' + userCurIso);
                PricebookEntry pbe = pbes[0];
                Decimal price = pbe.UnitPrice;
                result.put('unitPrice', String.valueOf(price.setScale(2)));
                //result.put('productGroup', pbe.Product2.Product_Group__c);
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
    public static void updatePdtType(String opportunityId, String pdtCode) {
        try {
            if(String.isNotBlank(opportunityId) && String.isNotBlank(pdtCode)) {
                List<Quote> opp = [SELECT Id, Product_Type__c FROM Quote WHERE Id = :opportunityId LIMIT 1];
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
    public static void upsertOLIs(Id estimateId, List<QuoteLineItem  > lineItems) {
        try {
            System.debug('>> Received estimateId: ' + estimateId);
            System.debug('>> Line Items Payload: ' + JSON.serializePretty(lineItems));
            List<Quote> oppList = [SELECT Id, Division_Code__c, Pricebook2Id, CurrencyIsoCode, ShippingStateCode, BillingStateCode FROM Quote WHERE Id = :estimateId LIMIT 1];

            Set<Id> productIds = new Set<Id>();
            Set<Id> eliIds = new Set<Id>();
            Map<Id, Id> productToPBEMap = new Map<Id, Id>();
            String priceBookName = oppList[0].Division_Code__c != null ? '%' + oppList[0].Division_Code__c + '%' : '';
            
            if(!oppList.isEmpty()){
                for (QuoteLineItem   oli : lineItems) {
                    productIds.add(oli.Product2Id);
                    eliIds.add(oli.Id);
                }
                System.debug('productIds ====> ' + productIds);
                Map<Id,Product2> productMap=new Map<Id,Product2>([SELECT Id,Name,Tax__c FROM Product2 WHERE Id IN:productIds]);
                List<PricebookEntry> pbes = new List<PricebookEntry>();
                if (oppList[0].Pricebook2Id != null) {
                    pbes = [SELECT UnitPrice, Product2.ProductCode, Product2.Family, Product2.QuantityUnitOfMeasure FROM PricebookEntry WHERE Pricebook2Id = :oppList[0].Pricebook2Id AND Product2Id IN :productIds AND CurrencyIsoCode = :oppList[0].CurrencyIsoCode AND IsActive = true];
                }else {
                    pbes = [ SELECT Id, Product2Id FROM PricebookEntry WHERE Product2Id IN :productIds AND Pricebook2.Name LIKE :priceBookName AND CurrencyIsoCode = :oppList[0].CurrencyIsoCode AND IsActive = true];
                }
                List<QuoteLineItem> qlis = [SELECT Id, Product2Id, CGST__c, SGST__c, IGST__c, CGST_Amount__c, SGST_Amount__c, IGST_Amount__c FROM QuoteLineItem WHERE Id IN : eliIds];
                System.debug('qlis ====> ' + qlis);
                Map<String, QuoteLineItem> qliIdXqli = new Map<String, QuoteLineItem>();
                for(QuoteLineItem qli : qlis) {
                    if(!qliIdXqli.containsKey(qli.Id)) {
                        qliIdXqli.put(qli.Id, qli);
                    }
                }
                System.debug('pbes ====> ' + pbes);
                List<Warehouse_Inventory__c> wareInvList=[SELECT Id,Name,Product__c,Product_Name__c,Warehouse_Master__c,Warehouse_Master__r.Address__StateCode__s FROM Warehouse_Inventory__c WHERE Warehouse_Master__r.Address__StateCode__s='KA' AND Product__c IN:productIds];
                Map<String,Warehouse_Inventory__c> pdtIdBywareInvMap=new Map<String,Warehouse_Inventory__c>();
                for(Warehouse_Inventory__c wareInv:wareInvList){
                    if(!(pdtIdBywareInvMap.containsKey(wareInv.Product__c))){
                        pdtIdBywareInvMap.put(wareInv.Product__c,wareInv);                  
                    }
                }
                System.debug('product id by ware inv map============>'+pdtIdBywareInvMap.size());
                System.debug('product id by ware inv map============>'+pdtIdBywareInvMap);
                if(!pbes.isEmpty()){
                    for (PricebookEntry pbe : pbes) {
                        productToPBEMap.put(pbe.Product2Id, pbe.Id);
                    }
                    System.debug('productToPBEMap ===> ' + productToPBEMap);
                    for (QuoteLineItem  oli : lineItems) {
                        System.debug('oli ====> ' + oli);
                        if (oli.Id == null) {
                            Warehouse_Inventory__c wareInvCurr=pdtIdBywareInvMap.get(oli.Product2Id);
                            Decimal CGST;
                            Decimal IGST;
                            Decimal cgstAmount;
                            Decimal igstAmount;
                            if(wareInvCurr!=null){
                                if(oppList[0].ShippingStateCode==wareInvCurr.Warehouse_Master__r.Address__StateCode__s ){
                                    CGST=(productMap.get(oli.Product2Id).Tax__c)/2;
                                    IGST=0;
                                    cgstAmount=(CGST/100)*oli.UnitPrice;
                                    igstAmount=0;
                                }else{
                                    IGST=productMap.get(oli.Product2Id).Tax__c;
                                    CGST=0;
                                    cgstAmount=0;
                                    igstAmount=(IGST/100)*oli.UnitPrice;
                                }
                                System.debug('CGST===>'+CGST);
                                System.debug('IGST===>'+IGST);
                                System.debug('cgstAmount===>'+cgstAmount);
                                System.debug('igstAmount===>'+igstAmount);
                                oli.QuoteId = estimateId;
                                oli.CGST__c=CGST;
                                oli.SGST__c=CGST;
                                oli.IGST__c=IGST;
                                oli.CGST_Amount__c=(cgstAmount * (oli.Quantity != null ? oli.Quantity : 0)).setScale(2);
                                oli.SGST_Amount__c =(cgstAmount * (oli.Quantity != null ? oli.Quantity : 0)).setScale(2);
                                oli.IGST_Amount__c=(igstAmount * (oli.Quantity != null ? oli.Quantity : 0)).setScale(2);
                            }
                            if (!productToPBEMap.containsKey(oli.Product2Id)) {
                                throw new AuraHandledException('No active PricebookEntry found for Product ' + oli.Product2Id + ' with matching currency ' + oppList[0].CurrencyIsoCode);
                            }
                            oli.PricebookEntryId = productToPBEMap.get(oli.Product2Id);
                        }else {
                            System.debug('oli.Quantity ====> ' + oli.Quantity);
                            System.debug('oli.UnitPrice ====> ' + oli.UnitPrice);
                            System.debug('qliIdXqli.get(oli.Id).CGST__c ====> ' + qliIdXqli.get(oli.Id).CGST__c);
                            oli.CGST_Amount__c = (((qliIdXqli.get(oli.Id).CGST__c != null ? qliIdXqli.get(oli.Id).CGST__c : 0)/100) * oli.UnitPrice) * oli.Quantity;
                            oli.IGST_Amount__c = (((qliIdXqli.get(oli.Id).IGST__c != null ? qliIdXqli.get(oli.Id).IGST__c : 0)/100) * oli.UnitPrice) * oli.Quantity;
                            oli.SGST_Amount__c = (((qliIdXqli.get(oli.Id).SGST__c != null ? qliIdXqli.get(oli.Id).SGST__c : 0)/100) * oli.UnitPrice) * oli.Quantity;
                        }
                    }
                    /*
                    new code to send approval            
                     */
                    Map<Id,QuoteLineItem> qliListBefore;
                    Map<Id,QuoteLineItem> qliListAfter;

                    Map<Id,QuoteLineItem> qlisForApproval =new Map<Id,QuoteLineItem>();
                    if(estimateId!=null){
                        qliListBefore=new  Map<Id,QuoteLineItem>([SELECT Id,TotalPrice,Quantity,ListPrice,UnitPrice,ServiceDate FROM QuoteLineItem WHERE QuoteId=:estimateId]);
                        System.debug('qliListBefore ====> ' + qliListBefore);
                    }
                    if (!lineItems.isEmpty()) {
                        System.debug('lineItems ====> ' + lineItems);
                        upsert lineItems;
                        qliListAfter=new  Map<Id,QuoteLineItem>([SELECT Id,TotalPrice,Quantity,ListPrice,UnitPrice,ServiceDate FROM QuoteLineItem WHERE QuoteId=:estimateId]);
                        System.debug('qliListAfter ====> ' + qliListAfter);
                    }
                    if(estimateId!=null && lineItems.size()>0 && qliListBefore!=null && qliListAfter!=null){
                        for(QuoteLineItem qli:qliListAfter.values()){
                            if(qliListBefore.containsKey(qli.Id)){
                                if(qliListBefore.get(qli.Id).TotalPrice!=qli.TotalPrice){
                                    qlisForApproval.put(qli.Id,qli);
                                }
                            }else{
                                qlisForApproval.put(qli.Id,qli);
                            }
                        }
                    }
                    if(qlisForApproval !=null){
                        System.debug('qlisForApproval ====> ' + qlisForApproval);
                        EstimateLineItemHandler.sendApprovalToOpportuntiy(qlisForApproval);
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
    public static Quote getEstimateDetails(Id estimateId) {
        return [SELECT Id,Name,Account.Id,Owner.Id,Owner.Name,Division_Code__c,Account.Name,Estimate_Type__c, Product_Type__c,Status  FROM Quote  WHERE Id = :estimateId LIMIT 1];
    }
    
    @AuraEnabled
    public static void deleteELIs(List<Id> eliIds) {
        List<QuoteLineItem> toDelete = [SELECT Id FROM QuoteLineItem   WHERE Id IN :eliIds];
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
}