/**
 * Author : Util Team- Ms 
 * Date: 2026-07-07
 * Deletes Debug_Log__c records older than 7 days
 * Still not Scheduled 
 */
global class DebugLogsdelete implements Schedulable {
    
    global void execute(SchedulableContext ctx) {
        deleteOldRecords();
    }
    
    private static void deleteOldRecords() {
        DateTime cutoffDate = System.now().addDays(-7);
        
        List<Debug_Log__c> recordsToDelete = [
            SELECT Id 
            FROM Debug_Log__c 
            WHERE CreatedDate < :cutoffDate 
            LIMIT 10000
        ];
        
        if (!recordsToDelete.isEmpty()) {
            delete recordsToDelete;
        }
    }
}