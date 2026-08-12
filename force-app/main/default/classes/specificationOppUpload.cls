public without sharing class specificationOppUpload {
    
    @AuraEnabled
    public static void updateProposalUpload(String oppId){
        try {
            if(String.isNotBlank(oppId)){
                List<Opportunity> oppList = [SELECT Id, Proposal_Uploaded__c, StageName FROM Opportunity WHERE Id = :oppId LIMIT 1];
                if(!oppList.isEmpty()) {
                    Opportunity opp = new Opportunity();
                    opp.Id = oppId;
                    opp.Proposal_Uploaded__c = true;
                    // opp.StageName = oppList[0].StageName == 'Proposal Preparation' ? 'Proposal Submission' : oppList[0].StageName;
                    update opp;
                }
            }
        } catch (Exception e) {
            System.debug('Error in updating Proposal_Uploaded__c field on Opportunity');
        }
    }

    @AuraEnabled
    public static void updateSpecificationStage(String oppId){
        system.debug(' oppId 123' + oppId);
        try {
            if(String.isNotBlank(oppId)){
                List<Opportunity> oppList = [SELECT Id, StageName FROM Opportunity WHERE Id = :oppId LIMIT 1];
                if(!oppList.isEmpty() && oppList[0].StageName != 'Tender Received') {
                    Opportunity opp = new Opportunity();
                    opp.Id = oppId;
                    opp.StageName = oppList[0].StageName = 'Tender Received';
                    update opp;
                }
            }
        } catch (Exception e) {
            System.debug('Error in updating Proposal_Uploaded__c field on Opportunity');
        }
    }
}