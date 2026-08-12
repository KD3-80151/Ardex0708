public without sharing class QuoteTriggerHandler {
    public static void updateQuoteId(List<Quote> newRecords) {
        System.debug('newRecords ---> ' + newRecords);
        try{
            if(!newRecords.isEmpty()){
                Set<String> oppIds = new Set<String>();
                Map<String, String> oppXDivisionCode = new Map<String, String>();
                for(Quote eachQuote : newRecords) {
                    oppIds.add(eachQuote.OpportunityId);
                }
                if(!oppIds.isEmpty()){
                    List<Opportunity> oppList = [SELECT Id, Name, Division_Code__c FROM Opportunity WHERE Id IN :oppIds];
                    for(Opportunity eachOpp : oppList) {
                        if(!oppXDivisionCode.containsKey(eachOpp.Id)){
                            oppXDivisionCode.put(eachOpp.Id, eachOpp.Division_Code__c);
                        }
                    }
                    List<Quote> quoteList = [SELECT Id, Name, OpportunityId, Opportunity.Division_Code__c, CreatedDate FROM Quote WHERE OpportunityId IN :oppIds ORDER BY CreatedDate DESC];
                    Map<String, List<Quote>> oppToQuoteMap = new Map<String, List<Quote>>();
                    for(Quote eachQuote : quoteList) {
                        if(oppToQuoteMap.containsKey(eachQuote.OpportunityId)) {
                            oppToQuoteMap.get(eachQuote.OpportunityId).add(eachQuote);
                        } else {
                            oppToQuoteMap.put(eachQuote.OpportunityId, new List<Quote>{eachQuote});
                        }
                    }
                    for(Quote eachQuote : newRecords) {
                        String serialNo = '1';
                        Date today = System.today();
                        if(oppToQuoteMap.containsKey(eachQuote.OpportunityId)) {
                            String lastSerialNo = oppToQuoteMap.get(eachQuote.OpportunityId)[0].Name;
                            if(lastSerialNo  != null && lastSerialNo.contains('/')) {
                                serialNo = String.valueOf(Integer.valueOf(oppToQuoteMap.get(eachQuote.OpportunityId)[0].Name.split('/')[4]) + 1);
                                eachQuote.Name = 'QUT/' + today.year() + '/' + today.month() + '/' + oppXDivisionCode.get(eachQuote.OpportunityId) + '/' + serialNo;
                            }
                            else {
                                eachQuote.Name = 'QUT/' + today.year() + '/' + today.month() + '/' + oppXDivisionCode.get(eachQuote.OpportunityId) + '/' + serialNo;
                            }
                        }
                        else {
                            eachQuote.Name = 'QUT/' + today.year() + '/' + today.month() + '/' + oppXDivisionCode.get(eachQuote.OpportunityId) + '/' + serialNo;
                        }
                    }
                } else System.debug('No related Opportunity to the quote records found');
            } else System.debug('No quote records found');
        } catch (Exception e) {
            System.debug('Exception while updating Quote Name ' + e.getLineNumber() + ' ' + e.getMessage());
        }
    }

    public static void syncOpp(List<Quote> newRecords, Map<Id, Quote> oldMap) {
        if(newRecords.isEmpty()) {
            System.debug('No records to work on!');
            return;
        }
        try {
            Set<Id> syncedQuoteIds = new Set<Id>();
            for(Quote qut : newRecords) {
                if(qut.Synced__c == true && oldMap.get(qut.Id).Synced__c == false) {
                    syncedQuoteIds.add(qut.Id);
                }
            }
            if(!syncedQuoteIds.isEmpty()) {
                UtilityClass.syncOpportunityProductsWithQuotes(syncedQuoteIds);
            }
        }catch(Exception e) {
            System.debug('Error while syncing quote ===> ' + e.getMessage() + ' at Line ===> ' + e.getLineNumber());
        }
    }
    
    public static void updateHideButtonsOnOpportunity(List<Quote> newEstimatesList) {
    try {
        //  System.debug('New Estimates List: ' + newEstimatesList);
        // if (!newEstimatesList.isEmpty()) {  
        //     System.debug('New Estimates List: ' + newEstimatesList);
        //     Set<Id> oppIdSet = new Set<Id>();

        //     for (Quote q : newEstimatesList) {
        //         if (q.OpportunityId != null) {
        //             oppIdSet.add(q.OpportunityId);
        //         }
        //     }

        //     System.debug('Collected Opportunity Ids: ' + oppIdSet);

        //     if (!oppIdSet.isEmpty()) {
        //         List<AggregateResult> results = [
        //             SELECT OpportunityId, COUNT(Id) estimateCount
        //             FROM Quote 
        //             WHERE OpportunityId IN :oppIdSet
        //             GROUP BY OpportunityId
        //         ];

        //         Set<Id> oppsToUpdate = new Set<Id>();
        //         for (AggregateResult ar : results) {
        //             Id oppId = (Id) ar.get('OpportunityId');
        //             Integer estCount = (Integer) ar.get('estimateCount');
        //             if (estCount == 1) {
        //                 oppsToUpdate.add(oppId);
        //             }
        //         }

        //         if (!oppsToUpdate.isEmpty()) {
        //             List<Opportunity> oppToUpdate = [
        //                 SELECT Id, Hide_Buttons__c 
        //                 FROM Opportunity 
        //                 WHERE Id IN :oppsToUpdate AND Hide_Buttons__c != true
        //             ];

        //             for (Opportunity opp : oppToUpdate) {
        //                 opp.Hide_Buttons__c = true;
        //             }

        //             update oppToUpdate;
        //             System.debug('Updated Opportunities: ' + oppToUpdate);
        //         }
        //     }
        // }
    } catch (Exception e) {
        System.debug('Error while updating Hide_Buttons__c: ' + e.getMessage() + ' at line ' + e.getLineNumber());
    }
}
}