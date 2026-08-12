@isTest
public class UpdateSalesIndentControllerTest {
	
    @isTest
    static void testUpdateOrderAndOpportunity() {
        Account testAccount = new Account(Name = 'Test Account');
        insert testAccount;
        
        Project__c testProject = new Project__c(Name = 'Test Project');
        insert testProject;
        
        Opportunity testOpp = new Opportunity(
            Name = 'Test Opportunity',
            AccountId = testAccount.Id,
            Project__c = testProject.Id,
            StageName = 'Prospecting',
            CloseDate = Date.today().addDays(30)
        );
        insert testOpp;
        
        Order testOrder = new Order(
            AccountId = testAccount.Id,
            OpportunityId = testOpp.Id,
            Status = 'Draft',
            EffectiveDate = Date.today(),
            Pricebook2Id = Test.getStandardPricebookId()
        );
        insert testOrder;
        
        Test.startTest();
        UpdateSalesIndentController.updateOrderAndOpportunity(testOrder.Id);
        Test.stopTest();
    }
    
    @isTest
    static void testUpdateOrderWithoutOpportunity() {
        Account testAccount = new Account(Name = 'Test Account');
        insert testAccount;
        
        Order testOrder = new Order(
            AccountId = testAccount.Id,
            OpportunityId = null, 
            Status = 'Draft',
            EffectiveDate = Date.today(),
            Pricebook2Id = Test.getStandardPricebookId()
        );
        insert testOrder;
        
        Test.startTest();
        UpdateSalesIndentController.updateOrderAndOpportunity(testOrder.Id);
        Test.stopTest();
    }
}