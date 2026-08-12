@isTest
public class AssociatedAccountsManagerControllerTest {
    
    @testSetup
    static void testSetup(){
        Id accRecType = Schema.SObjectType.Account.getRecordTypeInfosByName().get('Client').getRecordTypeId();
        Account acc = new Account(Name = 'testAcc', CurrencyIsoCode = 'INR', RecordTypeId = accRecType );
        insert acc;
        
        Project__c prd = new Project__c(Name = 'testProject', Account__c = acc.Id);
        insert prd;
        
        Opportunity opp = new Opportunity(
         Name = 'Test Opportunity',
            CloseDate = Date.today().addDays(10),
            StageName = 'Prospecting',
            AccountId = acc.Id,
            Project__c = prd.Id
        );
        insert opp;
        
    }
    
    @isTest
    static void getRecordTypeNameForAccount(){
        Account acc = [select Id from Account limit 1];
        Test.startTest();
        String recordTypeName = AssociatedAccountsManagerController.getRecordTypeNameForAccount(acc.Id);
        Test.stopTest();
        
        
    }
    
    @isTest
    static void testSaveAssociatedAccounts(){
        Account acc = [select Id from Account limit 1];
        Associated_Account__c aaCC = new Associated_Account__c(Account__c = acc.Id);
        Test.startTest();
        //AssociatedAccountsManagerController.saveAssociatedAccounts(new List<Associated_Account__c>{ aaCC });
        Test.stopTest();
    }
        
    @isTest
    static void testSaveAssociatedAccountsOpp() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        Opportunity opp = [SELECT Id, AccountId FROM Opportunity LIMIT 1];
        Associated_Account__c aaCC = new Associated_Account__c(Account__c = acc.Id);
        Test.startTest();
        //AssociatedAccountsManagerController.saveAssociatedAccountsOpp(
           // new List<Associated_Account__c>{ aaCC }, opp.Id
        //);
        Test.stopTest();
    }
    
}