public with sharing class createOrderFromQuoteController {
    public class EstimateItemWrapper {
    @AuraEnabled public Id Id { get; set; }
    @AuraEnabled public Integer itemQty { get; set; }
    @AuraEnabled public String productId {get;set;}
    @AuraEnabled public Decimal totalPrice{get;set;}
    @AuraEnabled public Integer consumed{get;set;}

}
    @AuraEnabled
    public static String createOrder(String estimateId,String purchaseOrderId, List<EstimateItemWrapper> POItems) {
        try{
            System.debug('purchaseOrderId===>'+purchaseOrderId);
            System.debug('POItems===>'+POItems);
            String quoteId=estimateId;
            System.debug('quoteId===>'+quoteId);
            if(POItems == null || POItems.isEmpty()) {
                throw new AuraHandledException('No products were selected to create Order Line Items.');
            }

            Map<Id,Integer> POItemsIdMap = new Map<Id,Integer>();
            for(EstimateItemWrapper item : POItems) {
                POItemsIdMap.put(item.productId,item.itemQty);
            }
            List<Quote> quoteList = [
                SELECT Id, AccountId, ShippingCity, ShippingCountryCode, ShippingPostalCode, ShippingStateCode, ShippingStreet, BillingCity, BillingCountryCode, BillingPostalCode, BillingStateCode, BillingStreet, OpportunityId, PO_number__c, PriceBook2Id 
                FROM Quote 
                WHERE Id = :quoteId
            ];
            List<QuoteLineItem> qlis = [
                SELECT Id, QuoteId, Product2Id, Quantity, UnitPrice, PricebookEntryId,Consumed_Quantity__c,Remaining_Quantity__c,Discount
                FROM QuoteLineItem
                WHERE QuoteId = :quoteId 
                AND Product2Id IN :POItemsIdMap.keySet()
            ];
            Map<Id,String> productIdByPriceBokkENtry=new Map<Id,String>();
            for(QuoteLineItem q:qlis){
                productIdByPriceBokkENtry.put(q.Product2Id,q.PricebookEntryId);
            }
          
        System.debug('Quote line items size=============>'+qlis.size());
            Order o = new Order(
                AccountId = quoteList[0].AccountId,
                BillingCity = quoteList[0].BillingCity,
                BillingCountryCode = quoteList[0].BillingCountryCode,
                BillingPostalCode = quoteList[0].BillingPostalCode,
                BillingStateCode = quoteList[0].BillingStateCode,
                BillingStreet = quoteList[0].BillingStreet,
                EffectiveDate = System.today(),
                OpportunityId = quoteList[0].OpportunityId,
                Pricebook2Id = quoteList[0].PriceBook2Id,
                Order_Status_External__c = 'Order Placed',
                Purchase_Order__c = purchaseOrderId,
                QuoteId = quoteList[0].Id,
                ShippingCity = quoteList[0].ShippingCity,
                ShippingCountryCode = quoteList[0].ShippingCountryCode,
                ShippingPostalCode = quoteList[0].ShippingPostalCode,
                ShippingStateCode = quoteList[0].ShippingStateCode,
                ShippingStreet = quoteList[0].ShippingStreet,
                Status = 'Draft'
            );
            insert o;

            System.debug('order created==================>Successfully');

             //New code
            Set<String> prtIdSet=new Set<String>();
            for(QuoteLineItem item:qlis){
                prtIdSet.add(item.Product2Id);
            }

            System.debug('product id set============>'+prtIdSet);

            Map<Id,Product2> productMap=new Map<Id,Product2>([SELECT Id,Name,Tax__c FROM Product2 WHERE Id IN:prtIdSet]);

            System.debug('product map============>'+productMap);

           List<Warehouse_Inventory__c> wareInvList=[SELECT Id,Name,Product__c,Product_Name__c,Warehouse_Master__c,Warehouse_Master__r.Address__StateCode__s FROM Warehouse_Inventory__c WHERE Warehouse_Master__r.Address__StateCode__s='KA' AND Product__c IN:prtIdSet];
           Map<String,Warehouse_Inventory__c> pdtIdBywareInvMap=new Map<String,Warehouse_Inventory__c>();
           for(Warehouse_Inventory__c wareInv:wareInvList){
            if(!(pdtIdBywareInvMap.containsKey(wareInv.Product__c))){
                pdtIdBywareInvMap.put(wareInv.Product__c,wareInv);                  
            }
           }
           System.debug('product id by ware inv map============>'+pdtIdBywareInvMap.size());
           System.debug('product id by ware inv map============>'+pdtIdBywareInvMap);
            String prdtsName;
            List<OrderItem> orderItemsToInsert = new List<OrderItem>();
            for (EstimateItemWrapper pOI : POItems) {
                Warehouse_Inventory__c wareInvCurr=pdtIdBywareInvMap.get(pOI.productId);
                Decimal CGST;
                Decimal IGST;
                Decimal cgstAmount;
                Decimal igstAmount;
                if(wareInvCurr!=null){
                    if(o.ShippingStateCode==wareInvCurr.Warehouse_Master__r.Address__StateCode__s ){
                        CGST=(productMap.get(pOI.productId).Tax__c)/2;
                        IGST=0;
                        cgstAmount=(CGST/100)*(pOI.totalPrice/pOI.itemQty);
                        igstAmount=0;
                    }else{
                        IGST=productMap.get(pOI.productId).Tax__c;
                        CGST=0;
                        cgstAmount=0;
                        igstAmount=(IGST/100)*(pOI.totalPrice/pOI.itemQty);
                    }
                    System.debug('CGST===>'+CGST);
                    System.debug('IGST===>'+IGST);
                    System.debug('cgstAmount===>'+cgstAmount);
                    System.debug('igstAmount===>'+igstAmount);
                    orderItemsToInsert.add(new OrderItem(
                        //CGST,SGST,IGST
                        OrderId = o.Id,
                        PricebookEntryId = productIdByPriceBokkENtry.get(pOI.productId),
                        Quantity = pOI.itemQty,
                        UnitPrice = pOI.totalPrice/pOI.itemQty,
                        // Discount__c = (pOI.itemQty * (pOI.totalPrice/pOI.itemQty))*((qli.Discount != null ? qli.Discount : 0) / 100),
                        Source_Warehouse__c =wareInvCurr!=null?wareInvCurr.Warehouse_Master__c:null,
                        CGST__c=CGST,
                        SGST__c=CGST,
                        IGST__c=IGST,
                        CGST_Amount__c=(cgstAmount * (pOI.itemQty != null ? pOI.itemQty : 0)).setScale(2),
                        SGST_Amount__c =(cgstAmount * (pOI.itemQty != null ? pOI.itemQty : 0)).setScale(2),
                        IGST_Amount__c=(igstAmount * (pOI.itemQty != null ? pOI.itemQty : 0)).setScale(2)

                    ));
                }
               else{
                prdtsName=prdtsName!=null?prdtsName+productMap.get(pOI.productId).Name+' ,':productMap.get(pOI.productId).Name+' ,';
               }
            }
            if (!orderItemsToInsert.isEmpty()) {
                insert orderItemsToInsert;
            }
            System.debug('order items inserted=================='+orderItemsToInsert);

            o.Status=orderItemsToInsert.size()==qlis.size()?'Activated':'Draft'; 
            update o;
             // Upadating purchase order Line Items Consumed Quantity
            if(o.Status=='Activated'){
                List<Purchase_Order_Line_Item__c> itemsToUpdate=new List<Purchase_Order_Line_Item__c>();
                for(EstimateItemWrapper qli : POItems) {
                    Purchase_Order_Line_Item__c item=new Purchase_Order_Line_Item__c();
                    item.Id=qli.Id;
                    System.debug('qli.itemQty===>'+qli.itemQty);
                    System.debug('qli.Id===>'+qli.Id);
                    item.Consumed_Quantity__c=qli.consumed!=null?qli.consumed+qli.itemQty:qli.itemQty;
                    itemsToUpdate.add(item);
                }  
                if(!itemsToUpdate.isEmpty()) {
                    update itemsToUpdate;
                }                
            }
            

            if (quoteList[0].OpportunityId != null) {
                Quote quoteToUpdate = quoteList[0];
                quoteToUpdate.Status = 'Accepted';
                update quoteToUpdate;

                List<Opportunity> oppsToUpdate = [SELECT Id, StageName FROM Opportunity WHERE Id = :quoteList[0].OpportunityId LIMIT 1];
                if (!oppsToUpdate.isEmpty()) {
                    oppsToUpdate[0].StageName = 'Order';
                    oppsToUpdate[0].Order_Created__c = true;
                    update oppsToUpdate;
                }
            }

            return orderItemsToInsert.size()==qlis.size()?'Success':'Error'+prdtsName;
        } catch(Exception e){
            System.debug('Error ===> '+e.getMessage()+' at line number ===> '+e.getLineNumber());
            return e.getMessage();
        }
    }
    public class dataWrap {
        @AuraEnabled public List<Purchase_Order_Line_Item__c> POLineItems {get; set;}
    }
    @AuraEnabled
    public static dataWrap getQuotePurchaseOrderItems(String quoteId,String poNumber){
        try {
            dataWrap wrap = new dataWrap();
            System.debug('quoteId================>'+quoteId);
            System.debug('poNumber================>'+poNumber);
            if(quoteId==null){
                return null;
            }
            List<Purchase_Order_Line_Item__c> POLineItems=[SELECT Id,Name,ProductId__c,PO_Quantity__c,Price__c,Purchase_Order__c,ProductId__r.Name,ProductId__r.ProductCode,Consumed_Quantity__c,Purchase_Order__r.Name,Purchase_Order__r.QuoteId__c,Remaining_Quantity__c FROM Purchase_Order_Line_Item__c  WHERE Purchase_Order__r.QuoteId__c=:quoteId AND Purchase_Order__r.Name=:poNumber AND Remaining_Quantity__c>0];
            System.debug('Purchase order  Line Items ===> '+POLineItems);
            if(!POLineItems.isEmpty()){
                wrap.POLineItems = POLineItems;
            }            
            return wrap;
        } catch (Exception e) {
            System.debug('Error occured ---->Line number'+e.getLineNumber()+'message------------->'+e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }
    public class PurchaseOrderNamesWrappper {
        @AuraEnabled public List<String> PONamesList{get;set;}
        @AuraEnabled public Quote rec {get; set;}
        @AuraEnabled public List<String> pendingPos{get;set;}
    }
    @AuraEnabled
    public static PurchaseOrderNamesWrappper getPurchaseOrdersNames(String quoteId){
        try {
            System.debug('quoteId================>'+quoteId);
            PurchaseOrderNamesWrappper wrap=new PurchaseOrderNamesWrappper();
            List<String> PONamesList=new List<String>();
            List<String> pendingPos=new List<String>();

            if(quoteId==null){
                return null;
            }
            List<Quote> recList = [SELECT Id, ExpirationDate FROM Quote WHERE Id =:quoteId LIMIT 1];
            if(!recList.isEmpty()){
                wrap.rec = recList[0];
            }
            List<Purchase_Order__c> POList=[SELECT Id,Name FROM Purchase_Order__c WHERE QuoteId__c =:quoteId];
            List<Purchase_Order__c> pos = [SELECT Id,Name FROM Purchase_Order__c WHERE QuoteId__c =:quoteId AND Verification_Status__c = 'Pending'];
            if(!pos.isEmpty()){
                for(Purchase_Order__c po:pos){
                    pendingPos.add(po.Name);
                }
                wrap.pendingPos = pendingPos;
            }
            System.debug('POList ===> '+pos);
            if(!POList.isEmpty()){
                for(Purchase_Order__c po:POList){
                    PONamesList.add(po.Name);
                }
            }
            wrap.PONamesList=PONamesList;
            return wrap;
        } catch (Exception e) {
            System.debug('Error occured ---->Line number'+e.getLineNumber()+'message------------->'+e.getMessage());
            throw new AuraHandledException(e.getMessage());
        }
    }
    @AuraEnabled
    public static Boolean doesOrderExistForQuote(Id quoteId) {
        List<Order> orders = [SELECT Id FROM Order WHERE QuoteId = :quoteId LIMIT 1];
        return !orders.isEmpty();
    }

    @AuraEnabled
    public static void updateQuoteAndOpportunity(Id quoteId, String poNumber, Date poDate, Date deliveryDate, Id accountId) {
        Quote quote = [SELECT Id, OpportunityId FROM Quote WHERE Id = :quoteId LIMIT 1];
        quote.PO_number__c = poNumber;
        quote.PO_date__c = poDate;
        quote.Proposed_delivery_date__c = deliveryDate;
        update quote;

     
    }

}