@isTest
private class VehicleServiceHistoryControllerTest {
    @isTest static void returnsJobsNewestFirst() {
        Branch__c b = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert b;
        Contact c = new Contact(LastName = 'Test');
        insert c;
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09AB1234', customer__c = c.Id, Make__c = 'Maruti');
        insert v;
        insert new Service_Job__c(Vehicle__c = v.Id, Status__c = 'In Progress', Branch__c = b.Id, Branch_Location__c = 'Hyderabad');
        insert new Service_Job__c(Vehicle__c = v.Id, Status__c = 'Delivered', Branch__c = b.Id, Branch_Location__c = 'Hyderabad');

        Test.startTest();
        List<Service_Job__c> jobs = VehicleServiceHistoryController.getJobs(v.Id);
        Test.stopTest();

        System.assertEquals(2, jobs.size());
        System.assert(jobs[0].CreatedDate >= jobs[1].CreatedDate, 'Newest job should come first');
    }

    @isTest static void vehicleWithNoJobsReturnsEmptyList() {
        Contact c = new Contact(LastName = 'Empty');
        insert c;
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09AB5678', customer__c = c.Id, Make__c = 'Maruti');
        insert v;
        System.assertEquals(0, VehicleServiceHistoryController.getJobs(v.Id).size());
    }
}