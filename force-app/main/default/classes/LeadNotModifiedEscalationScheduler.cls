global class LeadNotModifiedEscalationScheduler implements Schedulable {
    global void execute(SchedulableContext sc) {
        LeadNotModifiedEscalationBatch batch = new LeadNotModifiedEscalationBatch();
        Database.executeBatch(batch, 200); 
    }
}