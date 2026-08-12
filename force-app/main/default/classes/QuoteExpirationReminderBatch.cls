public class QuoteExpirationReminderBatch implements Database.Batchable<SObject>, Database.Stateful {

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date targetDate = Date.today().addDays(15);
        //String query = 'SELECT Id, Name, ExpirationDate, Owner.Email, Owner.Name FROM Quote WHERE ExpirationDate = :targetDate';
        String query = 'SELECT Id, Name, ExpirationDate, Owner.Email, Owner.Name FROM Quote WHERE Id = \'0Q0fs0000000BptCAE\'';
        return Database.getQueryLocator(query);
    }

    public void execute(Database.BatchableContext bc, List<Quote> scope) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();

        EmailTemplate template = [SELECT Id, HtmlValue, Subject FROM EmailTemplate WHERE DeveloperName = 'Quote_Expiration_Reminder' LIMIT 1];

        for (Quote q : scope) {
            if (String.isBlank(q.Owner.Email)) continue;

            String emailBody = template.HtmlValue;
            emailBody = emailBody.replace('{!Quote.Name}', q.Name);
            emailBody = emailBody.replace('{!Quote.OwnerFullName}', q.Owner.Name);
            emailBody = emailBody.replace('{!Quote.ExpirationDate}', q.ExpirationDate.format());
            emailBody = emailBody.replace('{!Quote.Id}', String.valueOf(q.Id));

            String subject = template.Subject != null ? template.Subject : 'Quote Expiration Reminder';
            subject = subject.replace('{!Quote.Name}', q.Name);

            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new String[] { q.Owner.Email });
            mail.setSubject(subject);
            mail.setHtmlBody(emailBody);
            mail.setSaveAsActivity(false);

            emails.add(mail);
        }

        if (!emails.isEmpty()) {
            Messaging.sendEmail(emails);
        }
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('Quote Expiration Reminder Batch completed successfully.');
    }
}