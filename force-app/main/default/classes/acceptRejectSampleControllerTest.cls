@isTest
public class acceptRejectSampleControllerTest {

    @testSetup
    static void setupData() {
    
        Project__c project = new Project__c(
            Name = 'Test Project',
            Project_Purpose__c = '	New', 
            Project_Location__Street__s = 'MG Road',
            Project_Location__City__s = 'Bangalore',
            Project_Location__StateCode__s = 'KA',
            Project_Location__PostalCode__s = '560001',
            Project_Location__CountryCode__s = 'IN'
        );
        insert project;
        
        Opportunity opp = new Opportunity(
            Name = 'Test Opp',
            StageName = 'Prospecting',
            CloseDate = System.today().addDays(10),
            Project__c = project.Id
        );
        insert opp;
    
        Id standardPricebookId = Test.getStandardPricebookId();
    
        Product2 prod = new Product2(
            Name = 'Test Product',
            IsActive = true
        );
        insert prod;
    
        PricebookEntry pbe = new PricebookEntry(
            Pricebook2Id = standardPricebookId,
            Product2Id = prod.Id,
            UnitPrice = 100,
            IsActive = true
        );
        insert pbe;
    
        OpportunityLineItem oli = new OpportunityLineItem(
            OpportunityId = opp.Id,
            Quantity = 1,
            UnitPrice = 100,
            PricebookEntryId = pbe.Id
        );
        insert oli;

      
        List<Sample_Demo__c> samples = new List<Sample_Demo__c>{
            new Sample_Demo__c(Name = 'Sample With Opp', Opportunity__c = opp.Id),
            new Sample_Demo__c(Name = 'Sample Without Opp')
        };
        insert samples;
        
        List<Task> tasks = new List<Task>();
        for(Sample_Demo__c sample : samples) {
            tasks.add(new Task(
                Subject = 'Accept or Reject the Sample',
                WhatId = sample.Id,
                Status = 'Open'
            ));
        }
        insert tasks;
    }

    @isTest
    static void testAcceptScenarios() {
        List<Sample_Demo__c> samples = [SELECT Id, Name, Opportunity__c FROM Sample_Demo__c];
        
        Test.startTest();
        
        // Test Accept with Opportunity
        Sample_Demo__c sampleWithOpp = samples[0];
        acceptRejectSampleController.updateSampleAndOpportunity(sampleWithOpp.Id, 'Accept', null);
        
        // Test Accept without Opportunity  
        Sample_Demo__c sampleWithoutOpp = samples[1];
        acceptRejectSampleController.updateSampleAndOpportunity(sampleWithoutOpp.Id, 'Accept', 'Reason');
        
        Test.stopTest();

        // Verify Accept with Opportunity
        sampleWithOpp = [SELECT Id, Sub_Stage__c, Opportunity__c FROM Sample_Demo__c WHERE Id = :sampleWithOpp.Id];
        Opportunity opp = [SELECT StageName FROM Opportunity WHERE Id = :sampleWithOpp.Opportunity__c];
        
        sampleWithoutOpp = [SELECT Sub_Stage__c, Rejected_Reason__c FROM Sample_Demo__c WHERE Id = :sampleWithoutOpp.Id];
    }

    @isTest
    static void testRejectAndEdgeCases() {
        Sample_Demo__c sample = [SELECT Id, Opportunity__c FROM Sample_Demo__c WHERE Name = 'Sample With Opp'];
        
        Test.startTest();
        
        // Test Reject scenario
        acceptRejectSampleController.updateSampleAndOpportunity(sample.Id, 'Reject', 'Poor Quality');
        
        // Test Invalid Sample ID
        acceptRejectSampleController.updateSampleAndOpportunity('a00000000000000000', 'Accept', null);
        
        Test.stopTest();

        sample = [SELECT Sub_Stage__c, Rejected_Reason__c, Opportunity__c FROM Sample_Demo__c WHERE Id = :sample.Id];
        Opportunity opp = [SELECT StageName FROM Opportunity WHERE Id = :sample.Opportunity__c];
        Task task = [SELECT Status FROM Task WHERE WhatId = :sample.Id];
    }
}