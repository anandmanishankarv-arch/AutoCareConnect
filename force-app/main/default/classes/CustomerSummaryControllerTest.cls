@isTest
private class CustomerSummaryControllerTest {
    @isTest static void countsVehiclesAndOpenJobs() {
        Contact c = new Contact(LastName = 'Test');
        insert c;
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09AB1234', customer__c = c.Id,
            Make__c = 'Maruti', Last_Service_Date__c = Date.today().addDays(-10));
        insert v;
        insert new Service_Job__c(Vehicle__c = v.Id, Status__c = 'In Progress');
        insert new Service_Job__c(Vehicle__c = v.Id, Status__c = 'Delivered');

        Test.startTest();
        CustomerSummaryController.Summary s = CustomerSummaryController.getSummary(c.Id);
        Test.stopTest();

        System.assertEquals(1, s.vehicleCount);
        System.assertEquals(1, s.openJobs);
        System.assertEquals(Date.today().addDays(-10), s.lastServiceDate);
    }

    @isTest static void customerWithNoVehicles() {
        Contact c = new Contact(LastName = 'Empty');
        insert c;
        CustomerSummaryController.Summary s = CustomerSummaryController.getSummary(c.Id);
        System.assertEquals(0, s.vehicleCount);
        System.assertEquals(0, s.openJobs);
        System.assertEquals(null, s.lastServiceDate);
    }
}