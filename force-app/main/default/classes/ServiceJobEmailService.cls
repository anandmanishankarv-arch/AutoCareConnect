public with sharing class ServiceJobEmailService {

    // @future methods can take only primitives or collections of them, so we pass Ids, not records.
    @future
    public static void sendPickupEmails(Set<Id> jobIds) {
        sendNow(jobIds);
    }

    // The real work lives in a normal method so tests can call it directly:
    // limits used inside an @future method are not visible to the test's Limits class.
    @TestVisible
    private static void sendNow(Set<Id> jobIds) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        List<Id> emailJobIds = new List<Id>();

        for (Service_Job__c job : [
            SELECT Id, Name, Vehicle__r.Name, Vehicle__r.customer__r.Email,
                   Vehicle__r.customer__r.FirstName, Branch__r.Name
            FROM Service_Job__c
            WHERE Id IN :jobIds
            WITH USER_MODE
        ]) {
            String recipient = job.Vehicle__r?.customer__r?.Email;
            if (String.isBlank(recipient)) {
                continue; // no customer email: nothing to send
            }
            String firstName = job.Vehicle__r.customer__r.FirstName;
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new List<String>{ recipient });
            mail.setSubject('Your vehicle is ready for pickup (' + job.Name + ')');
            mail.setPlainTextBody(
                'Hello ' + (String.isBlank(firstName) ? 'there' : firstName) + ',\n\n'
                + 'Your ' + job.Vehicle__r.Name + ' is ready for pickup'
                + (job.Branch__r != null ? ' at ' + job.Branch__r.Name : '') + '.\n\n'
                + 'Reference: ' + job.Name + '\n\nThank you,\nAutoCare Connect'
            );
            emails.add(mail);
            emailJobIds.add(job.Id); // same position as the email, to match results later
        }

        if (emails.isEmpty()) {
            return;
        }
        // allOrNone=false lets good emails go even if one fails, but then we MUST read the results
        List<Messaging.SendEmailResult> results = Messaging.sendEmail(emails, false);
        List<Error_Log__c> logs = new List<Error_Log__c>();
        for (Integer i = 0; i < results.size(); i++) {
            if (!results[i].isSuccess()) {
                logs.add(new Error_Log__c(
                    Flow_Name__c = 'ServiceJobEmailService',
                    Record_Id__c = emailJobIds[i],
                    Error_Message__c = String.valueOf(results[i].getErrors()).left(2000)
                ));
            }
        }
        if (!logs.isEmpty()) {
            insert logs;
        }
    }
}