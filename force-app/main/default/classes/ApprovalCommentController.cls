public without sharing class ApprovalCommentController {

    public Id recordId {get;set;}
    public String actionType {get;set;}
    public String processName {get;set;}
    public String comments {get;set;}
    public Boolean isSubmitted {get;set;}
    public Boolean hasPendingApproval {get;set;}
    public String pageErrorMessage {get;set;}
    public String formErrorMessage {get;set;}   // NEW: plain-text error shown on the form itself

    public class ApprovalCommentException extends Exception {}

    public ApprovalCommentController(){
        recordId    = ApexPages.currentPage().getParameters().get('id');
        actionType  = ApexPages.currentPage().getParameters().get('action');
        processName = ApexPages.currentPage().getParameters().get('status');
        isSubmitted = false;
        hasPendingApproval = false;
        pageErrorMessage = null;
        formErrorMessage = null;

        checkPendingApproval();
    }

    private void checkPendingApproval(){
        if(recordId == null){
            pageErrorMessage = 'Invalid or missing record reference in this link.';
            return;
        }

        List<ProcessInstanceWorkitem> workItems = [
            SELECT Id,
                   ProcessInstance.TargetObjectId,
                   ProcessInstance.Status,
                   ProcessInstance.ProcessDefinition.Name,
                   ProcessInstance.ProcessDefinition.DeveloperName
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstance.TargetObjectId = :recordId
              AND ProcessInstance.Status = 'Pending'
        ];

        if(workItems.isEmpty()){
            pageErrorMessage = 'No pending approval found for this record. It may have already been actioned, or this link has expired.';
            return;
        }

        if(String.isNotBlank(processName)){
            Boolean matchFound = false;
            for(ProcessInstanceWorkitem item : workItems){
                if(item.ProcessInstance.ProcessDefinition.DeveloperName == processName){
                    matchFound = true;
                    break;
                }
            }
            if(!matchFound){
                pageErrorMessage = 'This approval request does not match the expected process, or has already been actioned.';
                return;
            }
        }

        hasPendingApproval = true;
    }

    public PageReference submitAction(){
        formErrorMessage = null;

        if(String.isBlank(comments)){
            formErrorMessage = 'Comments are mandatory.';
            return null;
        }
        try{
            processApproval(recordId, processName, actionType, comments);
            isSubmitted = true;
        }catch(Exception ex){
            formErrorMessage = ex.getMessage();
        }
        return null;
    }

    public static void processApproval(
        Id recordId,
        String processName,
        String action,
        String comments
    ){
        List<ProcessInstanceWorkitem> workItems = [
            SELECT Id,
                   ProcessInstance.TargetObjectId,
                   ProcessInstance.Status,
                   ProcessInstance.ProcessDefinition.Name,
                   ProcessInstance.ProcessDefinition.DeveloperName
            FROM ProcessInstanceWorkitem
            WHERE ProcessInstance.TargetObjectId = :recordId
              AND ProcessInstance.Status = 'Pending'
        ];

        if(workItems.isEmpty()){
            throw new ApprovalCommentException('No pending approval found for this record. It may have already been actioned, or the link has expired.');
        }

        if(String.isNotBlank(processName)){
            for(ProcessInstanceWorkitem item : workItems){
                if(item.ProcessInstance.ProcessDefinition.DeveloperName != processName){
                    throw new ApprovalCommentException('This approval request does not match the expected process.');
                }
            }
        }

        for(ProcessInstanceWorkitem item : workItems){
            Approval.ProcessWorkitemRequest req = new Approval.ProcessWorkitemRequest();
            req.setWorkitemId(item.Id);
            req.setComments(comments);

            if(action != null && action.equalsIgnoreCase('Approve')){
                req.setAction('Approve');
            }else{
                req.setAction('Reject');
            }

            Approval.ProcessResult result = Approval.process(req);

            if(!result.isSuccess()){
                if(!result.getErrors().isEmpty()){
                    throw new ApprovalCommentException(result.getErrors()[0].getMessage());
                } else {
                    throw new ApprovalCommentException('Failed to process approval request.');
                }
            }
        }
    }
}