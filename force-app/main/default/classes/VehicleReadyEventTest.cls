@IsTest
private class VehicleReadyEventTest {

    @TestSetup
    static void setup() {
        Contact owner = new Contact(FirstName = 'Asha', LastName = 'Owner', Email = 'asha.owner@example.com');
        insert owner;
        Branch__c branch = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert branch;
        Vehicle__c withOwner = new Vehicle__c(Registration_No__c = 'TS09AB1234', customer__c = owner.Id);
        Vehicle__c noOwner = new Vehicle__c(Registration_No__c = 'TS10CD5678');
        insert new List<Vehicle__c>{ withOwner, noOwner };
        insert new List<Service_Job__c>{
            new Service_Job__c(Vehicle__c = withOwner.Id, Branch__c = branch.Id,
                Branch_Location__c = 'Hyderabad', Status__c = 'In Progress'),
            new Service_Job__c(Vehicle__c = noOwner.Id, Branch__c = branch.Id,
                Branch_Location__c = 'Hyderabad', Status__c = 'In Progress')
        };
    }

    private static Service_Job__c jobFor(String reg) {
        return [SELECT Id, Vehicle__c FROM Service_Job__c WHERE Vehicle__r.Registration_No__c = :reg];
    }

    @IsTest
    static void publishedEventCreatesANotificationTask() {
        Service_Job__c job = jobFor('TS09AB1234');
        Test.startTest();
        Database.SaveResult result = EventBus.publish(
            new Vehicle_Ready__e(Service_Job_Id__c = job.Id, Vehicle_Id__c = job.Vehicle__c));
        Test.stopTest(); // delivers the event to the subscriber
        System.assert(result.isSuccess());
        List<Task> tasks = [SELECT Subject, WhatId, WhoId, Status FROM Task];
        System.assertEquals(1, tasks.size());
        System.assertEquals(job.Id, tasks[0].WhatId);
        System.assertEquals('Completed', tasks[0].Status);
        System.assert(tasks[0].Subject.contains('TS09AB1234'));
    }

    @IsTest
    static void movingAJobToReadyPublishesTheEvent() {
        Service_Job__c job = jobFor('TS09AB1234');
        Test.startTest();
        update new Service_Job__c(Id = job.Id, Status__c = 'Ready');
        Test.stopTest();
        System.assertEquals(1, [SELECT COUNT() FROM Task WHERE WhatId = :job.Id]);
    }

    @IsTest
    static void noTaskWhenTheVehicleHasNoOwner() {
        Service_Job__c job = jobFor('TS10CD5678');
        Test.startTest();
        EventBus.publish(new Vehicle_Ready__e(Service_Job_Id__c = job.Id, Vehicle_Id__c = job.Vehicle__c));
        Test.stopTest();
        System.assertEquals(0, [SELECT COUNT() FROM Task]);
    }

    @IsTest
    static void blankJobIdIsIgnored() {
        Test.startTest();
        EventBus.publish(new Vehicle_Ready__e(Service_Job_Id__c = null));
        Test.stopTest();
        System.assertEquals(0, [SELECT COUNT() FROM Task]);
    }
}
