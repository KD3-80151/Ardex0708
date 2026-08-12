public with sharing class GenerateQuoteDocController {
    @AuraEnabled(cacheable=true)
    public static List<QuoteLineItem> getQuoteLineItems(Id quoteId) {
        return [SELECT Id, Quantity, UnitPrice, Product2.Name, Quote.CurrencyIsoCode, CGST__c, CGST_Amount__c, SGST__c, SGST_Amount__c, IGST__c, IGST_Amount__c FROM QuoteLineItem where QuoteId = :quoteId];
    }

    public class DocumentLineItemInput {
        @AuraEnabled public String productName { get; set; }
        @AuraEnabled public Decimal quantity { get; set; }
        @AuraEnabled public Decimal amount { get; set; }
        @AuraEnabled public Decimal cgst { get; set; }
        @AuraEnabled public Decimal sgst { get; set; }
        @AuraEnabled public Decimal igst { get; set; }
        @AuraEnabled public Decimal cgstAmount { get; set; }
        @AuraEnabled public Decimal sgstAmount { get; set; }
        @AuraEnabled public Decimal igstAmount { get; set; }
    }

    @AuraEnabled
    public static void generateEstimateDocument(Id quoteId, String currencyIsoCode, List<DocumentLineItemInput> selectedItems) {
        
        List<Estimate_Document__c> existingDocs = [select Id,Quote__c,Quote__r.Opportunity.Billing_Address__c,Quote__r.Opportunity.Shipping_Address__c,Quote__r.OpportunityId, Version__c from Estimate_Document__c where Quote__c = :quoteId ORDER BY CreatedDate DESC Limit 1];

        List<Quote> quote = [SELECT Id, OpportunityId, Opportunity.Division_Code__c, Name FROm Quote WHERE Id = : quoteId LIMIT 1];

        Opportunity opp = [
    SELECT Billing_Address__Street__s , Billing_Address__City__s , Billing_Address__StateCode__s , Billing_Address__PostalCode__s , Billing_Address__CountryCode__s ,
           Shipping_Address__Street__s , Shipping_Address__City__s, Shipping_Address__StateCode__s , Shipping_Address__PostalCode__s , Shipping_Address__CountryCode__s ,
           Division_Code__c
    FROM Opportunity
    WHERE Id =: quote[0].OpportunityId
];
        Date today = Date.today();
        Integer versionNumber = 1;
        if(existingDocs.size() > 0){
            versionNumber = Integer.valueOf(existingDocs[0].Version__c.substring(1)) + 1;
        }
        String versionString = 'V' + String.valueOf(versionNumber);
        String uniqueId = 'EST/' + today.year() + '/' + today.month() + '/' + opp.Division_Code__c + '/' + versionNumber;

        Estimate_Document__c estimateDoc = new Estimate_Document__c(
            Name = uniqueId,
            Quote__c = quoteId,
            CurrencyIsoCode = currencyIsoCode,
            Version__c = versionString,

            Sold_to__Street__s      = opp.Billing_Address__Street__s ,
    Sold_to__City__s       = opp.Billing_Address__City__s ,
    Sold_to__StateCode__s       = opp.Billing_Address__StateCode__s ,
    Sold_to__PostalCode__s = opp.Billing_Address__PostalCode__s ,
    Sold_to__CountryCode__s     = opp.Billing_Address__CountryCode__s ,

    // Ship-to address
    Ship_to__Street__s      = opp.Shipping_Address__Street__s ,
    Ship_to__City__s       = opp.Shipping_Address__City__s ,
    Ship_to__StateCode__s       = opp.Shipping_Address__StateCode__s ,
    Ship_to__PostalCode__s = opp.Shipping_Address__PostalCode__s ,
    Ship_to__CountryCode__s    = opp.Shipping_Address__CountryCode__s 
            
        );
        insert estimateDoc;

        DocumentLineItemInput dli = new DocumentLineItemInput();

        List<Document_Line_Item__c> lineItems = new List<Document_Line_Item__c>();
        for (DocumentLineItemInput item : selectedItems) {
            lineItems.add(new Document_Line_Item__c(
                Estimate_Document__c = estimateDoc.Id,
                CGST__c = item.cgst,
                SGST__c = item.sgst,
                IGST__c = item.igst,
                CGST_Amount__c = item.cgstAmount,
                SGST_Amount__c = item.sgstAmount,
                IGST_Amount__c = item.igstAmount,
                Product__c = item.productName,
                Quantity__c = item.quantity,
                Amount__c = item.amount
            ));
        }

        System.debug('selectedItems ===> '+selectedItems);
        System.debug('lineItems ===> '+lineItems);

        insert lineItems;

        if(quoteId != null){
            Quote qt = new Quote();
            qt.Id = quoteId;
            qt.Status = 'In Review';
            update qt;
        }
    }
}