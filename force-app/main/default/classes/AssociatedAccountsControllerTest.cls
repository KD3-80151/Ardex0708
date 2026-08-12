@isTest
public class AssociatedAccountsControllerTest {
    
    @TestSetup
    static void setupTestData() {
        List<Account> accounts = new List<Account>{
            new Account(Name = 'Primary Account'),
            new Account(Name = 'Associated Account')
        };
        insert accounts;
        
        Project__c project = new Project__c(Name = 'Test Project');
        insert project;
        
        Opportunity opp = new Opportunity(
            Name = 'Test Opportunity',
            AccountId = accounts[0].Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30),
            Project__c = project.Id
        );
        insert opp;
        
        Associated_Account__c assocAcc = new Associated_Account__c(
            Account__c = accounts[0].Id,
            Associated_Account__c = accounts[1].Id,
            Opportunity__c = opp.Id,
            Project__c = project.Id
        );
        insert assocAcc;
    }
    
    @isTest
    static void testGetRecordTypeNameForAccount() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        // Valid ID
        String result1 = AssociatedAccountsController.getRecordTypeNameForAccount(acc.Id);
        // Null ID
        String result2 = AssociatedAccountsController.getRecordTypeNameForAccount(null);
        // Invalid ID (causes exception)
        String result3 = AssociatedAccountsController.getRecordTypeNameForAccount('001000000000000ABC');
        Test.stopTest();
    }
    
    @isTest
    static void testGetExistingAssociatedAccounts() {
        Account acc = [SELECT Id FROM Account LIMIT 1];
        
        Test.startTest();
        // Valid parameters
        List<Associated_Account__c> result1 = AssociatedAccountsController.getExistingAssociatedAccounts(acc.Id, 'Account');
        // Null/blank parameters
        List<Associated_Account__c> result2 = AssociatedAccountsController.getExistingAssociatedAccounts(null, 'Account');
        List<Associated_Account__c> result3 = AssociatedAccountsController.getExistingAssociatedAccounts(acc.Id, null);
        // Non-Account object type
        List<Associated_Account__c> result4 = AssociatedAccountsController.getExistingAssociatedAccounts(acc.Id, 'Contact');
        Test.stopTest();
    }
    
    @isTest
    static void testFindAssociatedAccount() {
        Associated_Account__c assocAcc = [SELECT Associated_Account__c, Account__c FROM Associated_Account__c LIMIT 1];
        
        Test.startTest();
        // Valid parameters
        Associated_Account__c result1 = AssociatedAccountsController.findAssociatedAccount(assocAcc.Associated_Account__c, assocAcc.Account__c);
        // Invalid parameters (causes exception)
        Associated_Account__c result2 = AssociatedAccountsController.findAssociatedAccount('001000000000000ABC', '001000000000000DEF');
        Test.stopTest();
    }
    
    @isTest
    static void testSaveAssociatedAccountsCombined() {
        List<Account> accounts = [SELECT Id FROM Account];
        Project__c project = [SELECT Id FROM Project__c LIMIT 1];
        Opportunity opp = [SELECT Id FROM Opportunity LIMIT 1];
        Associated_Account__c existing = [SELECT Id FROM Associated_Account__c LIMIT 1];
        
        // Prepare data
        List<Associated_Account__c> toInsert = new List<Associated_Account__c>{
            new Associated_Account__c(Account__c = accounts[1].Id, Associated_Account__c = accounts[0].Id, Project__c = project.Id)
        };
        List<Associated_Account__c> toUpdate = new List<Associated_Account__c>{existing};
        List<Id> toDelete = new List<Id>{existing.Id};
        
        Test.startTest();
        // Test all operations
        AssociatedAccountsController.saveAssociatedAccountsCombined(toInsert, toUpdate, toDelete);
        // Test null parameters
        AssociatedAccountsController.saveAssociatedAccountsCombined(null, null, null);
        Test.stopTest();
        
    }
}