trigger TriggerOnQuoteLineItem on QuoteLineItem (after insert,after update) {
    if(Trigger.isAfter && Trigger.isInsert){
        // System.debug('Inside TriggerOnQuoteLineItem');
        // System.debug('Trigger.newMap'+Trigger.newMap);
        // System.debug('Trigger.oldMap'+Trigger.oldMap);
        // EstimateLineItemHandler.sendApprovalBasedOnDML(Trigger.oldMap,Trigger.newMap);
        EstimateLineItemHandler.syncQuote(Trigger.new);
    }
    if(Trigger.isInsert && Trigger.isAfter){
        // EstimateLineItemHandler.sendApprovalToOpportuntiy(Trigger.newMap,Trigger.oldMap);
        EstimateLineItemHandler.syncQuote(Trigger.new);
    }
}