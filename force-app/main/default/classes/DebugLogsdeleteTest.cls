@isTest
private class DebugLogsdeleteTest {

    @isTest
    static void testScheduleExecution() {
        List<Debug_Log__c> logs = new List<Debug_Log__c>();

        for (Integer i = 0; i < 5; i++) {
            logs.add(new Debug_Log__c(
                Name = 'Test Log ' + i
            ));
        }

        insert logs;

        Test.startTest();

        String cronExp = '0 0 0 1 1 ? 2099';
        System.schedule('Debug Log Delete Test', cronExp, new DebugLogsdelete());

        Test.stopTest();
        CronTrigger ct = [
            SELECT Id, State
            FROM CronTrigger
            WHERE CronJobDetail.Name = 'Debug Log Delete Test'
            LIMIT 1
        ];

        System.assertNotEquals(null, ct);
    }


    @isTest
    static void testDeleteOldRecords() {
        Debug_Log__c oldLog = new Debug_Log__c(
            Name = 'Old Log'
        );
        insert oldLog;
        Test.setCreatedDate(oldLog.Id, System.now().addDays(-8));
        Debug_Log__c newLog = new Debug_Log__c(
            Name = 'New Log'
        );
        insert newLog;

        Test.startTest();
        System.schedule(
            'Debug Log Delete Test 2',
            '0 0 0 1 1 ? 2099',
            new DebugLogsdelete()
        );
        Test.stopTest();

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Debug_Log__c WHERE Id = :oldLog.Id]
        );
        System.assertEquals(
            1,
            [SELECT COUNT() FROM Debug_Log__c WHERE Id = :newLog.Id]
        );
    }
}