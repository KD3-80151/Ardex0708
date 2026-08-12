trigger triggerOnCampaign on Campaign (after insert) {
    if(trigger.isInsert && trigger.isAfter){
        Id campaignId = Trigger.new[0].Id;
        leadFormController.generateAndAttachQRCode(campaignId);
    }
}