public with sharing class ServiceJobTriggerHandler {

    // Recursion guard: Ids already handled in this transaction, per action.
    @TestVisible private static Set<Id> readyHandled = new Set<Id>();
    @TestVisible private static Set<Id> deliveredHandled = new Set<Id>();

    public static void afterUpdate(List<Service_Job__c> newJobs, Map<Id, Service_Job__c> oldMap) {
        Set<Id> readyIds = new Set<Id>();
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
        if (!deliveredIds.isEmpty()) {
            // Start the invoice chain: create -> total -> email
            System.enqueueJob(new InvoiceCreateJob(deliveredIds));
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