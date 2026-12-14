@IsTest
private class ServiceJobTriggerHandlerTest {

    private static List<Service_Job__c> makeJobs(Integer count, String email, String firstReg) {
        Contact customer = new Contact(LastName = 'Customer', Email = email);
        insert customer;
        Branch__c branch = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert branch;
        List<Vehicle__c> vehicles = new List<Vehicle__c>();
        for (Integer i = 0; i < count; i++) {
            vehicles.add(new Vehicle__c(
                Registration_No__c = firstReg + String.valueOf(1000 + i),
                customer__c = customer.Id
            ));
        }
        insert vehicles;
        List<Service_Job__c> jobs = new List<Service_Job__c>();
        for (Vehicle__c vehicle : vehicles) {
            jobs.add(new Service_Job__c(
                Vehicle__c = vehicle.Id, Branch__c = branch.Id,
                Branch_Location__c = 'Hyderabad', Status__c = 'In Progress'
            ));
        }
        insert jobs;
        return jobs;
    }

    @IsTest
    static void readySendsOneEmailCallForManyJobs() {
        List<Service_Job__c> jobs = makeJobs(20, 'cust@example.com', 'TS09AB');
        for (Service_Job__c job : jobs) {
            job.Status__c = 'Ready';
        }
        Test.startTest();
        update jobs;
        System.assertEquals(1, Limits.getFutureCalls(), 'One future call covers all 20 jobs');
        Test.stopTest();

        // the future method itself is not countable, so run its work directly
        ServiceJobEmailService.sendNow(new Map<Id, Service_Job__c>(jobs).keySet());
        System.assertEquals(1, Limits.getEmailInvocations(), 'All 20 emails go out in one call');
    }

    @IsTest
    static void noEmailWhenCustomerHasNoEmailAddress() {
        List<Service_Job__c> jobs = makeJobs(1, null, 'TS09CD');
        jobs[0].Status__c = 'Ready';
        update jobs;
        Test.startTest();
        ServiceJobEmailService.sendNow(new Map<Id, Service_Job__c>(jobs).keySet());
        Test.stopTest();
        System.assertEquals(0, Limits.getEmailInvocations(), 'Nothing to send');
    }

    @IsTest
    static void noEmailWhenStatusDidNotChange() {
        List<Service_Job__c> jobs = makeJobs(1, 'cust@example.com', 'TS09EF');
        jobs[0].Status__c = 'Ready';
        Test.startTest();
        update jobs; // first change to Ready queues one future call
        jobs[0].Estimate_Amount__c = 999;
        update jobs; // status still Ready: nothing new to do
        System.assertEquals(1, Limits.getFutureCalls(), 'Only the status change queued mail');
        Test.stopTest();
    }

    @IsTest
    static void deliveredSetsVehicleLastServiceDate() {
        List<Service_Job__c> jobs = makeJobs(1, 'cust@example.com', 'TS09GH');
        jobs[0].Status__c = 'Delivered';
        Test.startTest();
        update jobs;
        Test.stopTest();
        Vehicle__c vehicle = [
            SELECT Last_Service_Date__c FROM Vehicle__c WHERE Id = :jobs[0].Vehicle__c
        ];
        System.assertEquals(Date.today(), vehicle.Last_Service_Date__c);
    }

    @IsTest
    static void recursionGuardStopsASecondRunInTheSameTransaction() {
        List<Service_Job__c> jobs = makeJobs(1, 'cust@example.com', 'TS09JK');
        Map<Id, Service_Job__c> oldMap = new Map<Id, Service_Job__c>{
            jobs[0].Id => new Service_Job__c(Id = jobs[0].Id, Status__c = 'In Progress')
        };
        jobs[0].Status__c = 'Ready';
        Test.startTest();
        ServiceJobTriggerHandler.afterUpdate(jobs, oldMap);
        ServiceJobTriggerHandler.afterUpdate(jobs, oldMap); // same Ids again
        System.assertEquals(1, Limits.getFutureCalls(), 'The second call is ignored');
        Test.stopTest();
    }
}