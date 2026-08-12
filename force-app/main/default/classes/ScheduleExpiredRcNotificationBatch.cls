public class ScheduleExpiredRcNotificationBatch implements Schedulable {
    public void execute(SchedulableContext sc) {
        BatchToNotifyExpiredRc batch1 = new BatchToNotifyExpiredRc();
        Database.executeBatch(batch1, 200);

        BatchToNotifyExpirigRCcreator batch2 = new BatchToNotifyExpirigRCcreator();
        Database.executeBatch(batch2, 200);
    }
}