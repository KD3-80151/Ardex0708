/**
* @File Name : ForceCloseOpportunityController.cls
* @Description :
* @Author :
* @Last Modified By :
* @Last Modified On : October 29, 2025
* @Modification Log :
*==============================================================================
* Ver | Date | Author | Modification
*==============================================================================
* 1.0 | October 29, 2025 |   | Initial Version
**/

public with sharing class ForceCloseOpportunityController {
    
    // Wrapper class for quote line item data
    public class QuoteLineItemWrapper {
        @AuraEnabled
        public String id { get; set; }
        @AuraEnabled
        public String productName { get; set; }
        @AuraEnabled
        public Decimal oppProductQuantity { get; set; }
        @AuraEnabled
        public Decimal estimateQuantity { get; set; }
        @AuraEnabled
        public Decimal orderedQuantity { get; set; }
        @AuraEnabled
        public Decimal remainingQuantity { get; set; }
    }
    
    // Get quote line items with related data
    @AuraEnabled(cacheable=true)
    public static List<QuoteLineItemWrapper> getQuoteLineItems(String quoteId) {
        List<QuoteLineItemWrapper> wrapperList = new List<QuoteLineItemWrapper>();

        try {
            if (String.isBlank(quoteId)) {
                throw new AuraHandledException('Quote Id is required.');
            }

            // 🔹 Step 1: Fetch Quote Line Items with Opportunity reference
            List<QuoteLineItem> lineItems = [
                SELECT 
                    Id,
                    Product2Id,
                    Product2.Name,
                    PricebookEntry.Product2Id,
                    PricebookEntry.Product2.Name,
                    Quantity,
                    Consumed_Quantity__c,
                    Remaining_Quantity__c,
                    Quote.OpportunityId
                FROM QuoteLineItem 
                WHERE QuoteId = :quoteId
                AND Quote.OpportunityId != null
            ];

            if (lineItems.isEmpty()) {
                return wrapperList;
            }

            // 🔹 Step 2: Identify parent Opportunity and Product IDs
            Id opportunityId;
            Set<Id> productIds = new Set<Id>();

            for (QuoteLineItem qli : lineItems) {
                if (qli.Quote != null && qli.Quote.OpportunityId != null) {
                    opportunityId = qli.Quote.OpportunityId;
                }
                if (qli.Product2Id != null) {
                    productIds.add(qli.Product2Id);
                } else if (qli.PricebookEntry?.Product2Id != null) {
                    productIds.add(qli.PricebookEntry.Product2Id);
                }
            }

            // 🔹 Step 3: Fetch existing Opp Line Items for those products
            Map<Id, Decimal> productToOppQtyMap = new Map<Id, Decimal>();
            if (opportunityId != null && !productIds.isEmpty()) {
                for (OpportunityLineItem oli : [
                    SELECT Id, Product2Id, Quantity, Initial_Quantity__c
                    FROM OpportunityLineItem
                    WHERE OpportunityId = :opportunityId
                    AND Product2Id IN :productIds
                ]) {
                    productToOppQtyMap.put(oli.Product2Id, oli.Initial_Quantity__c);
                }
            }

            // 🔹 Step 4: Build wrapper list
            for (QuoteLineItem item : lineItems) {
                QuoteLineItemWrapper wrapper = new QuoteLineItemWrapper();
                wrapper.id = item.Id;

                // Prefer direct Product2 name; fallback to PricebookEntry
                wrapper.productName = (item.Product2 != null && String.isNotBlank(item.Product2.Name))
                    ? item.Product2.Name
                    : (item.PricebookEntry?.Product2?.Name);

                // Match Opportunity Line Item quantity by Product2Id
                Id prodId = item.Product2Id != null ? item.Product2Id : item.PricebookEntry?.Product2Id;
                wrapper.oppProductQuantity = productToOppQtyMap.containsKey(prodId)
                    ? productToOppQtyMap.get(prodId)
                    : 0;

                // Quote-specific quantities
                wrapper.estimateQuantity = item.Quantity;
                wrapper.orderedQuantity = item.Consumed_Quantity__c != null ? item.Consumed_Quantity__c : 0;
                wrapper.remainingQuantity = item.Remaining_Quantity__c != null ? item.Remaining_Quantity__c : 0;

                wrapperList.add(wrapper);
            }

        } catch (Exception e) {
            throw new AuraHandledException('Error retrieving quote line items: ' + e.getMessage());
        }

        return wrapperList;
    }
    
    // Update opportunity with total remaining quantity
    @AuraEnabled
    public static String updateOpportunity(String quoteId, Decimal totalRemainingQuantity) {
        try {
            // Get the quote to find related opportunity
            Quote relatedQuote = [
                SELECT OpportunityId 
                FROM Quote 
                WHERE Id = :quoteId 
                LIMIT 1
            ];
            
            if (relatedQuote.OpportunityId == null) {
                throw new AuraHandledException('No related opportunity found for this quote.');
            }
            
            // Update opportunity - replace with your actual custom field
            Opportunity oppToUpdate = new Opportunity(
                Id = relatedQuote.OpportunityId,
                // Replace with your custom field API name
                Force_Closed_Remaining_Qty__c = totalRemainingQuantity,
                StageName = 'Closed Won'
            );
            
            update oppToUpdate;
            
            return 'Success';
            
        } catch (Exception e) {
            throw new AuraHandledException('Error updating opportunity: ' + e.getMessage());
        }
    }
}