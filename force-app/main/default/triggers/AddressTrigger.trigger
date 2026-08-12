trigger AddressTrigger on Address__c (before insert) {
    if (Trigger.isBefore && Trigger.isInsert) {
        AddressHandler.generateShippingAddress(Trigger.new);
    }
}