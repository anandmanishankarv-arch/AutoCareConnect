public with sharing class InvoiceEmailJob implements Queueable {

    private Set<Id> invoiceIds;

    public InvoiceEmailJob(Set<Id> invoiceIds) {
        this.invoiceIds = invoiceIds;
    }

    public void execute(QueueableContext context) {
        sendInvoiceEmails(invoiceIds);
    }

    // Separate method so a test can call it and count the emails
    @TestVisible
    private static Integer sendInvoiceEmails(Set<Id> invoiceIds) {
        List<Messaging.SingleEmailMessage> emails = new List<Messaging.SingleEmailMessage>();
        List<Id> sentFor = new List<Id>();

        for (Invoice__c inv : [
            SELECT Id, Name, Total__c, Service_Job__r.Name,
                   Service_Job__r.Vehicle__r.Registration_No__c,
                   Service_Job__r.Vehicle__r.customer__r.Email,
                   Service_Job__r.Vehicle__r.customer__r.FirstName
            FROM Invoice__c
            WHERE Id IN :invoiceIds
            WITH USER_MODE
        ]) {
            String address = inv.Service_Job__r?.Vehicle__r?.customer__r?.Email;
            if (String.isBlank(address)) {
                continue;
            }
            String firstName = inv.Service_Job__r.Vehicle__r.customer__r.FirstName;
            Messaging.SingleEmailMessage mail = new Messaging.SingleEmailMessage();
            mail.setToAddresses(new List<String>{ address });
            mail.setSubject('Your invoice for ' + inv.Service_Job__r.Name);
            mail.setPlainTextBody('Hello ' + (String.isBlank(firstName) ? 'there' : firstName)
                + ',\n\nThank you for visiting AutoCare Connect. Your invoice ' + inv.Name
                + ' for vehicle ' + inv.Service_Job__r.Vehicle__r.Registration_No__c
                + ' is ready. Total: Rs. ' + (inv.Total__c == null ? 0 : inv.Total__c).format() + '.');
            mail.setSaveAsActivity(false);
            emails.add(mail);
            sentFor.add(inv.Id);
        }
        if (emails.isEmpty()) {
            return 0;
        }

        List<Messaging.SendEmailResult> results = Messaging.sendEmail(emails, false);
        Integer sent = 0;
        List<Error_Log__c> failures = new List<Error_Log__c>();
        for (Integer i = 0; i < results.size(); i++) {
            if (results[i].isSuccess()) {
                sent++;
            } else {
                failures.add(new Error_Log__c(
                    Flow_Name__c = 'InvoiceEmailJob',
                    Record_Id__c = sentFor[i],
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