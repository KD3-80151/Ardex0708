@isTest
public class AccountTriggerHandlerTest {
    private static String getValidDivisionCode() {
        List<Schema.PicklistEntry> entries = Account.Division_Code__c.getDescribe().getPicklistValues();
        if (!entries.isEmpty()) return entries[0].getValue();
        return null;
    }
    private static List<String> getTwoDivisionCodes() {
        List<String> codes = new List<String>();
        for (Schema.PicklistEntry e : Account.Division_Code__c.getDescribe().getPicklistValues()) {
            codes.add(e.getValue());
            if (codes.size() == 2) break;
        }
        return codes;
    }

    private static Account buildAccount(String name, String status) {
    Account acc = new Account(
        Name = name,
        Division_Code_Approval_Status__c = status,
        BillingPostalCode = '560001'
    );
    return acc;
}

    @isTest(SeeAllData=true)
    static void testRejectedFlow() {
        Account acc = buildAccount('Test Rejected Account', 'Pending');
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
            WHERE ProcessInstance.TargetObjectId = :acc.Id LIMIT 1
        ];

        Approval.ProcessWorkitemRequest rejectReq = new Approval.ProcessWorkitemRequest();
        rejectReq.setWorkitemId(workItem.Id);
        rejectReq.setAction('Reject');
        rejectReq.setComments('Rejected for testing');
        Approval.process(rejectReq);

        Test.startTest();
        acc.Division_Code_Approval_Status__c = 'Rejected';
        update acc;
        Test.stopTest();

        Account updatedAcc = [
            SELECT Division_Code_Approval_Reject_Reason__c
            FROM Account WHERE Id = :acc.Id
        ];
    }

    @isTest
    static void testApprovedFlowTaskCompleted() {
        List<String> codes = getTwoDivisionCodes();
        String codeStr = String.join(codes, ';');

        Account acc = buildAccount('Test Approved Account', 'Pending');
        acc.Division_Code__c = codeStr;
        insert acc;

        Task t = new Task(
            Subject = 'Review Requested Division Codes',
            WhatId = acc.Id,
            Status = 'Open',
            Requested_Division_Code__c = codeStr
        );
        insert t;

        Test.startTest();
        acc.Division_Code_Approval_Status__c = 'Approved';
        update acc;
        Test.stopTest();

        Task updatedTask = [SELECT Status FROM Task WHERE Id = :t.Id];
    }

    @isTest
    static void testApprovedFlowTaskCodeMismatch() {
        List<String> codes = getTwoDivisionCodes();
        
        Account acc = buildAccount('Test Mismatch Account', 'Pending');
        acc.Division_Code__c = codes[0]; 
        insert acc;

        Task t = new Task(
            Subject = 'Review Requested Division Codes',
            WhatId = acc.Id,
            Status = 'Open',
            Requested_Division_Code__c = String.join(codes, ';') 
        );
        insert t;

        Test.startTest();
        try {
            acc.Division_Code_Approval_Status__c = 'Approved';
            update acc;
            System.assert(false, 'Should have thrown error');
        } catch (DmlException e) {
           
        }
        Test.stopTest();
    }

    @isTest
    static void testApprovedFlowBlankTaskCodes() {
        Account acc = buildAccount('Test Blank Codes Account', 'Pending');
        acc.Division_Code__c = getValidDivisionCode();
        insert acc;

        Task t = new Task(
            Subject = 'Review Requested Division Codes',
            WhatId = acc.Id,
            Status = 'Open',
            Requested_Division_Code__c = null
        );
        insert t;

        Test.startTest();
        acc.Division_Code_Approval_Status__c = 'Approved';
        update acc;
        Test.stopTest();

        Task updatedTask = [SELECT Status FROM Task WHERE Id = :t.Id];
    }

    @isTest
static void testSupervisorChange() {
    User supervisor = [
        SELECT Id FROM User 
        WHERE IsActive = true 
        AND Id != :UserInfo.getUserId() 
        LIMIT 1
    ];
    Account acc = buildAccount('Test Supervisor Account', 'Pending');
    insert acc;

    Project__c project = new Project__c(
        Name = 'Test Project',
        Project_Purpose__c='New',
        Project_Location__Street__s = '123 Test Street',
        Project_Location__City__s = 'Bengaluru',
        Project_Location__PostalCode__s = '560001',
        Project_Location__StateCode__s = 'KA',
        Project_Location__CountryCode__s = 'IN'
        );
    insert project;

    Opportunity opp = new Opportunity(
        Name = 'Test Opp',
        AccountId = acc.Id,
        StageName = 'Prospecting',
        CloseDate = Date.today().addDays(30),
        Project__c = project.Id
    );
    insert opp;

    Test.startTest();
    acc.Supervisor__c = supervisor.Id;
    update acc;
    Test.stopTest();

    Opportunity updatedOpp = [SELECT Supervisor__c FROM Opportunity WHERE Id = :opp.Id];
}
    @isTest
    static void testHandleBeforeInsert() {
        Test.startTest();
        Account acc = buildAccount('Test Before Insert Account', null);
        insert acc;
        Test.stopTest();

        Account inserted = [SELECT Division_Code_Approval_Status__c FROM Account WHERE Id = :acc.Id];
    }

    @isTest
    static void testHandleAfterInsert() {
        Test.startTest();
        Account acc = buildAccount('Test After Insert Account', null);
        insert acc;
        Test.stopTest();
    }
}