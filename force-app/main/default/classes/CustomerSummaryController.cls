public with sharing class CustomerSummaryController {

    public class Summary {
        @AuraEnabled public Integer vehicleCount;
        @AuraEnabled public Date lastServiceDate;
        @AuraEnabled public Integer openJobs;
    }

    @AuraEnabled(cacheable=true)
    public static Summary getSummary(Id contactId) {
        Summary s = new Summary();

        AggregateResult ar = [
            SELECT COUNT(Id) cnt, MAX(Last_Service_Date__c) lastDate
            FROM Vehicle__c
            WHERE customer__c = :contactId
            WITH USER_MODE
        ];
        s.vehicleCount = (Integer) ar.get('cnt');
        s.lastServiceDate = (Date) ar.get('lastDate');

        s.openJobs = [
            SELECT COUNT()
            FROM Service_Job__c
            WHERE Vehicle__r.customer__c = :contactId
            AND Status__c NOT IN ('Delivered', 'Cancelled')
            WITH USER_MODE
        ];
        return s;
    }
}