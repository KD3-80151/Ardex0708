trigger TriggerOnCase on Case (before insert,after update,before update,after insert) {

    if (Trigger.isBefore && Trigger.isInsert) {
      //  CaseAssignmentHelper.assignQueue(Trigger.new);
    }

    if (Trigger.isAfter && Trigger.isInsert) {
        CaseAssignmentHelper.afterInsert(Trigger.new);
        CaseAssignmentHelper.assignCaseOwner(Trigger.new);
    }
    
    if (Trigger.isBefore && Trigger.isUpdate) {
       // CaseAssignmentHelper.restrictEdits(Trigger.new, Trigger.oldMap);
        CaseAssignmentHelper.caseAssignment(Trigger.new, Trigger.oldMap);
    }

    if (Trigger.isAfter && Trigger.isUpdate) {
        CaseAssignmentHelper.sendEmailsOnOwnerChange(Trigger.new, Trigger.oldMap);
    }
    
     
}