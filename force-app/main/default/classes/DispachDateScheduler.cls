global with sharing class DispachDateScheduler implements Schedulable{
   global void execute(SchedulableContext sc) {
       SendingMailOnDispatchEnddateBatch batch1 = new SendingMailOnDispatchEnddateBatch();
       Database.executeBatch(batch1, 200);
   }
}