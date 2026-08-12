public class CPAccountApprovalHandler {

    public class AccountInput {
        @InvocableVariable(required=true)
        public Id accountId;
        
        @InvocableVariable(required=true)
        public String role;   // Current role (SCM, CH, RH, etc.)
    }

    public class ApprovalResult {
        @InvocableVariable
        public String message;
    }

    @InvocableMethod(label='Submit CP Account for Approval' description='Submits CP Account record for approval dynamically')
    public static List<ApprovalResult> submitForApproval(List<AccountInput> requests) {
        List<ApprovalResult> results = new List<ApprovalResult>();

        // Fixed approval sequence
        List<String> approvalOrder = new List<String>{
            'Solution Consultant Manager',
            'Cluster Head',
            'Regional Head',
            'Divisional Head',
            'Finance'
        };

        for (AccountInput req : requests) {
            ApprovalResult res = new ApprovalResult();

            try {
                // 🔹 Fetch Account
                Account acc = [
                    SELECT Id, OwnerId, Owner.UserRoleId, Next_Approver__c,SCM_Approver__c,CH_Approver__c,RH_Approver__c,DH_Approver__c,Finance_Approver__c
                    FROM Account
                    WHERE Id = :req.accountId
                    LIMIT 1
                ];

                // 🔹 Current approver
                Id currentApproverId = AccountApprovalHandler.getBusinessHeadApproverId(acc.Owner.UserRoleId, req.role);
                acc.CH_Approver__c = AccountApprovalHandler.getBusinessHeadApproverId(acc.Owner.UserRoleId, 'Cluster Head');
                acc.RH_Approver__c = AccountApprovalHandler.getBusinessHeadApproverId(acc.Owner.UserRoleId, 'Regional Head');
                acc.DH_Approver__c = AccountApprovalHandler.getBusinessHeadApproverId(acc.Owner.UserRoleId, 'Divisional Head');
               acc.Finance_Approver__c = GetUsersByRoleCriteria.getBranchAccountantHead();

              

                // 🔹 Find next role and approver
                String nextRole = getNextRole(req.role, approvalOrder);
                Id nextApproverId = (nextRole != null) 
                    ? AccountApprovalHandler.getBusinessHeadApproverId(acc.Owner.UserRoleId, nextRole) 
                    : null;

                System.debug('nextRole => ' + nextRole);
                System.debug('nextApproverId => ' + nextApproverId);
                System.debug('req.role => ' + req.role);
                if (req.role == 'Solution Consultant Manager') {
                    // 🔹 First submission → Fire approval process
                    Approval.ProcessSubmitRequest submitReq = new Approval.ProcessSubmitRequest();
                    submitReq.setObjectId(acc.Id);
                    submitReq.setSubmitterId(UserInfo.getUserId());
                    submitReq.setProcessDefinitionNameOrId('Channel_Partner_Approval2');
        System.debug('currentApproverId==>'+currentApproverId);
                    if (currentApproverId != null) {
                        System.debug('currentApproverId==>'+currentApproverId);
                        submitReq.setNextApproverIds(new Id[] { currentApproverId });
                    } else {
                        throw new AuraHandledException('No approver found for role: ' + req.role);
                    }

                    Approval.ProcessResult result = Approval.process(submitReq);

                    if (result.isSuccess()) {
                        // Store next approver for CH
                        if (nextApproverId != null) {
                            acc.Next_Approver__c = nextApproverId;
                            acc.Engagement_Status__c = 'Proposed for Appointment';//Lakshmi - new change for channel partner acc approval,only this line
                            update acc;
                        }
                        res.message = 'Approval Submitted Successfully.';
                        AccountApprovalHandler.sendApprovalEmail(acc.Id, currentApproverId ,'Channel_Partner_Approval2');
                    } else {
                        res.message = 'Approval failed: ' + result.getErrors();
                    }

                } else {
                    // 🔹 From second step onwards → only update next approver
                    if (nextApproverId != null) {
                        acc.Next_Approver__c = nextApproverId;
                        update acc;
                        res.message = 'Next approver updated for Account ' + req.accountId +
                                      ', current role: ' + req.role +
                                      ', next approver set: ' + nextRole;
                    } else {
                        res.message = 'No further approver for Account ' + req.accountId +
                                      ', current role: ' + req.role;
                    }
                }

            } catch (Exception ex) {
                res.message = 'Error: ' + ex.getMessage();
            }

            results.add(res);
        }

        return results;
    }

    // 🔹 Utility: get next role in sequence
    public static String getNextRole(String currentRole, List<String> order) {
        Integer idx = order.indexOf(currentRole);
        if (idx >= 0 && idx < order.size() - 1) {
            return order[idx + 1];
        }
        return null;
    }
}