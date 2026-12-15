public with sharing class ServiceJobTriggerHandler {

    // Recursion guard: Ids already handled in this transaction, per action.
    @TestVisible private static Set<Id> readyHandled = new Set<Id>();
    @TestVisible private static Set<Id> deliveredHandled = new Set<Id>();

    // Business rule: a job cannot start work (In Progress) if its estimate is above the
    // branch's approval limit unless it has been approved. The limit comes from custom metadata.
    public static void beforeUpdate(List<Service_Job__c> newJobs, Map<Id, Service_Job__c> oldMap) {
        List<Service_Job__c> starting = new List<Service_Job__c>();
        Set<Id> branchIds = new Set<Id>();
        for (Service_Job__c job : newJobs) {
            Service_Job__c oldJob = oldMap.get(job.Id);
            if (job.Status__c == 'In Progress' && oldJob.Status__c != 'In Progress'
                    && job.Estimate_Amount__c != null && job.Branch__c != null
                    && job.Approval_Status__c != 'Approved') {
                starting.add(job);
                branchIds.add(job.Branch__c);
            }
        }
        if (starting.isEmpty()) {
            return;
        }
        Map<Id, Branch__c> branches = new Map<Id, Branch__c>(
            [SELECT Id, Name FROM Branch__c WHERE Id IN :branchIds]);
        for (Service_Job__c job : starting) {
            Branch__c branch = branches.get(job.Branch__c);
            BranchPolicyService.Policy policy = BranchPolicyService.forBranch(branch?.Name);
            if (job.Estimate_Amount__c > policy.approvalLimit) {
                job.addError('The estimate of Rs. ' + job.Estimate_Amount__c.format()
                    + ' is above the Rs. ' + policy.approvalLimit.format()
                    + ' approval limit for this branch. Get it approved before starting work.');
            }
        }
    }

    public static void afterUpdate(List<Service_Job__c> newJobs, Map<Id, Service_Job__c> oldMap) {
        Set<Id> readyIds = new Set<Id>();
        List<Vehicle_Ready__e> readyEvents = new List<Vehicle_Ready__e>();
        Set<Id> deliveredIds = new Set<Id>();
        Set<Id> vehicleIds = new Set<Id>();

        for (Service_Job__c job : newJobs) {
            Service_Job__c oldJob = oldMap.get(job.Id);
            if (job.Status__c == oldJob.Status__c) {
                continue; // only react to a real status change
            }
            if (job.Status__c == 'Ready' && !readyHandled.contains(job.Id)) {
                readyHandled.add(job.Id);
                readyIds.add(job.Id);
                readyEvents.add(new Vehicle_Ready__e(
                    Service_Job_Id__c = job.Id, Vehicle_Id__c = job.Vehicle__c));
            }
            if (job.Status__c == 'Delivered' && !deliveredHandled.contains(job.Id)) {
                deliveredHandled.add(job.Id);
                deliveredIds.add(job.Id);
                if (job.Vehicle__c != null) {
                    vehicleIds.add(job.Vehicle__c);
                }
            }
        }

        if (!vehicleIds.isEmpty()) {
            updateLastServiceDate(vehicleIds);
        }
        if (!readyIds.isEmpty()) {
            ServiceJobEmailService.sendPickupEmails(readyIds);
        }
        if (!readyEvents.isEmpty()) {
            publishVehicleReady(readyEvents);
        }
        if (!deliveredIds.isEmpty()) {
            // Start the invoice chain: create -> total -> email
            System.enqueueJob(new InvoiceCreateJob(deliveredIds));
        }
    }

    // Fire-and-forget: we announce "vehicle ready" and do not know or care who listens.
    private static void publishVehicleReady(List<Vehicle_Ready__e> events) {
        List<Database.SaveResult> results = EventBus.publish(events);
        for (Database.SaveResult result : results) {
            if (!result.isSuccess()) {
                System.debug(LoggingLevel.ERROR, 'Vehicle Ready publish failed: ' + result.getErrors());
            }
        }
    }

    private static void updateLastServiceDate(Set<Id> vehicleIds) {
        List<Vehicle__c> vehicles = new List<Vehicle__c>();
        for (Id vehicleId : vehicleIds) {
            vehicles.add(new Vehicle__c(Id = vehicleId, Last_Service_Date__c = Date.today()));
        }
        // allOrNone=false: a problem on one vehicle must not stop the job being delivered
        Database.SaveResult[] results = Database.update(vehicles, false);
        for (Database.SaveResult result : results) {
            if (!result.isSuccess()) {
                System.debug(LoggingLevel.ERROR, 'Last Service Date update failed: ' + result.getErrors());
            }
        }
    }
}