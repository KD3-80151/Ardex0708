@isTest
public class AccountHandlerTest {

    @isTest(SeeAllData=true)
    static void testRejectedFlow() {
        Account acc = new Account(
            Name = 'Test Account',
            Division_Code_Approval_Status__c = 'Pending'
        );
        insert acc;

        Approval.ProcessSubmitRequest req = new Approval.ProcessSubmitRequest();
        req.setObjectId(acc.Id);
        req.setSubmitterId(UserInfo.getUserId());
        req.setProcessDefinitionNameOrId('Division_Code_Approval');
        req.setSkipEntryCriteria(true);
        req.setNextApproverIds(new Id[]{ UserInfo.getUserId() });
        Approval.process(req);

        ProcessInstanceWorkitem workItem = [
            SELECT Id FROM ProcessInstanceWorkitem
            WHERE ProcessInstance.TargetObjectId = :acc.Id
            LIMIT 1
        ];

        Approval.ProcessWorkitemRequest rejectReq = new Approval.ProcessWorkitemRequest();
        rejectReq.setWorkitemId(workItem.Id);
        rejectReq.setAction('Reject');
        rejectReq.setComments('Rejected for testing');
        Approval.process(rejectReq);

        Account oldAcc = acc.clone(false, true, false, false);
        oldAcc.Division_Code_Approval_Status__c = 'Pending';
        acc.Division_Code_Approval_Status__c = 'Rejected';
        update acc;

        Map<Id, Account> oldMap = new Map<Id, Account>{ acc.Id => oldAcc };

        Test.startTest();
        AccountHandler.handleAfterUpdate(
            new List<Account>{ acc },
            oldMap
        );
        Test.stopTest();

        Account updatedAcc = [
            SELECT Division_Code_Approval_Reject_Reason__c
            FROM Account
            WHERE Id = :acc.Id
        ];
    }

    @isTest
    static void testNoRejectedStatus() {
        Account acc = new Account(
            Name = 'Normal Account',
            Division_Code_Approval_Status__c = 'Pending'
        );
        insert acc;

        Account oldAcc = acc.clone(false, true, false, false);
        oldAcc.Division_Code_Approval_Status__c = 'Pending';
        acc.Division_Code_Approval_Status__c = 'Approved';
        update acc;

        Map<Id, Account> oldMap = new Map<Id, Account>{ acc.Id => oldAcc };

        Test.startTest();
        AccountHandler.handleAfterUpdate(new List<Account>{ acc }, oldMap);
        Test.stopTest();

        Account result = [SELECT Division_Code_Approval_Reject_Reason__c FROM Account WHERE Id = :acc.Id];
    }

    @isTest
    static void testEmptyInputList() {
        Test.startTest();
        AccountHandler.handleAfterUpdate(
            new List<Account>(),
            new Map<Id, Account>()
        );
        Test.stopTest();
    }
}