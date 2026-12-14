public with sharing class InvoiceTotalJob implements Queueable {

    private Set<Id> invoiceIds;

    public InvoiceTotalJob(Set<Id> invoiceIds) {
        this.invoiceIds = invoiceIds;
    }

    public void execute(QueueableContext context) {
        List<Invoice__c> invoices = [
            SELECT Id, Service_Job__c FROM Invoice__c
            WHERE Id IN :invoiceIds WITH USER_MODE
        ];
        Set<Id> jobIds = new Set<Id>();
        for (Invoice__c inv : invoices) {
            jobIds.add(inv.Service_Job__c);
        }

        // Let the database add up the lines, one row per job
        Map<Id, Decimal> totals = new Map<Id, Decimal>();
        for (AggregateResult ar : [
            SELECT Service_Job__c jobId, SUM(Line_Total__c) total
            FROM Job_Line_Item__c
            WHERE Service_Job__c IN :jobIds
            WITH USER_MODE
            GROUP BY Service_Job__c
        ]) {
            totals.put((Id) ar.get('jobId'), (Decimal) ar.get('total'));
        }

        for (Invoice__c inv : invoices) {
            inv.Total__c = totals.containsKey(inv.Service_Job__c) ? totals.get(inv.Service_Job__c) : 0;
        }
        update as user invoices;

        if (!Test.isRunningTest() && !System.AsyncInfo.hasMaxStackDepth()) {
            System.enqueueJob(new InvoiceEmailJob(invoiceIds));
        }
    }
}