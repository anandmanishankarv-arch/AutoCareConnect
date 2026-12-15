@IsTest
private class EstimateCalculatorTest {

    // Fixed policy so the tests do not depend on the deployed metadata records
    private static void useTestPolicy() {
        BranchPolicyService.testPolicies = new List<Branch_Policy__mdt>{
            new Branch_Policy__mdt(Branch_Name__c = 'Default', Max_Discount_Percent__c = 10, Approval_Limit__c = 2500)
        };
    }

    @TestSetup
    static void setup() {
        Branch__c branch = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert branch;
        Vehicle__c vehicle = new Vehicle__c(Registration_No__c = 'TS09AB1234');
        insert vehicle;
        Service_Job__c job = new Service_Job__c(
            Vehicle__c = vehicle.Id, Branch__c = branch.Id, Branch_Location__c = 'Hyderabad');
        insert job;
        insert new List<Job_Line_Item__c>{
            new Job_Line_Item__c(Service_Job__c = job.Id, Quantity__c = 2, Unit_Price__c = 450),   // 900
            new Job_Line_Item__c(Service_Job__c = job.Id, Quantity__c = 1, Unit_Price__c = 1800)   // 1800
        };
    }

    private static EstimateCalculator.Request req(Id jobId, Decimal pct) {
        EstimateCalculator.Request r = new EstimateCalculator.Request();
        r.jobId = jobId;
        r.discountPercent = pct;
        return r;
    }

    private static Id jobId() {
        return [SELECT Id FROM Service_Job__c LIMIT 1].Id;
    }

    @IsTest
    static void noDiscountGivesTheSubtotalAndNeedsApproval() {
        useTestPolicy();
        EstimateCalculator.Result res = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{ req(jobId(), null) })[0];
        System.assert(res.success);
        System.assertEquals(2700, res.subtotal);
        System.assertEquals(0, res.discountAmount);
        System.assertEquals(2700, res.estimate);
        System.assert(res.needsApproval, '2700 is above the 2500 limit');
    }

    @IsTest
    static void discountWithinTheBranchLimitIsApplied() {
        useTestPolicy();
        EstimateCalculator.Result res = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{ req(jobId(), 10) })[0];
        System.assert(res.success);
        System.assertEquals(270, res.discountAmount);
        System.assertEquals(2430, res.estimate);
        System.assert(!res.needsApproval, '2430 is below the 2500 limit');
    }

    @IsTest
    static void discountAboveTheBranchLimitIsRejectedWithoutALog() {
        useTestPolicy();
        EstimateCalculator.Result res = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{ req(jobId(), 20) })[0];
        System.assert(!res.success);
        System.assert(res.message.contains('more than this branch allows'), res.message);
        System.assertEquals(0, [SELECT COUNT() FROM Error_Log__c], 'A business rule is not a fault');
    }

    @IsTest
    static void negativeDiscountIsRejected() {
        useTestPolicy();
        EstimateCalculator.Result res = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{ req(jobId(), -5) })[0];
        System.assert(!res.success);
    }

    @IsTest
    static void unknownJobIsLoggedAndDoesNotCrash() {
        useTestPolicy();
        Id fake = Id.valueOf(Service_Job__c.SObjectType.getDescribe().getKeyPrefix() + '000000000001');
        EstimateCalculator.Result res = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{ req(fake, 0) })[0];
        System.assert(!res.success);
        Error_Log__c log = [SELECT Flow_Name__c, Record_Id__c FROM Error_Log__c];
        System.assertEquals('EstimateCalculator', log.Flow_Name__c);
        System.assert(log.Record_Id__c.startsWith(Service_Job__c.SObjectType.getDescribe().getKeyPrefix()));
    }

    @IsTest
    static void missingJobIdIsLogged() {
        useTestPolicy();
        EstimateCalculator.Result res = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{ req(null, 0) })[0];
        System.assert(!res.success);
        System.assertEquals(1, [SELECT COUNT() FROM Error_Log__c]);
    }

    @IsTest
    static void aBrokenPolicyIsCaughtAndLogged() {
        // No Default record at all: BranchPolicyService throws, the calculator must catch it
        BranchPolicyService.testPolicies = new List<Branch_Policy__mdt>();
        EstimateCalculator.Result res = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{ req(jobId(), 5) })[0];
        System.assert(!res.success);
        System.assert(res.message.contains('Support has been notified'), res.message);
        System.assertEquals(1, [SELECT COUNT() FROM Error_Log__c]);
    }

    @IsTest
    static void manyRequestsInOneCallUseFewQueries() {
        useTestPolicy();
        Id id1 = jobId();
        Test.startTest();
        List<EstimateCalculator.Result> results = EstimateCalculator.calculate(new List<EstimateCalculator.Request>{
            req(id1, 0), req(id1, 10), req(id1, 20)
        });
        System.assertEquals(3, results.size());
        System.assertEquals(2700, results[0].estimate);
        System.assertEquals(2430, results[1].estimate);
        System.assert(!results[2].success);
        System.assert(Limits.getQueries() <= 3, 'Queries used: ' + Limits.getQueries());
        Test.stopTest();
    }
}