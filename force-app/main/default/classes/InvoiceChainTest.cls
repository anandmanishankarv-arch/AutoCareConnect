@IsTest
private class InvoiceChainTest {

    @TestSetup
    static void setup() {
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
            new Job_Line_Item__c(Service_Job__c = job.Id, Quantity__c = 2, Unit_Price__c = 450),   // 900
            new Job_Line_Item__c(Service_Job__c = job.Id, Quantity__c = 1, Unit_Price__c = 1800)   // 1800
        };
    }

    private static Service_Job__c theJob() {
        return [SELECT Id FROM Service_Job__c LIMIT 1];
    }

    @IsTest
    static void createStepMakesOneUnpaidInvoice() {
        Service_Job__c job = theJob();
        Test.startTest();
        System.enqueueJob(new InvoiceCreateJob(new Set<Id>{ job.Id }));
        Test.stopTest();
        List<Invoice__c> invoices = [SELECT Payment_Status__c, Invoice_Date__c FROM Invoice__c];
        System.assertEquals(1, invoices.size());
        System.assertEquals('Unpaid', invoices[0].Payment_Status__c);
        System.assertEquals(Date.today(), invoices[0].Invoice_Date__c);
    }

    @IsTest
    static void runningCreateTwiceDoesNotDoubleBill() {
        Service_Job__c job = theJob();
        Test.startTest();
        System.enqueueJob(new InvoiceCreateJob(new Set<Id>{ job.Id }));
        Test.stopTest();
        // Second run for the same job
        new InvoiceCreateJob(new Set<Id>{ job.Id }).execute(null);
        System.assertEquals(1, [SELECT COUNT() FROM Invoice__c]);
    }

    @IsTest
    static void totalStepSumsTheLineItems() {
        Service_Job__c job = theJob();
        Invoice__c inv = new Invoice__c(Service_Job__c = job.Id, Payment_Status__c = 'Unpaid');
        insert inv;
        Test.startTest();
        System.enqueueJob(new InvoiceTotalJob(new Set<Id>{ inv.Id }));
        Test.stopTest();
        System.assertEquals(2700, [SELECT Total__c FROM Invoice__c WHERE Id = :inv.Id].Total__c);
    }

    @IsTest
    static void emailStepSendsOneEmail() {
        Service_Job__c job = theJob();
        Invoice__c inv = new Invoice__c(Service_Job__c = job.Id, Payment_Status__c = 'Unpaid', Total__c = 2700);
        insert inv;
        Integer sent = InvoiceEmailJob.sendInvoiceEmails(new Set<Id>{ inv.Id });
        System.assertEquals(1, sent);
        System.assertEquals(1, Limits.getEmailInvocations());
    }

    @IsTest
    static void deliveringTheJobStartsTheChain() {
        Service_Job__c job = theJob();
        Test.startTest();
        update new Service_Job__c(Id = job.Id, Status__c = 'Delivered');
        Test.stopTest();
        System.assertEquals(1, [SELECT COUNT() FROM Invoice__c WHERE Service_Job__c = :job.Id]);
    }
}