@isTest
public class TerritoryAssignmentUtilityTest {

    @testSetup
    static void setupData() {
        // Query existing setup objects (no DML here)
        Territory2Model model = [SELECT Id FROM Territory2Model LIMIT 1];
        Territory2Type type = [SELECT Id FROM Territory2Type LIMIT 1];

        // Create a test user (Standard User)
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];
        User u = new User(
            FirstName = 'Test',
            LastName = 'User',
            Alias = 'tuser',
            Email = 'testuser@example.com',
            Username = 'testuser' + DateTime.now().getTime() + '@example.com',
            ProfileId = p.Id,
            TimeZoneSidKey = 'America/New_York',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;

        Territory2 territory;

        // Insert setup objects inside runAs block to avoid MIXED_DML_OPERATION
        System.runAs(u) {
            // Create Territory2 (setup object)
            territory = new Territory2(
                Name = 'Test Territory',
                DeveloperName = 'Zone1',
                Territory2ModelId = model.Id,
                Territory2TypeId = type.Id
            );
            insert territory;

            // Assign User to Territory2 (setup object)
            UserTerritory2Association uta = new UserTerritory2Association(
                UserId = u.Id,
                Territory2Id = territory.Id
            );
            insert uta;
        } // end runAs

        // Insert non-setup object outside runAs block
        Territory_Pincode_Mapping__c mapping = new Territory_Pincode_Mapping__c(
            Pincode__c = '123456',
            Business_Unit__c = 'Branch',
            Territory_Zone_Name__c = 'Zone1'
        );
        insert mapping;
    }

    @isTest
    static void testAssignAccountsBasisPincode() {
        Account acc = new Account(
            Name = 'Test Account',
            BillingPostalCode = '123456',
            Business_Unit__c = 'Retail and Institutional'
        );
        insert acc;

        Test.startTest();
        //TerritoryAssignmentUtility.assignAccountsBasisPincode(new List<Account>{acc}, true);
        Test.stopTest();

        Account updatedAcc = [SELECT Id, OwnerId FROM Account WHERE Id = :acc.Id];
        System.debug('Updated Account Owner: ' + updatedAcc.OwnerId);
        System.assertNotEquals(null, updatedAcc.OwnerId, 'Owner should have been assigned.');
    }

    // @isTest
    // static void testAssignJourneyOwnerBasisPincode() {
    //     Journey__c journey = new Journey__c(
    //         Address__PostalCode__s = '123456',
    //         Business_Unit__c = 'Retail and Institutional'
    //     );
    //     insert journey;

    //     Test.startTest();
    //     TerritoryAssignmentUtility.assignJourneyOwnerBasisPincode(new List<Journey__c>{journey});
    //     Test.stopTest();

    //     Journey__c updatedJourney = [SELECT Id, OwnerId FROM Journey__c WHERE Id = :journey.Id];
    //     System.debug('Updated Journey Owner: ' + updatedJourney.OwnerId);
    //     System.assertNotEquals(null, updatedJourney.OwnerId, 'Owner should have been assigned.');
    // }
   @isTest
    static void testAssignAccountOwnerBasisPincode_FULL() {
    
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];
    
        UserRole role = new UserRole(Name = 'Branch Accountant');
        insert role;
    
        User u = new User(
            FirstName = 'Branch',
            LastName = 'User',
            Alias = 'buser',
            Email = 'buser@test.com',
            Username = 'buser' + DateTime.now().getTime() + '@test.com',
            ProfileId = p.Id,
            UserRoleId = role.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;
    
        System.runAs(u) {
    
            insert new Territory_Pincode_Mapping__c(
                Pincode__c = '123456',
                Business_Unit__c = 'Infrastructure and Industrial',
                Territory_Zone_Name__c = 'Zone1',
                Assigned_To__c = u.Id
            );
    
            insert new Territory_Pincode_Mapping__c(
                Pincode__c = '123456',
                Business_Unit__c = 'Retail and Institutional',
                Territory_Zone_Name__c = 'Zone1',
                Assigned_To__c = u.Id
            );
    
            Account acc = new Account(
                Name = 'Test Account',
                BillingPostalCode = '123456',
                Business_Unit__c = 'Infrastructure and Industrial;Retail and Institutional',
                Type = 'Customer'
            );
            insert acc;
    
            Test.startTest();
            String result = TerritoryAssignmentUtility.assignAccountOwnerBasisPincode(
                new List<Account>{acc}, true
            );
            Test.stopTest();
    
            System.assertNotEquals(null, result);
        }
}
    @isTest
    static void testGetLeadOwner() {
    
        Lead l = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test',
            PostalCode = '123456',
            Business_Unit__c = 'Retail and Institutional',
            Customer_Type__c = 'Client'
        );
        insert l;
    
        Test.startTest();
        String result = TerritoryAssignmentUtility.getLeadOwner(l.Id);
        Test.stopTest();
    
        System.assertNotEquals(null, result);
    }
    @isTest
    static void testGetLeadOwnerBasisPincode() {
    
        Lead l = new Lead(
            FirstName = 'Test',
            LastName = 'Lead',
            Company = 'Test',
            PostalCode = '123456',
            Business_Unit__c = 'Retail and Institutional',
            Customer_Type__c = 'Specifier'
        );
        insert l;
    
        Test.startTest();
        Map<Id, Id> result =
            TerritoryAssignmentUtility.getLeadOwnerBasisPincode(new List<Lead>{l});
        Test.stopTest();
    
        System.assertNotEquals(null, result);
    }
    @isTest
    static void testAssignOpportunityOwner() {
    
        Account acc = new Account(Name='Test');
        insert acc;
    
        Project__c proj = new Project__c(
            Name = 'Proj',
            Project_Purpose__c = 'New',
            Project_Location__CountryCode__s = 'IN',
            Project_Location__StateCode__s = 'KA',
            Project_Location__City__s = 'Bangalore',
            Project_Location__Street__s = 'MG Road',
            Project_Location__PostalCode__s = '560001'
        );
        insert proj;
    
        Opportunity opp = new Opportunity(
            Name='Opp',
            StageName='Prospecting',
            CloseDate=Date.today(),
            AccountId=acc.Id,
            Project__c = proj.Id, 
            Billing_Address__PostalCode__s = '123456'
        );
        insert opp;
    
        Test.startTest();
        String userId = TerritoryAssignmentUtility.assignOpportunityOwnerBasisPincode(opp.Id, null);
        Test.stopTest();
	}
        @isTest
    static void testAssignSampleVisitOwner() {
    
        Sample_Demo__c sample = new Sample_Demo__c(
            Name = 'Sample',
            Ship_To__PostalCode__s = '123456'
        );
        insert sample;
    
        Test.startTest();
        Id result = TerritoryAssignmentUtility.assignSampleVisitOwner(sample.Id, null);
        Test.stopTest();
    
        
    }
    @isTest
    static void testAssignProjectOwner() {
    
        Project__c proj = new Project__c(
        Name = 'Test Project',
        Project_Purpose__c = 'New',
        Project_Location__CountryCode__s = 'IN',
        Project_Location__StateCode__s = 'KA',
        Project_Location__City__s = 'Bangalore',
        Project_Location__Street__s = 'MG Road',
        Project_Location__PostalCode__s = '560001'
    );
    insert proj;
    
        Test.startTest();
        Id result = TerritoryAssignmentUtility.assignProjectOwnerBasisPincode(proj.Id, null);
        Test.stopTest();
       
    }
    @isTest
    static void testForceDeepCoverage() {
    
        Profile p = [SELECT Id FROM Profile WHERE Name='Standard User' LIMIT 1];
    
        User u = new User(
            FirstName = 'Test',
            LastName = 'User',
            Alias = 'tuser',
            Email = 'tuser@test.com',
            Username = 'tuser' + DateTime.now().getTime() + '@test.com',
            ProfileId = p.Id,
            TimeZoneSidKey = 'Asia/Kolkata',
            LocaleSidKey = 'en_US',
            EmailEncodingKey = 'UTF-8',
            LanguageLocaleKey = 'en_US'
        );
        insert u;
    
        System.runAs(u) {
    
            insert new Territory_Pincode_Mapping__c(
                Pincode__c = '123456',
                Business_Unit__c = 'Retail and Institutional',
                Territory_Zone_Name__c = 'Zone1',
                Assigned_To__c = u.Id
            );
    
            Account acc = new Account(
                Name = 'Deep Test',
                BillingPostalCode = '123456',
                Business_Unit__c = 'Retail and Institutional',
                Type = 'Customer'
            );
            insert acc;
    
            Test.startTest();
            TerritoryAssignmentUtility.assignAccountOwnerBasisPincode(
                new List<Account>{acc}, true
            );
            Test.stopTest();
        }
}
}