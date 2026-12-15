// Estimate calculator that a Flow can call.
// Input : Service Job Id + discount percent.
// Output: subtotal, discount, estimate, whether approval is needed, and a message.
// Branch discount and approval limits come from Branch_Policy__mdt (AC-17).
public with sharing class EstimateCalculator {

    private static final String SOURCE = 'EstimateCalculator';

    public class Request {
        @InvocableVariable(label='Service Job Id' required=true)
        public Id jobId;
        @InvocableVariable(label='Discount Percent' description='0 to 100. Leave empty for no discount.')
        public Decimal discountPercent;
    }

    public class Result {
        @InvocableVariable(label='Success')
        public Boolean success;
        @InvocableVariable(label='Subtotal')
        public Decimal subtotal;
        @InvocableVariable(label='Discount Amount')
        public Decimal discountAmount;
        @InvocableVariable(label='Estimate')
        public Decimal estimate;
        @InvocableVariable(label='Needs Approval')
        public Boolean needsApproval;
        @InvocableVariable(label='Message')
        public String message;
    }

    @InvocableMethod(
        label='Calculate Service Estimate'
        description='Adds up the job lines, applies the discount if the branch allows it, and says if approval is needed.'
        category='AutoCare')
    public static List<Result> calculate(List<Request> requests) {
        // 1. Collect every job id, so we can query ONCE for the whole batch
        Set<Id> jobIds = new Set<Id>();
        for (Request r : requests) {
            if (r != null && r.jobId != null) {
                jobIds.add(r.jobId);
            }
        }

        // 2. Two queries in total, however many requests the Flow sends
        Map<Id, Service_Job__c> jobs = new Map<Id, Service_Job__c>([
            SELECT Id, Branch__r.Name
            FROM Service_Job__c
            WHERE Id IN :jobIds
            WITH USER_MODE
        ]);
        Map<Id, Decimal> subtotals = new Map<Id, Decimal>();
        for (AggregateResult ar : [
            SELECT Service_Job__c jobId, SUM(Line_Total__c) total
            FROM Job_Line_Item__c
            WHERE Service_Job__c IN :jobIds
            WITH USER_MODE
            GROUP BY Service_Job__c
        ]) {
            subtotals.put((Id) ar.get('jobId'), (Decimal) ar.get('total'));
        }

        // 3. Work out each request; errors are collected and saved with ONE insert
        List<Result> results = new List<Result>();
        List<Error_Log__c> errors = new List<Error_Log__c>();
        for (Request r : requests) {
            results.add(calculateOne(r, jobs, subtotals, errors));
        }
        ErrorLogger.save(errors);
        return results;
    }

    private static Result calculateOne(
        Request r, Map<Id, Service_Job__c> jobs, Map<Id, Decimal> subtotals, List<Error_Log__c> errors
    ) {
        Result res = new Result();
        res.success = false;
        String jobId = (r == null || r.jobId == null) ? null : String.valueOf(r.jobId);
        try {
            if (jobId == null) {
                res.message = 'A Service Job Id is required.';
                errors.add(ErrorLogger.build(SOURCE, null, res.message));
                return res;
            }
            Service_Job__c job = jobs.get(r.jobId);
            if (job == null) {
                res.message = 'Service Job not found, or you do not have access to it.';
                errors.add(ErrorLogger.build(SOURCE, jobId, res.message));
                return res;
            }

            // Business rules: the user simply gets a message (not logged, it is not a fault)
            Decimal pct = r.discountPercent == null ? 0 : r.discountPercent;
            if (pct < 0 || pct > 100) {
                res.message = 'Discount must be between 0 and 100 percent.';
                return res;
            }
            String branchName = job.Branch__r == null ? null : job.Branch__r.Name;
            BranchPolicyService.Policy policy = BranchPolicyService.forBranch(branchName);
            if (pct > policy.maxDiscountPercent) {
                res.message = 'A discount of ' + pct.stripTrailingZeros().toPlainString()
                    + '% is more than this branch allows ('
                    + policy.maxDiscountPercent.stripTrailingZeros().toPlainString() + '%).';
                return res;
            }

            // The calculation
            Decimal subtotal = subtotals.containsKey(r.jobId) && subtotals.get(r.jobId) != null
                ? subtotals.get(r.jobId) : 0;
            Decimal discount = (subtotal * pct / 100).setScale(2, RoundingMode.HALF_UP);
            res.subtotal = subtotal;
            res.discountAmount = discount;
            res.estimate = subtotal - discount;
            res.needsApproval = BranchPolicyService.needsApproval(branchName, res.estimate);
            res.success = true;
            res.message = res.needsApproval
                ? 'Estimate is above the branch approval limit, so it needs approval.'
                : 'Estimate calculated.';
        } catch (Exception e) {
            // Never let an error escape to the Flow as a crash: tell the user kindly, log the detail
            res.success = false;
            res.message = 'Something went wrong while calculating the estimate. Support has been notified.';
            errors.add(ErrorLogger.build(SOURCE, jobId,
                e.getTypeName() + ': ' + e.getMessage() + ' (line ' + e.getLineNumber() + ')'));
        }
        return res;
    }
}