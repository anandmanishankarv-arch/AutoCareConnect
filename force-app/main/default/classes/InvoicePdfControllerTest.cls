@IsTest
private class InvoicePdfControllerTest {

    @IsTest
    static void loadsInvoiceAndItsLines() {
        Contact owner = new Contact(FirstName = 'Asha', LastName = 'Owner', Email = 'asha.owner@example.com');
        insert owner;
        Branch__c branch = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert branch;
        Vehicle__c vehicle = new Vehicle__c(Registration_No__c = 'TS09AB1234', customer__c = owner.Id);
        insert vehicle;
        Service_Job__c job = new Service_Job__c(
            Vehicle__c = vehicle.Id, Branch__c = branch.Id,
            Branch_Location__c = 'Hyderabad', Status__c = 'In Progress');
        insert job;
        insert new List<Job_Line_Item__c>{
            new Job_Line_Item__c(Service_Job__c = job.Id, Quantity__c = 2, Unit_Price__c = 450),
            new Job_Line_Item__c(Service_Job__c = job.Id, Quantity__c = 1, Unit_Price__c = 1800)
        };
        Invoice__c inv = new Invoice__c(Service_Job__c = job.Id, Payment_Status__c = 'Unpaid',
                                        Invoice_Date__c = Date.today(), Total__c = 2700);
        insert inv;

        InvoicePdfController ctrl = new InvoicePdfController(new ApexPages.StandardController(inv));

        System.assertEquals(inv.Id, ctrl.invoice.Id);
        System.assertEquals(2, ctrl.lines.size());
        System.assertEquals('Owner', ctrl.invoice.Service_Job__r.Vehicle__r.customer__r.Name.substringAfter(' '));
    }
}
