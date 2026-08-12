trigger TriggerOnContentDocumentLink on ContentDocumentLink (before insert) {

    if(Trigger.isBefore && Trigger.isInsert){
        ContentDocumentLinkHandler.updateVisibility(Trigger.new);
    }

}