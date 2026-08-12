public class UpdateSalesIndentController {

    @AuraEnabled
    public static void updateOrderAndOpportunity(Id recordId) {
        System.debug('recordId ==> ' + recordId);

        Order ord = [
            SELECT Id, OpportunityId, Delivery_Date_Time__c
            FROM Order
            WHERE Id = :recordId
            LIMIT 1
        ];

        List<Opportunity> oppsToUpdate = new List<Opportunity>();
        List<Order> ordersToUpdate = new List<Order>();

        if (ord.OpportunityId != null) {
            oppsToUpdate.add(new Opportunity(
                Id = ord.OpportunityId,
                StageName = 'Order'
            ));
        }

        ord.Delivery_Date_Time__c = System.now();
        ordersToUpdate.add(ord);

        System.debug('oppsToUpdate ==> ' + oppsToUpdate);
        System.debug('ordersToUpdate ==> ' + ordersToUpdate);

        if (!oppsToUpdate.isEmpty()) {
            update oppsToUpdate;
        }
        if (!ordersToUpdate.isEmpty()) {
            update ordersToUpdate;
        }
    }
}