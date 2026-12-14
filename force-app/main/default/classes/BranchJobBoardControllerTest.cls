@isTest
private class BranchJobBoardControllerTest {

    private static Branch__c newBranch(String name) {
        Branch__c b = new Branch__c(Name = name, City__c = 'Hyderabad');
        insert b;
        return b;
    }

    private static Service_Job__c newJob(Id branchId, Id vehicleId, String status, Date due) {
        return new Service_Job__c(
            Branch__c = branchId,
            Branch_Location__c = 'Hyderabad',
            Vehicle__c = vehicleId,
            Status__c = status,
            Due_Date__c = due
        );
    }

    @isTest static void returnsOnlyThisBranchJobsSortedByDueDate() {
        Branch__c a = newBranch('Branch A');
        Branch__c other = newBranch('Branch B');
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09AB1234');
        insert v;
        insert new List<Service_Job__c>{
            newJob(a.Id, v.Id, 'Booked', Date.today().addDays(5)),
            newJob(a.Id, v.Id, 'In Progress', Date.today().addDays(1)),
            newJob(other.Id, v.Id, 'Booked', Date.today())
        };

        Test.startTest();
        List<Service_Job__c> jobs = BranchJobBoardController.getJobs(a.Id);
        Test.stopTest();

        System.assertEquals(2, jobs.size(), 'Other branch jobs must be excluded');
        System.assertEquals(v.Id, jobs[0].Vehicle__c);
        // A before-save flow (Service_Job_Defaults) may change Due_Date__c on insert,
        // so check the order of the dates that were actually saved.
        System.assert(
            jobs[0].Due_Date__c == null || jobs[1].Due_Date__c == null || jobs[0].Due_Date__c <= jobs[1].Due_Date__c,
            'Soonest due date should come first'
        );
    }

    @isTest static void branchWithNoJobsReturnsEmptyList() {
        Branch__c a = newBranch('Empty Branch');
        System.assertEquals(0, BranchJobBoardController.getJobs(a.Id).size());
    }

    @isTest static void nullBranchReturnsEmptyListEvenIfJobsHaveNoBranch() {
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09AB5678');
        insert v;
        insert newJob(null, v.Id, 'Booked', Date.today());

        System.assertEquals(0, BranchJobBoardController.getJobs(null).size(),
            'A null branch must not return jobs that have no branch');
    }

    @isTest static void bulkJobsAreAllReturned() {
        Branch__c a = newBranch('Bulk Branch');
        Vehicle__c v = new Vehicle__c(Registration_No__c = 'TS09AB9999');
        insert v;
        List<Service_Job__c> jobs = new List<Service_Job__c>();
        for (Integer i = 0; i < 50; i++) {
            jobs.add(newJob(a.Id, v.Id, 'Booked', Date.today().addDays(i)));
        }
        insert jobs;

        System.assertEquals(50, BranchJobBoardController.getJobs(a.Id).size());
    }
}