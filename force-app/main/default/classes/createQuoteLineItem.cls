public with sharing class createQuoteLineItem {
    
    @AuraEnabled(cacheable = true)
    public static List<OpportunityLineItem> getOpportunityProducts(Id opportunityId){
        System.debug('opportunityId:::>>>' + opportunityId);
        return [
            SELECT Id, Quantity, UnitPrice, Product2.Name,ProductCode, Product2Id FROM OpportunityLineItem WHERE OpportunityId = :opportunityId];
    }

    @AuraEnabled(cacheable=true)
    public static Opportunity getOpportunityAddress(Id opportunityId) {
        return [
            SELECT Id,Account.Name,Name,
                   Shipping_Address__c,
                   Shipping_Address__Street__s,
                   Shipping_Address__City__s,
                   Shipping_Address__PostalCode__s,
                   Shipping_Address__StateCode__s,
                   Shipping_Address__CountryCode__s,
                   Product_Expiration_Date__c
            FROM Opportunity
            WHERE Id = :opportunityId
            LIMIT 1
        ];
    }
    public class AddressWrapper{
        @AuraEnabled public String billingAddress;
        @AuraEnabled public String shippingAddress;
        @AuraEnabled public Opportunity opp;
    }
    @AuraEnabled(cacheable = true)
    public static AddressWrapper getOpportunityBSAddressess(Id opportunityId){
        System.debug('opportunityId:::>>>' + opportunityId);
        try {
            AddressWrapper wrap=new AddressWrapper();
            wrap.opp = getOpportunityAddress(opportunityId);
             Map<String, String> stateCodeMap = new Map<String, String>();
              Map<String, String> countryCodeMap = new Map<String, String>();
             Schema.DescribeFieldResult F = Case.Address__StateCode__s.getDescribe();
                List<Schema.PicklistEntry> P = F.getPicklistValues();
                System.debug('P2 ---> ' + P);
                for(Schema.PicklistEntry pa: P) {
                    if(!stateCodeMap.containsKey(pa.getValue())) {
                        stateCodeMap.put(pa.getValue(), pa.getLabel());
                    }
                }
                System.debug('stateMapp===>'+stateCodeMap);
             Schema.DescribeFieldResult F2 = Case.Address__CountryCode__s.getDescribe();
                List<Schema.PicklistEntry> P2 = F2.getPicklistValues();
                System.debug('P2 ---> ' + P2);
                for(Schema.PicklistEntry pp: P2) {
                    if(!countryCodeMap.containsKey(pp.getValue())) {
                        countryCodeMap.put(pp.getValue(), pp.getLabel());
                    }
                }
                System.debug('countryCodeMap===>'+countryCodeMap);
             
             Opportunity opp=[SELECT Id,Account.Name,Name,
                   Shipping_Address__c,
                   Shipping_Address__Street__s,
                   Shipping_Address__City__s,
                   Shipping_Address__PostalCode__s,
                   Shipping_Address__StateCode__s,
                   Shipping_Address__CountryCode__s,
                   Billing_Address__c,
                   Billing_Address__Street__s,
                   Billing_Address__City__s,
                   Billing_Address__PostalCode__s,
                   Billing_Address__StateCode__s,
                   Billing_Address__CountryCode__s
            FROM Opportunity
            WHERE Id = :opportunityId
            LIMIT 1];

            wrap.shippingAddress=opp.Shipping_Address__Street__s+' '+opp.Shipping_Address__City__s+' '+stateCodeMap.get(opp.Shipping_Address__StateCode__s)+' '+countryCodeMap.get(opp.Shipping_Address__CountryCode__s)+' '+opp.Shipping_Address__PostalCode__s;
            wrap.billingAddress=opp.Billing_Address__Street__s+' '+opp.Billing_Address__City__s+' '+stateCodeMap.get(opp.Billing_Address__StateCode__s)+' '+countryCodeMap.get(opp.Billing_Address__CountryCode__s)+' '+opp.Billing_Address__PostalCode__s;
            System.debug('wrap.billingAddress===>'+wrap.billingAddress);
            System.debug('wrap.shippingAddress===>'+wrap.shippingAddress);
            return wrap;
                
            } catch (Exception e) {
            throw new AuraHandledException(e.getMessage());
        }
    }
    
    @AuraEnabled
    public static String createQuoteWithQLIs(Id quoteId, List<OpportunityLineItem> selectedProducts) {
    try {
        System.debug('selectedProducts::>>>' + selectedProducts);
        Map<Id,Decimal> mapOfPidByQuantity=new Map<Id,Decimal>();
        for (OpportunityLineItem oli : selectedProducts) {
            if(oli.Id != null)
            mapOfPidByQuantity.put(oli.Id,oli.Quantity);
        } 
        Set<Id> selectedProductIds = mapOfPidByQuantity.keySet();
        System.debug('selected productIds============>'+selectedProductIds);
        if (quoteId == null) {
            throw new AuraHandledException('Quote ID is missing.');
        }

        if (selectedProductIds == null || selectedProductIds.isEmpty()) {
            throw new AuraHandledException('No products were selected to create Quote Line Items.');
        }

        Quote quote = [SELECT Id, OpportunityId, Pricebook2Id, CurrencyIsoCode, ExpirationDate,
        BillingStreet, BillingCity, BillingState, BillingStateCode, BillingCountryCode, BillingCountry, BillingPostalCode,
        ShippingStreet, ShippingCity, ShippingPostalCode, ShippingStateCode, ShippingState, ShippingCountryCode, ShippingCountry FROM Quote WHERE Id = :quoteId LIMIT 1];
        if (quote == null) {
            throw new AuraHandledException('Quote not found with ID: ' + quoteId);
        }

        Opportunity opp = [SELECT CurrencyIsoCode, StageName, Pricebook2Id, Division_Code__c, Product_Type__c, 
        Billing_Address__City__s, Billing_Address__StateCode__s, Billing_Address__PostalCode__s, Billing_Address__Street__s, Billing_Address__CountryCode__s ,
        Shipping_Address__City__s, Shipping_Address__StateCode__s, Shipping_Address__PostalCode__s, Shipping_Address__Street__s, Shipping_Address__CountryCode__s
        FROM Opportunity WHERE Id = :quote.OpportunityId LIMIT 1];
        if (opp == null) {
            throw new AuraHandledException('Opportunity not found for the Quote.');
        }

        System.debug('quoteId::>>' + quoteId);
        System.debug('selectedProductIds::>>' + selectedProductIds);
        quote.Product_Type__c = opp.Product_Type__c;
            if (quote.Pricebook2Id == null) {
                if (opp.Pricebook2Id == null) {
                    throw new AuraHandledException('Opportunity has no Pricebook assigned. Please assign a Pricebook before creating a Quote.');
                }
                quote.Pricebook2Id = opp.Pricebook2Id;
                quote.BillingStreet = opp.Billing_Address__Street__s!= null ? opp.Billing_Address__Street__s : '';
                quote.BillingStreet = opp.Billing_Address__Street__s != null ? opp.Billing_Address__Street__s : '';
                quote.BillingCity = opp.Billing_Address__City__s != null ? opp.Billing_Address__City__s : '';
                quote.BillingPostalCode = opp.Billing_Address__PostalCode__s != null ? opp.Billing_Address__PostalCode__s : '';
                quote.BillingStateCode = opp.Billing_Address__StateCode__s != null ? opp.Billing_Address__StateCode__s : '';
                quote.BillingCountryCode = opp.Billing_Address__CountryCode__s != null ? opp.Billing_Address__CountryCode__s : '';

                quote.ShippingStreet = opp.Shipping_Address__Street__s != null ? opp.Shipping_Address__Street__s : '';
                quote.ShippingCity = opp.Shipping_Address__City__s != null ? opp.Shipping_Address__City__s : '';
                quote.ShippingPostalCode = opp.Shipping_Address__PostalCode__s != null ? opp.Shipping_Address__PostalCode__s : '';
                quote.ShippingStateCode = opp.Shipping_Address__StateCode__s != null ? opp.Shipping_Address__StateCode__s : '';
                quote.ShippingCountryCode = opp.Shipping_Address__CountryCode__s != null ? opp.Shipping_Address__CountryCode__s : '';
                System.debug('quote.BillingCountry::>>' + quote.BillingCountry);
                System.debug('opp.Billing_Address__CountryCode__s::>>' + opp.Billing_Address__CountryCode__s);

                update quote;
            }
            else{
                quote.BillingStreet = opp.Billing_Address__Street__s != null ? opp.Billing_Address__Street__s : '';
                quote.BillingCity = opp.Billing_Address__City__s != null ? opp.Billing_Address__City__s : '';
                quote.BillingPostalCode = opp.Billing_Address__PostalCode__s != null ? opp.Billing_Address__PostalCode__s : '';
                quote.BillingStateCode = opp.Billing_Address__StateCode__s != null ? opp.Billing_Address__StateCode__s : '';
                quote.BillingCountryCode = opp.Billing_Address__CountryCode__s != null ? opp.Billing_Address__CountryCode__s : '';

                quote.ShippingStreet = opp.Shipping_Address__Street__s != null ? opp.Shipping_Address__Street__s : '';
                quote.ShippingCity = opp.Shipping_Address__City__s != null ? opp.Shipping_Address__City__s : '';
                quote.ShippingPostalCode = opp.Shipping_Address__PostalCode__s != null ? opp.Shipping_Address__PostalCode__s : '';
                quote.ShippingStateCode = opp.Shipping_Address__StateCode__s != null ? opp.Shipping_Address__StateCode__s : '';
                quote.ShippingCountryCode = opp.Shipping_Address__CountryCode__s != null ? opp.Shipping_Address__CountryCode__s : '';
                System.debug('Inelse_quote.BillingCountry::>>' + quote.BillingCountry);
                System.debug('Inelse_opp.Billing_Address__CountryCode__s::>>' + opp.Billing_Address__CountryCode__s);

                update quote;
            }
            List<Quote> qs = [SELECT Id,Opportunity.StageName,OpportunityId FROM Quote WHERE OpportunityId = :opp.Id  ];
            opp.StageName = 'Quote';
            if(qs.size()==1){
                opp.Hide_Buttons__c = true;
                update opp;
            }else{
                if(qs[0].Opportunity.StageName !='Quote'){
                    update opp;
                }
            }


            String currency1 = opp.CurrencyIsoCode != null ? opp.CurrencyIsoCode : UserInfo.getDefaultCurrency();
            System.debug('Currency for matching PBEs: ' + currency1);

            List<OpportunityLineItem> oliList = [
                SELECT Id, Product2Id, Quantity, UnitPrice FROM OpportunityLineItem 
                WHERE Id IN :selectedProductIds
            ];
            if (oliList.isEmpty()) {
                throw new AuraHandledException('No Opportunity Line Items found for the selected products.');
            }

            Set<Id> productIds = new Set<Id>();
            for (OpportunityLineItem oli : oliList) {
                if (oli.Product2Id != null) {
                    productIds.add(oli.Product2Id);
                }
            }

            if (productIds.isEmpty()) {
                throw new AuraHandledException('None of the selected Opportunity Line Items have valid products.');
            }

            Map<Id, Id> productToPbeMap = new Map<Id, Id>();
            List<PricebookEntry> pbes = [
                SELECT Id, Product2Id FROM PricebookEntry WHERE Product2Id IN :productIds 
                AND Pricebook2Id = :quote.Pricebook2Id 
                AND CurrencyIsoCode = :currency1
            ];
            Map<Id,Product2> productMap=new Map<Id,Product2>([SELECT Id,Name,Tax__c FROM Product2 WHERE Id IN:productIds]);
            System.debug('product map============>'+productMap);
            List<Warehouse_Inventory__c> wareInvList=[SELECT Id,Name,Product__c,Product_Name__c,Warehouse_Master__c,Warehouse_Master__r.Address__StateCode__s FROM Warehouse_Inventory__c WHERE Warehouse_Master__r.Address__StateCode__s='KA' AND Product__c IN:productIds];
            Map<String,Warehouse_Inventory__c> pdtIdBywareInvMap=new Map<String,Warehouse_Inventory__c>();
            for(Warehouse_Inventory__c wareInv:wareInvList){
                if(!(pdtIdBywareInvMap.containsKey(wareInv.Product__c))){
                    pdtIdBywareInvMap.put(wareInv.Product__c,wareInv);                  
                }
            }
            System.debug('product id by ware inv map============>'+pdtIdBywareInvMap.size());
            System.debug('product id by ware inv map============>'+pdtIdBywareInvMap);
            String prdtsName;

            for (PricebookEntry pbe : pbes) {
                if (pbe.Product2Id != null) {
                    productToPbeMap.put(pbe.Product2Id, pbe.Id);
                }
            }

            if (productToPbeMap.isEmpty()) {
                throw new AuraHandledException('No Pricebook Entries found matching the selected products and quote pricebook.');
            }

            List<QuoteLineItem> qliList = new List<QuoteLineItem>();
            for (OpportunityLineItem oli : oliList) {
                Id pbeId = productToPbeMap.get(oli.Product2Id);
                if (pbeId != null) {
                    Warehouse_Inventory__c wareInvCurr=pdtIdBywareInvMap.get(oli.Product2Id);
                    Decimal CGST;
                    Decimal IGST;
                    Decimal cgstAmount;
                    Decimal igstAmount;
                    if(wareInvCurr!=null){
                        if(quote.ShippingStateCode==wareInvCurr.Warehouse_Master__r.Address__StateCode__s ){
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
                        qliList.add(new QuoteLineItem(
                            QuoteId = quote.Id,
                            Product2Id = oli.Product2Id,
                            Quantity = mapOfPidByQuantity.get(oli.Id),
                            UnitPrice = oli.UnitPrice,
                            PricebookEntryId = pbeId,
                            Source_Warehouse__c =wareInvCurr!=null?wareInvCurr.Warehouse_Master__c:null,
                            CGST__c=CGST,
                            SGST__c=CGST,
                            IGST__c=IGST,
                            CGST_Amount__c = (cgstAmount * (oli.Quantity != null ? oli.Quantity : 0)).setScale(2),
                            SGST_Amount__c =(cgstAmount * (oli.Quantity != null ? oli.Quantity : 0)).setScale(2),
                            IGST_Amount__c=(igstAmount * (oli.Quantity != null ? oli.Quantity : 0)).setScale(2)
                        ));
                    }
                    else{
                        prdtsName=prdtsName!=null?prdtsName+productMap.get(oli.Product2Id).Name+' ,':productMap.get(oli.Product2Id).Name+' ,';
                    }
                } else {
                    System.debug('No PricebookEntry found for Product: ' + oli.Product2Id + ' in Pricebook: ' + quote.Pricebook2Id);
                }
            }
            System.debug('The Products ' + prdtsName + 'Does Not Have WareHouse Resource');
            if (qliList.isEmpty()) {
                throw new AuraHandledException('Could not create any Quote Line Items. Please check product-to-pricebook matching.');
            }

            insert qliList;
        //     if (quote.ExpirationDate != null) {
        //     Date sixMonthsFromNow = System.today().addMonths(6);
        //     if (quote.ExpirationDate > sixMonthsFromNow) {
        //         EstimateApprovalHandler.submitForApproval(new List<Id>{quoteId});
        //     }
        // }
            return 'Success';

        } catch (Exception e) {
            System.debug('Error: ' + e.getMessage() + ' at line: ' + e.getLineNumber());
            throw new AuraHandledException('Quote Line Item creation failed: ' + e.getMessage());
        }
    }

    @AuraEnabled(cacheable=false)
    public static Boolean checkTenderAndDocs(String opportunityId) {
        System.debug('opportunityId ---> ' + opportunityId);
        List<Opportunity> oppList = [SELECT Id, Tender_Upload__c FROM Opportunity WHERE Id = :opportunityId LIMIT 1 ];
        if (oppList.isEmpty()) {
            return true; 
        }
        System.debug('oppList ---> ' + oppList);
        Opportunity opp = oppList[0];
         String tenderValue = opp.Tender_Upload__c == null ? '' : opp.Tender_Upload__c.trim();
         System.debug('tenderValue ---> ' + tenderValue);

        if (tenderValue == '' || tenderValue.equalsIgnoreCase('No')) {
            return true;
        }
            List<Sub_Document__c> files = [SELECT Id,Document__r.Opportunity__c FROM Sub_Document__c WHERE Document__r.Opportunity__c = :opportunityId AND Document__r.Name ='Tender Document' LIMIT 1];
            System.debug('files ---> ' + files);
            System.debug('files.isEmpty() ---> ' + files.isEmpty());
            System.debug('files.size() ---> ' + files.size());
            return !files.isEmpty();
    }
}