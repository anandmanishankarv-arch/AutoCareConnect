public with sharing class VehicleServiceHistoryController {

    @AuraEnabled(cacheable=true)
    public static List<Service_Job__c> getJobs(Id vehicleId) {
        return [
            SELECT Id, Name, Status__c, Estimate_Amount__c, CreatedDate, Branch__r.Name
            FROM Service_Job__c
            WHERE Vehicle__c = :vehicleId
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
    }
}