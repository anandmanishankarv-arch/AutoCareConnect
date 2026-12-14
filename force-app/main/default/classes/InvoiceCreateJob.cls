public with sharing class InvoiceCreateJob implements Queueable {

    private Set<Id> jobIds;

    public InvoiceCreateJob(Set<Id> jobIds) {
        this.jobIds = jobIds;
    }

    public void execute(QueueableContext context) {
        // Skip jobs that already have an invoice, so running twice never double-bills
        Set<Id> alreadyInvoiced = new Set<Id>();
        for (Invoice__c existing : [
            SELECT Service_Job__c FROM Invoice__c
            WHERE Service_Job__c IN :jobIds WITH USER_MODE
        ]) {
            alreadyInvoiced.add(existing.Service_Job__c);
        }

        List<Invoice__c> invoices = new List<Invoice__c>();
        for (Id jobId : jobIds) {
            if (!alreadyInvoiced.contains(jobId)) {
                invoices.add(new Invoice__c(
                    Service_Job__c = jobId,
                    Payment_Status__c = 'Unpaid',
                    Invoice_Date__c = Date.today()
                ));
            }
        }
        if (invoices.isEmpty()) {
            return;
        }
        insert as user invoices;

        // Next link in the chain
        // Tests allow only one queueable level, so the chain is skipped there
        if (!Test.isRunningTest() && !System.AsyncInfo.hasMaxStackDepth()) {
            System.enqueueJob(new InvoiceTotalJob(new Map<Id, Invoice__c>(invoices).keySet()));
        }
    }
}