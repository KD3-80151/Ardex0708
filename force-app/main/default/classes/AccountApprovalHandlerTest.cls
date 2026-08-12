@isTest
public class AccountApprovalHandlerTest {

    @testSetup
    static void setupData() {
        UserRole mdRole = new UserRole(Name='Managing Director');
        insert mdRole;
    
        UserRole divHeadRole = new UserRole(
            Name='Divisional Head',
            ParentRoleId=mdRole.Id
        );
        insert divHeadRole;
    
        UserRole regionalHeadRole = new UserRole(
            Name='Regional Head',
            ParentRoleId=mdRole.Id
        );
        insert regionalHeadRole;
    
        UserRole salesRole = new UserRole(
            Name='Sales Role',
            ParentRoleId=divHeadRole.Id
        );
        insert salesRole;
    
        User divHeadUser = createUser(divHeadRole.Id,'divhead');
        User regionalUser = createUser(regionalHeadRole.Id,'regional');
        User ownerUser = createUser(salesRole.Id,'owner');
        User financeUser = createUser(salesRole.Id,'finance');
    
       System.runAs(ownerUser){
    
        String validCode;
        for(Schema.PicklistEntry p : Account.Proposed_division_code__c.getDescribe().getPicklistValues()){
            if(p.getValue() != '22'){
                validCode = p.getValue();
                break;
            }
        }
    
        Account acc1 = new Account(
            Name='Division Account',
            Proposed_division_code__c='22'
        );
    
        Account acc2 = new Account(
            Name='Regional Account',
            Proposed_division_code__c=validCode,
            Type='Contractor'
        );
    
        insert new List<Account>{acc1,acc2};
    
        insert new Task(
            WhatId=acc1.Id,
            Subject='Submit Account for Branch Assignment Approval',
            Status='Not Started'
        );
    
        insert new Task(
            WhatId=acc2.Id,
            Subject='Submit Account for Branch Assignment Approval',
            Status='Not Started'
        );
       }
    }

       private static User createUser(Id roleId,String uname){
        User u = new User(
            FirstName='Test',
            LastName=uname,
            Email=uname+'@test.com',
            Username=uname+System.currentTimeMillis()+'@test.com',
            Alias=uname.substring(0,4),
            ProfileId=UserInfo.getProfileId(),
            TimeZoneSidKey='Asia/Kolkata',
            LocaleSidKey='en_US',
            EmailEncodingKey='UTF-8',
            LanguageLocaleKey='en_US',
            UserRoleId=roleId
        );
    
        insert u;   
        return u;
    }

    @isTest
    static void testDivisionHeadBranch() {

        Account acc = [SELECT Id FROM Account WHERE Proposed_division_code__c='22' LIMIT 1];

        AccountApprovalHandler.AccountInput input = 
            new AccountApprovalHandler.AccountInput();
        input.accountId = acc.Id;

        Test.startTest();
        AccountApprovalHandler.sendForApproval(
            new List<AccountApprovalHandler.AccountInput>{input}
        );
        Test.stopTest();
 
    }

    @isTest
    static void testRegionalHeadBranch() {
    
        Account acc = [
            SELECT Id 
            FROM Account 
            WHERE Proposed_division_code__c != '22'
            LIMIT 1
        ];
    
        AccountApprovalHandler.AccountInput input = 
            new AccountApprovalHandler.AccountInput();
        input.accountId = acc.Id;
    
        Test.startTest();
        AccountApprovalHandler.sendForApproval(
            new List<AccountApprovalHandler.AccountInput>{input}
        );
        Test.stopTest();
    
    }

    @isTest
    static void testHelperMethodsDirectly() {

        User u = [SELECT Id,UserRoleId FROM User LIMIT 1];

        Test.startTest();

        AccountApprovalHandler.getBusinessHeadApproverId(u.UserRoleId,'Divisional Head');

        Map<Id,UserRole> roleMap = new Map<Id,UserRole>(
            [SELECT Id,ParentRoleId,Name FROM UserRole]
        );

        for(UserRole ur : roleMap.values()){
            AccountApprovalHandler.getBusinessHeadIdRecursive(roleMap,ur,'Divisional Head');
            AccountApprovalHandler.getMDIdRecursive(roleMap,ur);
        }

        Test.stopTest();

    }

    @isTest
    static void testSubmitForDivisionCodeApproval() {

        Account acc = [SELECT Id FROM Account LIMIT 1];

        Test.startTest();
        try{
            AccountApprovalHandler.submitForDivisionCodeApproval(
                acc.Id,
                new List<String>{'A','B'}
            );
        }catch(Exception e){}
        Test.stopTest();

    }

    @isTest
    static void testPicklistMethod() {

        List<Map<String,String>> values =
            AccountApprovalHandler.getDivisionCodePicklistValues();

    }
}