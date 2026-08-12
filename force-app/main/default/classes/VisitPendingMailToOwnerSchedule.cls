public class VisitPendingMailToOwnerSchedule implements Schedulable {
    public void execute(SchedulableContext context) {
        VisitPendingMailToOwnerQueueable queueableJob = new VisitPendingMailToOwnerQueueable();

        Id jobId = System.enqueueJob(queueableJob);
        System.debug('Queueable job enqueued with Job ID: ' + jobId);
    }
}