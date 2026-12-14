public with sharing class InvoicePdfController {

    public Invoice__c invoice { get; private set; }
    public List<Job_Line_Item__c> lines { get; private set; }

    // Standard controller extension: Salesforce gives us the invoice the page was opened for
    public InvoicePdfController(ApexPages.StandardController std) {
        Id invoiceId = std.getId();
        invoice = [
            SELECT Id, Name, Total__c, Payment_Status__c, Invoice_Date__c, Service_Job__c,
                   Service_Job__r.Name, Service_Job__r.Branch__r.Name,
                   Service_Job__r.Vehicle__r.Registration_No__c,
                   Service_Job__r.Vehicle__r.customer__r.Name
            FROM Invoice__c
            WHERE Id = :invoiceId
            WITH USER_MODE
        ];
        lines = [
            SELECT Part__r.Name, Quantity__c, Unit_Price__c, Line_Total__c
            FROM Job_Line_Item__c
            WHERE Service_Job__c = :invoice.Service_Job__c
            WITH USER_MODE
            ORDER BY CreatedDate
        ];
    }
}
