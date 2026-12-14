@IsTest
private class ServiceDueReminderBatchTest {

    @TestSetup
    static void setup() {
        Contact withEmail = new Contact(LastName = 'Owner', FirstName = 'Asha', Email = 'asha.owner@example.com');
        Contact noEmail = new Contact(LastName = 'NoMail');
        insert new List<Contact>{ withEmail, noEmail };

        insert new List<Vehicle__c>{
            // Due in 7 days with an email: should get a reminder
            new Vehicle__c(Registration_No__c = 'TS09AB1234', customer__c = withEmail.Id,
                           Next_Service_Due__c = Date.today().addDays(7)),
            // Due in 8 days: not yet
            new Vehicle__c(Registration_No__c = 'TS10CD5678', customer__c = withEmail.Id,
                           Next_Service_Due__c = Date.today().addDays(8)),
            // Due in 7 days but the owner has no email: skipped
            new Vehicle__c(Registration_No__c = 'TS11EF9012', customer__c = noEmail.Id,
                           Next_Service_Due__c = Date.today().addDays(7))
        };
    }

    @IsTest
    static void sendsOneEmailForTheDueVehicle() {
        List<Vehicle__c> vehicles = [
            SELECT Id, Registration_No__c, Next_Service_Due__c, customer__r.Email, customer__r.FirstName
            FROM Vehicle__c
        ];
        Integer sent = ServiceDueReminderBatch.sendReminders(vehicles);
        // Only the 7-day vehicle with an owner email is emailed by the batch query,
        // but here we pass all 3, so the two with an owner email are sent and one is skipped.
        System.assertEquals(2, sent);
        System.assertEquals(1, Limits.getEmailInvocations(), 'One sendEmail call for the whole list');
    }

    @IsTest
    static void batchQueryPicksOnlyTheRightVehicle() {
        Database.QueryLocator ql = new ServiceDueReminderBatch().start(null);
        List<Vehicle__c> picked = new List<Vehicle__c>();
        Database.QueryLocatorIterator it = ql.iterator();
        while (it.hasNext()) {
            picked.add((Vehicle__c) it.next());
        }
        System.assertEquals(1, picked.size());
        System.assertEquals('TS09AB1234', picked[0].Registration_No__c);
    }

    @IsTest
    static void batchRunsToCompletion() {
        Test.startTest();
        Id jobId = Database.executeBatch(new ServiceDueReminderBatch(), 50);
        Test.stopTest();
        AsyncApexJob job = [SELECT Status, NumberOfErrors FROM AsyncApexJob WHERE Id = :jobId];
        System.assertEquals('Completed', job.Status);
        System.assertEquals(0, job.NumberOfErrors);
    }

    @IsTest
    static void schedulerIsRegisteredWithCron() {
        Test.startTest();
        String jobId = System.schedule('Test nightly reminders', '0 0 7 * * ?',
            new ServiceDueReminderScheduler());
        Test.stopTest();
        CronTrigger ct = [SELECT CronExpression, TimesTriggered, NextFireTime FROM CronTrigger WHERE Id = :jobId];
        System.assertEquals('0 0 7 * * ?', ct.CronExpression);
        System.assertEquals(0, ct.TimesTriggered, 'Has not fired yet');
        System.assertNotEquals(null, ct.NextFireTime);
    }
}