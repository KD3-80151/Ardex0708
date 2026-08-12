trigger TriggerOnInvoice on Invoice__c (after insert) {
    if(Trigger.isInsert && Trigger.isAfter){
        InvoiceHandler.updateAchievedAmount(Trigger.newMap);
    }
}