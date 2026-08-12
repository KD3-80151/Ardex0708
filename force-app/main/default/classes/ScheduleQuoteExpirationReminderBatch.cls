public class ScheduleQuoteExpirationReminderBatch implements Schedulable {
    public void execute(SchedulableContext sc) {
        QuoteExpirationReminderBatch batch1 = new QuoteExpirationReminderBatch();
        Database.executeBatch(batch1, 200);

    }
}