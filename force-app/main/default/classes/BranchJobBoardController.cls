public with sharing class BranchJobBoardController {

    @AuraEnabled(cacheable=true)
    public static List<Service_Job__c> getJobs(Id branchId) {
        if (branchId == null) {
            return new List<Service_Job__c>();
        }
        return [
            SELECT Id, Name, Status__c, Estimate_Amount__c, Due_Date__c, Vehicle__c, Vehicle__r.Name
            FROM Service_Job__c
            WHERE Branch__c = :branchId
            WITH USER_MODE
            ORDER BY Due_Date__c NULLS LAST, Name
            LIMIT 200
        ];
    }
}