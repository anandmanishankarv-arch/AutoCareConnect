public with sharing class ServiceDueReminderScheduler implements Schedulable {

    // Runs at the scheduled time and only starts the batch
    public void execute(SchedulableContext sc) {
        Database.executeBatch(new ServiceDueReminderBatch(), 50);
    }
}