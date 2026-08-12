@isTest
private class JourneyControllerTest {

    // @testSetup
    // static void setupData() {
    //     Lead lead = new Lead(
    //         FirstName = 'John',
    //         LastName = 'Doe',
    //         Phone = '1234567890',
    //         Company = 'Test Company',
    //         Description = 'Test Lead Description',
    //         Status = 'Open - Not Contacted'
    //     );
    //     insert lead;

    //     Journey__c journey = new Journey__c(
    //         Lead__c = lead.Id,
    //         Source__c = 'Website',
    //         Sub_Source__c = 'Project database [Construction, Rera]',
    //         First_Name__c = lead.FirstName,
    //         Last_Name__c = lead.LastName,
    //         Mobile__c = lead.Phone,
    //         Company__c = lead.Company,
    //         Description__c = lead.Description,
    //         Status__c = 'New',
    //         Classification__c = 'FTC'
    //     );
    //     insert journey;
    // }

    // @isTest
    // static void testGetJourneyAndLeadDetails() {
    //     Journey__c journey = [SELECT Id FROM Journey__c LIMIT 1];

    //     Test.startTest();
    //     JourneyController.getJourneyAndLeadDetails(journey.Id);
    //     Test.stopTest();
    // }

    // @isTest
    // static void testGetPicklistValuesForJourney() {
    //     Test.startTest();
    //     JourneyController.getPicklistValuesForJourney();
    //     Test.stopTest();
    // }

    //  @isTest
    // static void testCreateJourney() {
    //     Lead lead = [SELECT Id FROM Lead LIMIT 1];
    //     String source = 'Website';
    //     String subsource = 'Referrals [Dealers, Contractors]';

    //     Test.startTest();
    //     Id journeyId = JourneyController.createJourney(lead.Id, source, subsource);
    //     Test.stopTest();

    //     // Validate the Journey was created
    //     Journey__c created = [SELECT Id, Source__c, Sub_Source__c, Lead__c FROM Journey__c WHERE Id = :journeyId];
    //     System.assertEquals(lead.Id, created.Lead__c);
    //     System.assertEquals(source, created.Source__c);
    //     System.assertEquals(subsource, created.Sub_Source__c);
    // }


    // @isTest
    // static void testGetSingleJourney() {
    //     Journey__c journey = [SELECT Id FROM Journey__c LIMIT 1];

    //     Test.startTest();
    //     JourneyController.getSingleJourney(journey.Id);
    //     Test.stopTest();
    // }



        @isTest
        static void testGetAllPickListVal() {
            Test.startTest();
            Map<String, String> objectByField = new Map<String, String>{
                'Status' => 'Lead'
            };
            JourneyController.getAllPickListVal(objectByField);
            Test.stopTest();
        }
    
        @isTest
        static void testGetAllPickListVal_InvalidField() {
            Test.startTest();
            Map<String, String> objectByField = new Map<String, String>{
                'InvalidField__c' => 'InvalidObject__c'
            };
            JourneyController.getAllPickListVal(objectByField);
            Test.stopTest();
        }
    
        @isTest
        static void testGetAllProducts() {
            Product2 prod = new Product2(
                Name = 'Test Product',
                IsActive = true
            );
            insert prod;
            Test.startTest();
            JourneyController.getAllProducts();
            Test.stopTest();
        }
    }