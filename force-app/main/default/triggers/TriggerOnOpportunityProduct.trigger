trigger TriggerOnOpportunityProduct on OpportunityLineItem (after insert,after update) {
    // if(Trigger.isInsert && Trigger.isAfter){
    //     OpportunityProductHandler.sendApprovalToOpportuntiy(Trigger.newMap);
    // }
    if(Trigger.isInsert && Trigger.isAfter){
        // OpportunityProductHandler.updatePricingOnOpp(Trigger.newMap);
        OpportunityProductHandler.updateOpportunityStage(Trigger.new);
        // 1. Get all Opportunity IDs from the new products
        // Set<Id> oppIds = new Set<Id>();
        // for (OpportunityLineItem oli : Trigger.newMap.values()) {
        //     if (oli.OpportunityId != null) {
        //         oppIds.add(oli.OpportunityId);
        //     }
        // }

        // if (!oppIds.isEmpty()) {
        //     // 2. Find all *other* products on these Opps
        //     Map<Id, OpportunityLineItem> existingOlis = new Map<Id, OpportunityLineItem>([
        //         SELECT Id, OpportunityId 
        //         FROM OpportunityLineItem 
        //         WHERE OpportunityId IN :oppIds 
        //         AND Id NOT IN :Trigger.newMap.keySet() // Exclude the ones being inserted
        //     ]);

        //     // 3. Find which Opps already have products
        //     Set<Id> oppsWithExistingProducts = new Set<Id>();
        //     for (OpportunityLineItem existingOli : existingOlis.values()) {
        //         oppsWithExistingProducts.add(existingOli.OpportunityId);
        //     }

        //     // 4. Create a new map to pass to the handler,
        //     //    containing *only* the new products for those Opps
        //     Map<Id, OpportunityLineItem> olisForApproval = new Map<Id, OpportunityLineItem>();
        //     for (OpportunityLineItem newOli : Trigger.newMap.values()) {
        //         if (oppsWithExistingProducts.contains(newOli.OpportunityId)) {
        //             olisForApproval.put(newOli.Id, newOli);
        //         }
        //     }

        //     // 5. Only call the handler if this new map is not empty
        //     if (!olisForApproval.isEmpty()) {
        //         OpportunityProductHandler.sendApprovalToOpportuntiy(olisForApproval);
        //     }
        // }
    }
    if(Trigger.isUpdate && Trigger.isAfter){
        // OpportunityProductHandler.sendApprovalToOpportuntiyOnUpdate(Trigger.oldMap,Trigger.newMap);
    }
}