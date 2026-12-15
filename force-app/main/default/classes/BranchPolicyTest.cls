@IsTest
private class BranchPolicyTest {

    private static List<Branch_Policy__mdt> policies() {
        return new List<Branch_Policy__mdt>{
            new Branch_Policy__mdt(Branch_Name__c = 'Default', Max_Discount_Percent__c = 10, Approval_Limit__c = 25000),
            new Branch_Policy__mdt(Branch_Name__c = 'Test Branch', Max_Discount_Percent__c = 15, Approval_Limit__c = 50000)
        };
    }

    @IsTest
    static void namedBranchUsesItsOwnLimits() {
        BranchPolicyService.testPolicies = policies();
        BranchPolicyService.Policy p = BranchPolicyService.forBranch('Test Branch');
        System.assertEquals(15, p.maxDiscountPercent);
        System.assertEquals(50000, p.approvalLimit);
        System.assertEquals(false, p.isDefault);
    }

    @IsTest
    static void unknownOrBlankBranchFallsBackToDefault() {
        BranchPolicyService.testPolicies = policies();
        System.assertEquals(25000, BranchPolicyService.forBranch('Nowhere').approvalLimit);
        System.assertEquals(true, BranchPolicyService.forBranch(null).isDefault);
    }

    @IsTest
    static void discountLimitIsInclusive() {
        BranchPolicyService.testPolicies = policies();
        System.assert(BranchPolicyService.discountAllowed('Test Branch', 15));
        System.assert(!BranchPolicyService.discountAllowed('Test Branch', 15.01));
        System.assert(BranchPolicyService.discountAllowed('Test Branch', null));
    }

    @IsTest
    static void approvalLimitIsExclusive() {
        BranchPolicyService.testPolicies = policies();
        System.assert(!BranchPolicyService.needsApproval('Test Branch', 50000));
        System.assert(BranchPolicyService.needsApproval('Test Branch', 50000.01));
    }

    @IsTest
    static void missingDefaultRecordIsAClearError() {
        BranchPolicyService.testPolicies = new List<Branch_Policy__mdt>();
        try {
            BranchPolicyService.forBranch('Test Branch');
            System.assert(false, 'Should have thrown');
        } catch (IllegalArgumentException e) {
            System.assert(e.getMessage().contains('Default'));
        }
    }

    @IsTest
    static void deployedMetadataHasADefaultRecord() {
        // Uses the real deployed records, not the test override
        System.assertNotEquals(null, BranchPolicyService.forBranch('Anything'));
    }

    private static Service_Job__c newJob(Decimal estimate) {
        Branch__c branch = new Branch__c(Name = 'Test Branch', City__c = 'Hyderabad');
        insert branch;
        Vehicle__c vehicle = new Vehicle__c(Registration_No__c = 'TS09AB1234');
        insert vehicle;
        Service_Job__c job = new Service_Job__c(Vehicle__c = vehicle.Id, Branch__c = branch.Id,
            Branch_Location__c = 'Hyderabad', Estimate_Amount__c = estimate);
        insert job;
        return job;
    }

    @IsTest
    static void startingWorkAboveTheLimitIsBlocked() {
        BranchPolicyService.testPolicies = policies();
        Service_Job__c job = newJob(60000);
        job.Status__c = 'In Progress';
        Database.SaveResult result = Database.update(job, false);
        System.assert(!result.isSuccess());
        System.assert(result.getErrors()[0].getMessage().contains('approval limit'));
    }

    @IsTest
    static void approvedJobAboveTheLimitCanStart() {
        BranchPolicyService.testPolicies = policies();
        Service_Job__c job = newJob(60000);
        job.Status__c = 'In Progress';
        job.Approval_Status__c = 'Approved';
        System.assert(Database.update(job, false).isSuccess());
    }

    @IsTest
    static void jobUnderTheLimitCanStart() {
        BranchPolicyService.testPolicies = policies();
        Service_Job__c job = newJob(40000);
        job.Status__c = 'In Progress';
        System.assert(Database.update(job, false).isSuccess());
    }
}
