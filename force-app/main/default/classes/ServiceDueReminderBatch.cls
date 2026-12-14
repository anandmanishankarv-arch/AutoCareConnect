public with sharing class ServiceDueReminderBatch implements Database.Batchable<SObject>, Database.Stateful {

    // Survives between chunks because of Database.Stateful
    public Integer remindersSent = 0;

    public Database.QueryLocator start(Database.BatchableContext bc) {
        Date target = Date.today().addDays(7);
        return Database.getQueryLocator([
            SELECT Id, Registration_No__c, Next_Service_Due__c,
                   customer__r.Email, customer__r.FirstName
            FROM Vehicle__c
            WHERE Next_Service_Due__c = :target
            AND customer__r.Email != null
            WITH USER_MODE
        ]);
    }

    public void execute(Database.BatchableContext bc, List<Vehicle__c> scope) {
        remindersSent += sendReminders(scope);
    }

    public void finish(Database.BatchableContext bc) {
        System.debug('ServiceDueReminderBatch finished. Reminders sent: ' + remindersSent);
    }

    // Separate method so a test can call it directly and count the emails.
    @TestVisible
    private static Integer sendReminders(List<Vehicle__c> vehicles) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        List<Id> vehicleIds = new List<Id>();

        for (Vehicle__c v : vehicles) {
            if (String.isBlank(v.customer__r?.Email)) {
                continue;
            }
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new List<String>{ v.customer__r.Email });
            mail.setSubject('Service reminder for ' + v.Registration_No__c);
            String name = String.isBlank(v.customer__r.FirstName) ? 'there' : v.customer__r.FirstName;
            mail.setPlainTextBody('Hello ' + name + ',\n\nYour vehicle ' + v.Registration_No__c
                + ' is due for service on ' + v.Next_Service_Due__c.format()
                + '. Book a slot with AutoCare Connect.');
            mail.setSaveAsActivity(false);
            emails.add(mail);
            vehicleIds.add(v.Id);
        }
        if (emails.isEmpty()) {
            return 0;
        }

        // false = one bad address must not stop the others
        List<Messaging.SendEmailResult> results = Messaging.sendEmail(emails, false);

        Integer sent = 0;
        List<Error_Log__c> failures = new List<Error_Log__c>();
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                sent++;
            } else {
                failures.add(new Error_Log__c(
                    Flow_Name__c = 'ServiceDueReminderBatch',
                    Record_Id__c = vehicleIds[i],
                    Error_Message__c = results[i].getErrors()[0].getMessage()
                ));
            }
        }
        if (!failures.isEmpty()) {
            insert failures;
        }
        return sent;
    }
}